#!/usr/bin/env bash
# Keeps a PR's OpenTaco comments readable. OpenTaco v0.6.157 without its backend adds a new plan comment on every push
# and never hides the old ones.
#
#   opentaco-comments.sh progress   from plan-guard.sh, after each project: create or update one summary comment
#   opentaco-comments.sh finish     after OpenTaco, with its outcome in OPENTACO_OUTCOME: update the summary, write it to
#                                   the job summary, and on an open PR mark the plan comments from earlier runs outdated
#
# The summary comes from the result files plan-guard.sh leaves. Without any (the caller has its own guard, or the PR
# changes no project) no summary is created. Comments are a convenience, so a GitHub error only warns.
set -euo pipefail

mode=${1:?usage: opentaco-comments.sh progress | finish}
results="${RUNNER_TEMP:?}/opentaco-results"
marker="<!-- opentaco-summary -->"
export GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"

event() { jq -r "$1 // empty" "${GITHUB_EVENT_PATH:?}"; }
number=$(event .pull_request.number)
action=$(event .action)
if [[ -z "$number" || -z "$GH_TOKEN" ]]; then
  exit 0
fi
if [[ "$action" == "closed" ]]; then
  phase=Apply
  sha=$GITHUB_SHA
else
  phase=Plan
  sha=$(event .pull_request.head.sha)
fi

warn() { echo "::warning title=OpenTaco comments::$1"; }

rows() {
  find "$results" -name '*.json' 2> /dev/null | sort | while IFS= read -r file; do cat "$file"; done | jq -rs '
    def cell: if . == null then "?" elif . == 0 then "·" else "**\(.)**" end;
    .[] | "| `\(.project)` | \(.import | cell) | \(.add | cell) | \(.change | cell) | \(.destroy | cell) | " + (
      if .ok | not then "❌ Failed"
      elif (.import + .add + .change + .destroy) > 0 then "Changes"
      elif .outputs > 0 then "Outputs only"
      else "No changes" end
    ) + " |"'
}

failures() {
  find "$results" -name '*.json' 2> /dev/null | sort | while IFS= read -r file; do cat "$file"; done | jq -rs '
    .[] | select(.ok | not) | "\n`\(.project)`:\n\n```text\n\(.reason | gsub("`"; ""))\n```"'
}

body() {
  local title=$1 table
  table=$(rows)
  echo "$marker"
  echo "### OpenTaco: ${title}"
  echo
  if [[ -n "$table" ]]; then
    echo "| Project | Import | Add | Change | Destroy | Result |"
    echo "| --- | ---: | ---: | ---: | ---: | --- |"
    echo "$table"
    failures
    echo
    if [[ "$phase" == "Apply" ]]; then
      echo "The counts are what each apply planned just before it ran."
      echo
    fi
  elif [[ "${OPENTACO_OUTCOME:-}" == "failure" ]]; then
    echo "OpenTaco failed before it checked any project."
    echo
  else
    echo "No Terraform projects to check in the latest commit."
    echo
  fi
  echo "Commit \`${sha:0:7}\` · [run log](${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID})"
}

# Every comment by this workflow's bot, oldest first, as {id, databaseId, createdAt, isMinimized, body}
comments() {
  # shellcheck disable=SC2016 # GraphQL variables
  gh api graphql --paginate -F number="$number" -f owner="${GITHUB_REPOSITORY%%/*}" -f name="${GITHUB_REPOSITORY##*/}" -f query='
    query($owner: String!, $name: String!, $number: Int!, $endCursor: String) {
      repository(owner: $owner, name: $name) {
        pullRequest(number: $number) {
          comments(first: 100, after: $endCursor) {
            pageInfo { hasNextPage endCursor }
            nodes { id databaseId createdAt isMinimized body author { login } }
          }
        }
      }
    }' | jq -s '[.[].data.repository.pullRequest.comments.nodes[] | select(.author.login == "github-actions")]'
}

upsert_summary() {
  local title=$1 all=$2 id text
  id=$(jq -r --arg marker "$marker" '[.[] | select(.body | startswith($marker))][0].databaseId // empty' <<< "$all")
  # Nothing to say, and nothing said before
  if [[ -z "$id" && -z "$(rows)" ]]; then
    return 0
  fi
  text=$(body "$title")
  if [[ -n "$id" ]]; then
    jq -n --arg body "$text" '{body: $body}' |
      gh api --silent -X PATCH "repos/${GITHUB_REPOSITORY}/issues/comments/${id}" --input -
  else
    jq -n --arg body "$text" '{body: $body}' |
      gh api --silent "repos/${GITHUB_REPOSITORY}/issues/${number}/comments" --input -
  fi
}

hide_outdated() {
  local all=$1 started id
  started=$(cat "${RUNNER_TEMP}/opentaco-started")
  jq -r --arg started "$started" '
    .[] | select((.isMinimized | not) and .createdAt < $started and (.body | contains("Digger run report at "))) | .id
  ' <<< "$all" | while IFS= read -r id; do
    # shellcheck disable=SC2016 # GraphQL variables
    gh api graphql --silent -f id="$id" -f query='
      mutation($id: ID!) { minimizeComment(input: {subjectId: $id, classifier: OUTDATED}) { clientMutationId } }' < /dev/null ||
      warn "Could not hide an outdated plan comment."
  done
}

case "$mode" in
  progress)
    title="$(tr '[:upper:]' '[:lower:]' <<< "$phase") running…"
    ;;
  finish)
    if [[ "${OPENTACO_OUTCOME:?}" == "success" ]]; then
      title=$([[ "$phase" == "Apply" ]] && echo "applied" || echo "plan ready")
    else
      title="$(tr '[:upper:]' '[:lower:]' <<< "$phase") failed"
    fi
    if [[ "$OPENTACO_OUTCOME" == "success" && -z "$(rows)" ]]; then
      title="nothing to $(tr '[:upper:]' '[:lower:]' <<< "$phase")"
    fi
    if [[ -n "$(rows)" ]]; then
      body "$title" | tail -n +2 >> "${GITHUB_STEP_SUMMARY:?}"
    fi
    ;;
  *)
    echo "Unknown mode ${mode}" >&2
    exit 2
    ;;
esac

if ! all=$(comments); then
  warn "Could not list the PR's comments."
  exit 0
fi
upsert_summary "$title" "$all" || warn "Could not update the summary comment."
# A merged PR keeps its last plan visible, next to what was applied
if [[ "$mode" == "finish" && "$phase" == "Plan" ]]; then
  hide_outdated "$all"
fi

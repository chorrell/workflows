#!/usr/bin/env bash
# Checks a Terraform plan before OpenTaco reports or applies it. The action puts this on PATH, and the caller's digger.yml
# runs it in each project directory:
#
#   plan-guard.sh "$DIGGER_PLANFILE"   after a plan step, with the plan OpenTaco just made
#   plan-guard.sh --fresh              before an apply step when a PR merges, which plans again: back up the state, then
#                                      make that plan and check it
#
# --fresh refuses to apply against empty state, which would try to create every resource again (a missing or misnamed
# state object in R2). A new project has no state yet: commit an empty .allow-empty-state file in its directory for its
# first apply, and remove it afterwards.
#
# Every plan goes through the caller's policies in policy/ (Conftest), or the directory in PLAN_GUARD_POLICY. When
# PLAN_GUARD_NO_CHANGES is true (Dependabot PRs), a plan with any change fails too, so auto-merge leaves it for review.
#
# Each check leaves a result file for opentaco-comments.sh, which turns them into the PR's summary comment.
#
# Drift detection reuses the plan steps but only reports, so the action sets PLAN_GUARD_SKIP to true there.
set -euo pipefail

if [[ "${PLAN_GUARD_SKIP:-false}" == "true" ]]; then
  exit 0
fi

usage="usage: plan-guard.sh <planfile> | --fresh"
target=${1:?$usage}
workspace=${GITHUB_WORKSPACE:?}
policy="${workspace}/${PLAN_GUARD_POLICY:-policy}"

# The directory within the repository names the project; a project at the root takes the repository's name
root=$(cd "$workspace" && pwd -P)
project=$(pwd -P)
project=${project#"$root"}
project=${project#/}
project=${project:-${GITHUB_REPOSITORY##*/}}
slug=${project//\//_}

json="${RUNNER_TEMP:?}/${slug}-plan.json"
results="${RUNNER_TEMP}/opentaco-results"
mkdir -p "$results"
rm -f "$json"

reason="The check stopped early; see the run log."
record() {
  local status=$? counts='{}'
  if [[ -s "$json" ]]; then
    # Counted as Terraform does: a replace is one add and one destroy
    counts=$(jq '[.resource_changes[]? | select(.mode == "managed") | .change] | {
      import: map(select(.importing)) | length,
      add: map(select(.actions | index("create"))) | length,
      change: map(select(.actions == ["update"])) | length,
      destroy: map(select(.actions | index("delete"))) | length
    }' "$json") || counts='{}'
    counts=$(jq --argjson counts "$counts" '
      $counts + {outputs: ([.output_changes[]? | select(.actions != ["no-op"])] | length)}
    ' "$json") || counts='{}'
  fi
  if [[ "$status" -eq 0 ]]; then
    reason=""
  fi
  jq -n --arg project "$project" --arg reason "$reason" --argjson ok "$([[ "$status" -eq 0 ]] && echo true || echo false)" \
    --argjson counts "$counts" '{project: $project, ok: $ok, reason: $reason} + $counts' \
    > "${results}/${slug}.json" || true
  # Post the summary now, before OpenTaco comments its first plan, so it comes first on the PR. Never fails the check.
  if command -v opentaco-comments.sh > /dev/null; then
    opentaco-comments.sh progress || true
  fi
}
trap record EXIT

fail() {
  reason=$2
  echo "::error title=${1}::${project}: ${2}"
  exit 1
}

# One setting from the s3 backend block, whichever file it's in
backend_setting() {
  cat ./*.tf | awk -v name="$1" '
    /^[[:space:]]*backend[[:space:]]+"s3"/ { inside = 1 }
    inside && $1 == name && $2 == "=" { gsub(/"/, "", $3); print $3; exit }
  '
}

if [[ "$target" == "--fresh" ]]; then
  # Terraform and the AWS CLI read the R2 credentials from the job environment
  : "${AWS_ACCESS_KEY_ID:?}" "${AWS_SECRET_ACCESS_KEY:?}"
  # It fails, rather than printing nothing, when there is no state yet
  state=$(terraform state list) || state=""
  if [[ -z "$state" && ! -e .allow-empty-state ]]; then
    fail "Empty state" "The state is empty, so an apply would create every resource again. Check the backend key, or add .allow-empty-state for a new project."
  fi

  # R2 has no object versioning, so keep a copy of the state as it was before each apply, next to it in the bucket
  bucket=$(backend_setting bucket)
  key=$(backend_setting key)
  if [[ -z "$bucket" || -z "$key" ]]; then
    fail "No backup" "Could not read the s3 backend's bucket and key, so the state can't be backed up."
  fi
  backup="s3://${bucket}/backups/${key%/terraform.tfstate}/$(date -u +%Y%m%dT%H%M%SZ)-${GITHUB_SHA:0:12}.tfstate"
  reason="Could not back up the state; see the run log."
  # R2 takes region "auto", and rejects the checksums newer AWS CLIs send by default
  terraform state pull | AWS_DEFAULT_REGION=auto AWS_REQUEST_CHECKSUM_CALCULATION=when_required \
    AWS_RESPONSE_CHECKSUM_VALIDATION=when_required aws s3 cp --only-show-errors - "$backup"
  echo "${project}: state backed up to ${backup}"

  reason="The plan before the apply failed; see the run log."
  plan_file="${RUNNER_TEMP}/${slug}.tfplan"
  terraform plan -input=false -lock=false -out="$plan_file" > /dev/null
else
  plan_file=$target
fi

reason="Could not read the plan; see the run log."
terraform show -json "$plan_file" > "$json"

data=()
if [[ -d "${policy}/data" ]]; then
  data=(--data "${policy}/data")
fi
policy_log="${RUNNER_TEMP}/${slug}-policy.log"
if ! conftest test "$json" --policy "$policy" ${data[@]+"${data[@]}"} --no-color 2>&1 | tee "$policy_log"; then
  # "FAIL - <file> - <namespace> - <message>"
  denied=$(sed -n 's/^FAIL - [^ ]* - [^ ]* - //p' "$policy_log")
  fail "Policy" "${denied:-The policy check did not run; see the run log.}"
fi

if [[ "${PLAN_GUARD_NO_CHANGES:-false}" == "true" ]]; then
  changes=$(jq '[.resource_changes[]? | select(.change.actions != ["no-op"] and .change.actions != ["read"])] | length' "$json")
  if [[ "$changes" -gt 0 ]]; then
    fail "Plan has changes" "${changes} resource change(s) on a Dependabot PR. Review the plan before merging."
  fi
  echo "${project}: no changes"
fi

#!/usr/bin/env bash
# Stands in for the OpenTaco CLI in drift detection. When a project's plan fails (an expired token, say), OpenTaco
# v0.6.157 only logs the error and exits 0, so drift detection could stop working while every run stays green. This
# fails the run instead, after every project has been checked.
set -euo pipefail

log="${RUNNER_TEMP:?}/opentaco-drift.log"
"$(dirname "$0")/digger-cli" "$@" | tee "$log"

failed=$(sed -n 's/^.*level=ERROR msg="Failed to run commands".* project=\([^ ]*\).*$/\1/p' "$log" | sort -u)
if [[ -n "$failed" ]]; then
  while IFS= read -r project; do
    echo "::error title=Drift check failed::${project}: could not check for drift; see the log above."
  done <<< "$failed"
  exit 1
fi

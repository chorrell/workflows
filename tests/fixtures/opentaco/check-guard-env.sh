#!/usr/bin/env bash
# Stands in for a caller's plan guard: checks that the workflow provides what one relies on.
set -euo pipefail

if [[ "${PLAN_GUARD_SKIP:?}" == "true" ]]; then
  echo "Drift detection: guard skipped"
  exit 0
fi

: "${PLAN_GUARD_NO_CHANGES:?}" "${AWS_ACCESS_KEY_ID:?}" "${AWS_SECRET_ACCESS_KEY:?}" "${AWS_ENDPOINT_URL_S3:?}"
conftest --version
terraform show -json "${1:?usage: check-guard-env.sh <planfile>}" |
  jq -e '[.resource_changes[].change.actions[]] == ["create"]'

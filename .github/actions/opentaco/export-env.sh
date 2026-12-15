#!/usr/bin/env bash
# Exports the NAME=value lines in PLAIN_ENV and SECRET_ENV to the job's later steps, masking the values in SECRET_ENV.
# An empty value fails: it nearly always means a secret that isn't set, for example one missing from the repository's
# Dependabot secrets. Errors name the variable or line number, never the value.
set -euo pipefail

export_lines() {
  local kind=$1 lines=$2 number=0 line name value escaped
  while IFS= read -r line || [[ -n "$line" ]]; do
    number=$((number + 1))
    line=${line%$'\r'}
    [[ -z "${line//[[:space:]]/}" ]] && continue
    if [[ ! "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then
      echo "::error::Line ${number} of ${kind} is not NAME=value. Multi-line values aren't supported."
      exit 1
    fi
    name=${line%%=*}
    value=${line#*=}
    if [[ -z "$value" ]]; then
      echo "::error::${name} in ${kind} is empty. Is its secret or variable set? Dependabot PRs read only Dependabot secrets."
      exit 1
    fi
    if [[ "$kind" == "secret-env" ]]; then
      # The runner decodes %25 in workflow commands
      escaped=${value//%/%25}
      echo "::add-mask::${escaped}"
    fi
    echo "${name}=${value}" >> "$GITHUB_ENV"
  done <<< "$lines"
}

export_lines env "${PLAIN_ENV:-}"
export_lines secret-env "${SECRET_ENV:-}"

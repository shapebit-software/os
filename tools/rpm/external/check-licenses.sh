#!/usr/bin/env bash
# Fails when an external package's License tag, in FOLDER... (default: every
# feature), is not on Fedora's list of licenses. ShapeBit's brand terms are
# not, so its own packages are left out.
# Usage: check-licenses.sh [FOLDER...]   (called by make validate)
set -euo pipefail
recipes=$(python3 "$(dirname "$0")/recipes.py" "$@")
status=0
while IFS= read -r dir; do
  [[ -n "$dir" ]] || continue
  spec=$dir/$(basename "$dir").spec
  license=$(rpmspec -q --srpm --qf '%{LICENSE}' "$spec")
  license-validate "$license" >/dev/null ||
    { echo "error: $spec: License is not on Fedora's list" >&2; status=1; }
done <<< "$recipes"
exit "$status"

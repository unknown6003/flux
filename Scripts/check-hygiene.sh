#!/usr/bin/env bash
# Fast deterministic gates. No Xcode, Swift toolchain, network, or keychain needed.
# Runs on macOS and Linux. Usage: Scripts/check-hygiene.sh
set -euo pipefail
cd "$(dirname "$0")/.."
export PYTHONDONTWRITEBYTECODE=1

GUARD="$(command -v gtimeout || command -v timeout || true)"
bounded() {
  local limit="$1"
  shift
  if [[ -n "$GUARD" ]]; then
    "$GUARD" --signal=TERM --kill-after=10s "$limit" "$@"
  else
    "$@"
  fi
}

printf '%s\n' '== repo hygiene (Python, shell, JSON, credentials, SwiftPM layout)'
bounded 300s python3 -B -m unittest Scripts/test_repo_hygiene.py

printf '%s\n' '== script helper property tests'
bounded 300s python3 -B -m unittest Scripts/test_script_properties.py

printf '%s\n' 'Hygiene gates passed.'

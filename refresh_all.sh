#!/usr/bin/env bash
# refresh_all.sh — bash equivalent of refresh_all.ps1 (for WSL / mac / linux).
set -euo pipefail

WINDOW_DAYS="${WINDOW_DAYS:-7}"
REFRESH="${REFRESH:-0}"
CLEAN="${CLEAN:-0}"

cd "$(dirname "$0")"

export PYTHONPATH=src
export NVD_API_KEY="${NVD_API_KEY:-5de68a2e-c75b-4c2d-b30e-0f3c22b25db3}"

if [[ "$CLEAN" == "1" ]]; then
  echo ">> cleaning out/ and data/"
  rm -rf out data
fi

python -m pip install -q -r requirements.txt

ARGS=(-m vulnkb_local.run --all --nvd-api --nvd-window-days "$WINDOW_DAYS" --epss-source api-filter)
[[ "$REFRESH" == "1" ]] && ARGS+=(--refresh)

echo ">> python ${ARGS[*]}"
time python "${ARGS[@]}"

[[ -f out/summary.txt ]] && { echo; echo "----- out/summary.txt -----"; cat out/summary.txt; }

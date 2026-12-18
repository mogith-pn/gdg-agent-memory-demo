#!/usr/bin/env bash
# Smoke test: health -> retain -> wait -> recall -> delete test bank.
# Usage:
#   BASE_URL=http://localhost:8080 ./smoke.sh            # via `make proxy`
#   BASE_URL=https://... TOKEN=<id-token> ./smoke.sh     # direct (CI)
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
BANK="smoke-$(date +%s)"
WAIT_SECONDS="${WAIT_SECONDS:-120}"

auth=()
if [[ -n "${TOKEN:-}" ]]; then auth=(-H "Authorization: Bearer ${TOKEN}"); fi

call() { # method path [json]
  if [[ $# -ge 3 ]]; then
    curl -sS --fail-with-body -X "$1" "${auth[@]}" -H 'Content-Type: application/json' \
      "${BASE_URL}$2" -d "$3"
  else
    curl -sS --fail-with-body -X "$1" "${auth[@]}" "${BASE_URL}$2"
  fi
}
# shellcheck disable=SC2329
cleanup() { call DELETE "/v1/default/banks/${BANK}" >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo "1/3 health..."
call GET /health >/dev/null
echo "    ok"

echo "2/3 retain into bank ${BANK}..."
call POST "/v1/default/banks/${BANK}/memories" \
  '{"items":[{"content":"In the showtime service, IST is UTC+5:30. Converting with a +5 hour offset caused wrong show times. Fix: use zoneinfo Asia/Kolkata.","context":"smoke test"}]}' >/dev/null
echo "    ok"

echo "3/3 recall (facts take ~20-45 s to become searchable)..."
deadline=$((SECONDS + WAIT_SECONDS))
while (( SECONDS < deadline )); do
  count=$(call POST "/v1/default/banks/${BANK}/memories/recall" '{"query":"How should I convert times to IST?"}' \
    | python3 -c 'import json,sys; print(len(json.load(sys.stdin).get("results", [])))')
  if (( count > 0 )); then
    echo "    ok: ${count} memories recalled after ${SECONDS}s"
    echo "SMOKE TEST PASSED"
    exit 0
  fi
  sleep 5
done
echo "SMOKE TEST FAILED: nothing recalled within ${WAIT_SECONDS}s" >&2
exit 1

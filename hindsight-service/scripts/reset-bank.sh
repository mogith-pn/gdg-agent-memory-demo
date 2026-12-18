#!/usr/bin/env bash
# Delete the demo memory bank so the next run starts with an empty memory.
# Usage: BASE_URL=http://localhost:8080 BANK=gdg-demo ./reset-bank.sh
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
BANK="${BANK:-gdg-demo}"

read -r -p "Delete ALL memories in bank '${BANK}'? [y/N] " ans
[[ "${ans}" == "y" || "${ans}" == "Y" ]] || { echo "Cancelled."; exit 0; }

curl -sS --fail-with-body -X DELETE "${BASE_URL}/v1/default/banks/${BANK}"
echo
echo "Bank '${BANK}' deleted. It is re-created on the next retain."

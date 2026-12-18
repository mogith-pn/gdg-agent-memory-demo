#!/usr/bin/env bash
# Create the "no memory" control copy of demo-app: same code, same tests,
# but no memory skill, no memory rules and no MCP config.
# Usage: ./scenarios/make-control-copy.sh [target-dir]   (default: ../gdg-demo-control)
set -euo pipefail

cd "$(dirname "$0")/.."
TARGET="${1:-../gdg-demo-control}"

if [[ -e "$TARGET" ]]; then
  echo "Target $TARGET already exists. Remove it yourself or pass another path." >&2
  exit 1
fi

cp -R demo-app "$TARGET"
# Strip everything that tells the agent about team memory.
for f in AGENTS.md .clinerules .vscode/mcp.json cline_mcp_settings.example.json .github/skills; do
  if [[ -e "$TARGET/$f" ]]; then rm -r "${TARGET:?}/$f"; fi
done
cat > "$TARGET/AGENTS.md" <<'EOF'
# Agent instructions

Run tests with: `python -m pytest -q`
EOF

echo "Control copy ready: $TARGET"
echo "IMPORTANT: Cline MCP servers are global. Turn OFF the 'memory' server in Cline before testing this copy."

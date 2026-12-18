# Agent instructions

This repo has a team memory server (MCP server named `memory`, tools `recall` and `retain`).

1. **Before starting any task:** call `recall` with a short description of the task.
   Use what comes back; it's what earlier sessions learned in this codebase.
2. **After a fix is verified** (tests pass): call `retain` once with the lesson:
   the symptom, the root cause, the fix, and the files involved. Write it so a
   future session can reuse it without reading this conversation.
3. Never retain guesses, failed attempts, secrets, or anything not verified.

Run tests with: `python -m pytest -q`

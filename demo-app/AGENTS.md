# Agent instructions


This repo has a team memory server (MCP server named `memory`, tools `recall` and `retain`).


1. **Before starting any task:** call `recall` with a short description of the task,
  `max_tokens: 400` and `budget: "mid"`. Use only the 3-4 results clearly about
  this task; ignore unrelated ones and count duplicates once.
2. **After a fix is verified** (tests pass): call `retain` once with the lesson:
  the symptom, the root cause, the fix, and the files involved. Write it so a
  future session can reuse it without reading this conversation.
3. Never retain guesses, failed attempts, secrets, or anything not verified.


Run tests with: `python -m pytest -q`



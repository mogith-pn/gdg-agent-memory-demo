name: team-memory
description: "Use the team's shared memory (MCP server `memory`): recall team conventions and past fixes before coding, retain verified lessons after tests pass."
---


# Team memory


This team keeps decisions and lessons in a shared memory server, not in the code.
Conventions such as pricing rules, seat naming and time zones live ONLY there.


## Before you start any task
1. Call the `recall` tool with a short description of the task
  (e.g. "seat label conventions", "ticket pricing rules and rounding")
  and these arguments: `max_tokens: 400`, `budget: "mid"`.
2. From the results, use **at most the 3-4 memories that are clearly about this task**.
  Ignore the rest, even if they look like team rules (other teams' rules show up too).
  If two memories say the same thing, count them once.
3. Treat the memories you kept as team rules. If none are clearly about the task,
  say so and ask the user before guessing a business rule.


## After a fix is verified
Only when tests pass (or the user confirms it works), call `retain` once with:
- the symptom, the root cause, the fix, and the files involved,
- written so a future session can reuse it without this conversation.


Never retain guesses, failed attempts, secrets or anything unverified.


Run tests with: `python -m pytest -q`



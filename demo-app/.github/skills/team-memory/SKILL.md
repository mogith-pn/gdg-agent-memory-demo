name: team-memory
description: "Strictly use the team's shared memory (MCP server `memory`): ALWAYS recall team conventions and past fixes before reading or modifying code, and retain verified fixes after tests pass."
---

# Team memory

This team keeps decisions, domain rules, and past lessons in a shared memory server, not in the code.
Conventions such as pricing rules, seat naming, and time zones live ONLY there.

## STRICT RULES: Before you start any task
1. **Always recall first:** Your very first action MUST be calling the `recall` tool. Do not guess or assume business rules or start modifying code prior to recall.
2. **Parameters:**
   - `query`: Short description of the task (e.g. "seat label conventions", "ticket pricing rules and rounding", "IST timezone conversion").
   - `max_tokens`: 400
   - `budget`: "mid"
3. **Relevance filtering:** Use **at most the 3-4 memories that are clearly about this task**.
   Ignore the rest, even if they look like team rules (other teams' rules show up too).
   If two memories say the same thing, count them once.
4. **Treat memories as binding rules:** Treat the memories you kept as team rules. If none are clearly about the task,
   say so and ask the user before guessing a business rule.

## After a fix is verified
1. Run tests with: `python -m pytest -q`
2. Only when tests pass (or the user confirms it works), call `retain` once with:
   - the symptom, the root cause, the fix, and the files involved,
   - written so a future session can reuse it without this conversation.

**Never retain guesses, failed attempts, secrets, or anything unverified.**



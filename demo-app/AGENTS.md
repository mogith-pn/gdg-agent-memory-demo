# Agent instructions

## STRICT MEMORY RULES (NON-NEGOTIABLE)

This repo relies on a team memory server (MCP server named `memory`, tools `recall` and `retain`). Business conventions, timezone settings, and past fixes exist ONLY in memory and are NOT documented in the codebase.

1. **MANDATORY FIRST STEP — ALWAYS RECALL FIRST:**
   - Before writing, modifying, or planning any code or fix, your **VERY FIRST tool call MUST be `recall`**.
   - **DO NOT** make assumptions, guess conventions, or start editing files before executing `recall`.
   - Always call `recall` with:
     - `query`: A concise description of the task or bug symptom (e.g. "time zone conventions", "ticket booking times", "refund cut-off").
     - `max_tokens`: 400
     - `budget`: "mid"
   - Filter memories: Select at most the 3–4 items directly relevant to the current task. Ignore unrelated entries and count duplicate facts once.

2. **TEST BEFORE RETAINING:**
   - Run tests using: `python -m pytest -q`
   - Verify all tests pass before completing the task.

3. **MANDATORY RETAIN AFTER VERIFIED FIX:**
   - Once (and only once) tests pass, call `retain` with the verified lesson:
     - The symptom
     - The root cause
     - The fix and exact files involved
   - Write clearly so future sessions can reuse it directly.
   - **NEVER** retain unverified guesses, failed attempts, secrets, or temporary workarounds.



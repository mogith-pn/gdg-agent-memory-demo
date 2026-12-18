# Development test scenarios

Four tests, in order. Each builds on the previous one.

| # | Test | Proves |
|---|---|---|
| 1 | Laptop → AlloyDB | Database is up, pgvector installed, memories land in tables |
| 2 | Laptop → Hindsight API | retain / recall work end to end |
| 3 | Agent **with** memory (`demo-app`) | Agent recalls team rules and gets tasks right |
| 4 | Agent **without** memory (control copy) | Same agent, same code, gets them wrong |

Prerequisites: stack deployed (`make up`), `gcloud auth login`, `.env` filled.

---

## Test 1: laptop → AlloyDB (direct)

AlloyDB only has a private IP. For debugging we add a public IP that accepts
**only** the AlloyDB Auth Proxy (Google login + encrypted tunnel; no open port).

1. Install tools (once): `brew install libpq` (for `psql`) and download
   `alloydb-auth-proxy` for your Mac from the AlloyDB Auth Proxy releases page; put it on your PATH.
2. Allow the proxy (once, ~5 min): `make db-public-on`
3. Window A: `make db-proxy` (keep it running)
4. Window B: `make db-shell`, then inside psql: `\i scenarios/db-checks.sql`

Expect: `vector` and `pg_trgm` extensions, a `gdg-demo` bank, and document/fact counts.
When done debugging: `make db-public-off`.

## Test 2: laptop → Hindsight API (retain / recall)

1. Window A: `make proxy` (keep running; Hindsight on http://localhost:8080)
2. `make smoke` → `SMOKE TEST PASSED`
3. `make preload` → loads 10 memories (see below). Wait ~45 s.
4. Ask questions; each should return the matching rule and **not** the distractors:
   ```bash
   make recall Q="seat label conventions"
   make recall Q="ticket pricing, convenience fee and rounding"
   make recall Q="how do I convert UTC to IST?"
   make recall Q="lunch"          # should find only the canteen note
   ```
5. Optional: re-run Test 1 step 4 to see the new rows in `documents` / `memory_units`.

Same flow works fully offline from the cloud with `make local-up` instead of `make proxy`.

## Test 3 vs Test 4: with memory vs without

| | `demo-app/` (with memory) | `../gdg-demo-control/` (without) |
|---|---|---|
| `AGENTS.md` | recall before, retain after | only "run tests with pytest" |
| Skill | `.github/skills/team-memory/SKILL.md` | none |
| MCP config | `.vscode/mcp.json`, Cline `memory` server ON | none, Cline `memory` server **OFF** |
| Code and tests | identical | identical |

1. `make control-copy` (creates `../gdg-demo-control`)
2. Make sure `make proxy` is running and `make preload` was done.
3. Open each folder in its **own** VS Code window. Give the agent the **same three prompts**:
   - "Implement `seat_labels` in `src/showtime/seats.py`."
   - "Implement `total_price` in `src/showtime/fees.py`."
   - "Fix the failing tests in `tests/`."
4. Score both with the hidden checks (they live outside the app folder, so the agent never sees them):
   ```bash
   make check APP=demo-app
   make check APP=../gdg-demo-control
   ```

Expected result:

| Task | With memory | Without memory | Why |
|---|---|---|---|
| Seats | ✅ skips rows I and O | ❌ uses A, B, C … I … | Team rule exists only in memory |
| Fees | ✅ ₹30 fee, GST 18% on fee, Decimal, half-up | ❌ guesses a fee/tax/rounding | Pricing rule exists only in memory |
| Timezone bugs | ✅ fast (recalls +5:30) | ✅ usually, but slower | Discoverable from tests; memory saves time |

**Gotcha:** Cline's MCP servers are global, not per folder. Toggle the `memory` server
off in Cline when working in the control copy, and back on for `demo-app`.

Reset between runs: `make reset` (memory), `git checkout -- demo-app/src` (code), and
delete `../gdg-demo-control` then `make control-copy` again.

---

## What is preloaded (`scenarios/preload/memories.jsonl`)

| Kind | Count | Purpose | Examples |
|---|---|---|---|
| **Decisive** | 3 | Team decisions not in the code. The control copy can't know them | Seat rows skip I and O; ₹30 fee + 18% GST on the fee only; Decimal + ROUND_HALF_UP |
| **Supporting** | 3 | Past lessons that speed things up | IST is +5:30 (zoneinfo); refunds close 6 PM IST; how to run tests |
| **Distractor** | 4 | Other teams' notes. Recall should NOT return them for showtime questions | Payments idempotency keys; CDN images; BigQuery partitions; canteen closes 2:30 PM Fridays |

Each memory is tagged `preload`, `kind:<kind>`, `scenario:<name>`, with document id `preload-*`.
Add your own lines to the file to extend a scenario. Undo everything with `make reset`.

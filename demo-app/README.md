# demo-app: the code the agent fixes on stage

A tiny movie-ticket service with **two planted bugs, same root cause**: IST is treated
as UTC+5 instead of UTC+5:30. The tests fail on purpose until both are fixed.

## Connect the agent to memory
1. In another terminal: `make proxy` (from the repo root). Memory is now at `http://localhost:8080`.
2. **Cline:** MCP Servers → Configure → paste `cline_mcp_settings.example.json`.
   **Copilot (VS Code):** `.vscode/mcp.json` is picked up automatically.
3. Open the `demo-app/` folder in VS Code (so `AGENTS.md` / `.clinerules` apply).

## Demo script
| Step | You say / do | What the audience sees |
|---|---|---|
| 0 | `make reset` before the talk | Empty memory |
| 1 | Session 1: "Ticket times are wrong. Fix `test_booking.py`." | Agent calls `recall` (empty), investigates, fixes `booking.py`, tests pass, calls `retain` |
| 2 | Wait ~30-45 s (talk over it) | Memory extracts the lesson in the background |
| 3 | **New session**: "Refund cut-off is wrong. Fix `test_refunds.py`." | Agent calls `recall` → gets "IST is +5:30, use `zoneinfo`" → fixes `refunds.py` straight away |

## Reset the code between rehearsals
```bash
git checkout -- demo-app/src   # brings the bugs back
```

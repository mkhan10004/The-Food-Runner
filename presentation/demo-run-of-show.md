# Final Demo Run of Show (21 minutes)

Use one continuous 20–25 minute recording with both team members visible or clearly audible. Both members should state their own work and answer the defense question tied to their ownership. The PowerPoint file is `The_Food_Runner_Final_Demo.pptx`.

| Time | Slide | Presenter | Action / evidence |
|---|---:|---|---|
| 00:00–00:30 | 1 | Both | Introduce The Food Runner, undergraduate scope, names. |
| 00:30–02:00 | 2 | Afeef | State target user, coordination problem, MVP scope, and exclusions. |
| 02:00–03:30 | 3 | Samad | Trace the seven order milestones and the actor authorized at each stage. |
| 03:30–05:00 | 4 | Afeef | Explain Flutter/Riverpod/GoRouter and report each Firebase service status as shown. |
| 05:00–07:00 | 5 | Afeef | On device, customer places one order; restaurant account opens and advances it; show customer-side update. Cite the included browse/queue screenshots. |
| 07:00–10:00 | 6 | Samad | Open the same ready offer on driver A and driver B; attempt acceptance close together; show the committed assignment, losing driver’s conflict, refreshed state, and unauthorized action denial. State whether the result is live or from a named test log. |
| 10:00–11:30 | 7 | Samad | Show location-unavailable/stale behavior and explain how order-state progress continues independently. Do not claim live coordinate tracking from the unavailable-state screenshot. |
| 11:30–13:00 | 8 | Samad | Explain the bounded Featured AI Logic contract, synthetic inputs, output validation, and fallback. |
| 13:00–15:30 | 9 | Samad | Run the same fixed 12 scenarios for nearest and the recommendation/fallback. Show the actual per-case response/log. The displayed nearest/fallback metrics are recomputed from the proposal fixture, not from a service response. If the external output is unavailable, say that plainly. |
| 15:30–17:30 | 10 | Both | Report test results from actual logs; distinguish team-reported pass claims from attached runner output. Show filenames and command. |
| 17:30–19:00 | 11 | Afeef | Explain least-privilege checks, privacy, role boundaries, and limitations visible from the implementation. |
| 19:00–20:30 | 12 | Both | Each member explains their ownership, one challenge, and one limitation. Mention the iteration only as supported by actual before/after evidence or as team-reported feedback. |
| 20:30–21:00 | 13 | Both | Summarize; answer clarifying questions. |

## U1 evidence checklist (Afeef leads; Samad operates driver B)

- Customer submits a valid order once and sees its order ID/status.
- Restaurant account accepts and progresses it to ready.
- Customer and restaurant views show the synchronized state.
- Two drivers try to claim the same ready order; show exactly one winner and the other’s denied/conflict result.
- Show a role-specific view and one action that the wrong role cannot perform.
- State which visible proof comes from the live demo, a test, or a screenshot.

## U2 evidence checklist (Samad leads; Afeef opens recommendation view)

- Run the exact proposal fixture `assignment_scenarios_v1.json` (12 cases; count case 12 once while testing timeout/429 recovery as specified).
- For each method, show selected ID/source, selected ETA/distance, invalid or abstained result, and latency where captured.
- Compare nearest-driver to the bounded scorer and deterministic fallback using feasibility rate, lateness rate (>30 min), mean selected distance, and infeasible-abstention rate.
- The provided report recalculates nearest and deterministic fallback only. It does not include the claimed external scorer output; do not present the baseline figures as scorer measurements.

## Presenter defense prompts

- **Afeef / F5 + C3:** Trace one delivered review from the UI to its stored path. Explain how ownership and the seven-day edit window are enforced; if rules/function source is not in the submitted repo, say so.
- **Samad / F4 + C4:** Trace the acceptance transaction. Explain which condition prevents a second claim and show the race result or actual automated test output.

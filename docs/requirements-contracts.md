# Requirements Contracts and Technical Decision Records

This record carries the measurable undergraduate contracts from the approved Milestone 1 proposal into the final implementation review. Test paths below are the **named evidence plan** from that proposal; the uploaded evidence bundle includes only `sign_in_test.dart` and selected app screenshots, so the presence and outcomes of every planned test must be checked against the final GitHub checkout.

## Core feature acceptance contracts

| ID / owner | Normal path | Invalid input / authorization | Boundary | Offline or service failure | Planned named evidence |
|---|---|---|---|---|---|
| **F1 — Authentication and role routing / Afeef** | Customer, restaurant, and driver accounts reach their role home within **3 seconds** on the test network. | Wrong credentials and pending roles get a generic error; foreign-role routes/actions are denied. | Empty or malformed email and password shorter than the configured minimum are blocked before Auth call. | Timeout offers retry and preserves the email; retry does not create duplicate profile. | `test/auth/auth_form_test.dart`; `integration_test/auth_role_routing_test.dart`; `firestore_rules_test.dart`; `auth_emulator.log` |
| **F2 — Search, filters, menu / Afeef** | Search by restaurant name/cuisine; combined filters show category, price, and availability. | Unavailable/closed item cannot enter an orderable cart. | Query longer than **60 characters** is bounded; page size at most **20**. | Cached catalog is labeled stale and cannot be submitted as current; retry preserves filters. | `test/features/restaurant_search_test.dart`; `test/features/menu_state_test.dart`; `integration_test/catalog_offline_test.dart`; `firestore_catalog_emulator.log` |
| **F3 — One-time order and status / Samad** | One valid order creates one `placed` document with integer cents and server time; authorized status update is visible within **3 seconds**. | Reject empty cart, quantity 0 or 21, unavailable item, stale price, note over **200 characters**. | Accept quantity **1–20**; accept **10** lines and reject 11; repeating the same idempotency key creates one order. | No success message before server acknowledgement; status writes are disabled offline. | `test/features/order_validation_test.dart`; `functions/test/create_order.test.ts`; `integration_test/order_status_sync_test.dart`; `create_order_emulator.log` |
| **F4 — Driver actions and race / Samad** | Eligible driver can decline own open offer; acceptance reserves it; assigned driver can complete only after pickup. | Wrong role, full driver, unassigned driver, and illegal stage are denied. | Capacity **2** accepts a second active job and rejects a third; **20 concurrent accepts** yield exactly one winner and one assignment. | Offline acceptance fails closed; retry returns the existing winner without another assignment. | `functions/test/accept_assignment_race.test.ts`; `test/features/driver_job_actions_test.dart`; `driver_accept_race_test.dart`; `assignment_transaction_emulator.log` |
| **F5 — History and one editable review / Afeef** | Delivered order remains after restart; owner creates/edits one review within **7 days**. | Deny non-owner, non-delivered order, rating outside 1–5, comment over **500 characters**, and edit after window. | Rating **1** and **5**, comment **500** accepted; deterministic review ID prevents duplicate. | Offline cache is labeled; offline edit reconciles with server validation on reconnect. | `test/features/order_history_review_test.dart`; `functions/test/save_review.test.ts`; `firestore_rules_test.dart`; `review_emulator.log` |
| **F6 — Permission-safe location / Samad** | Assigned foreground driver may publish at most once per **10 seconds**; customer sees a fresh point and progress. | Deny wrong actor, invalid coordinate, wrong status, and cross-customer read. | At **60 seconds** without update show stale; at **300 seconds** show lost; a new point restores fresh status. | Permission denial/offline never labels a point live; order status keeps updating independently. | `test/features/location_freshness_test.dart`; `functions/test/publish_location.test.ts`; `firestore_rules_test.dart`; `location_permission_emulator.log` |
| **F7 — Bounded assignment recommendation / both** | Rank only eligible driver IDs and show distance/load/ETA, reason codes, and result source. | Discard malformed output, unknown/ineligible IDs, duplicate/non-contiguous ranks, or unsupported reasons. | At most **5** candidates; eligibility: online status under **60 seconds**, load below capacity, distance **0–25 km**, ETA **1–45 minutes**; no feasible candidate means abstain. | **8-second** timeout, HTTP 429/5xx, invalid response, or low confidence uses deterministic fallback; no invented candidate. | `functions/test/assignment_contract.test.ts`; `test/features/assignment_explanation_test.dart`; `tools/evaluate_assignment_scenarios.ts`; `assignment_scenarios_v1.json`; dated evaluation report |

## Must-Solve Challenges and decision records

### C1 — Three distinct user experiences

- **Problem:** A customer, restaurant staff member, and driver have different actions. A stale or shared route must not expose another role’s controls.
- **Acceptance:** All three test roles reach separate home views; each sees its own actions and none of the other roles’ actions; a foreign-role deep link returns to the authorized home; role-negative server calls are denied.
- **Decision:** A single Flutter app with guarded role routes and separate role pages is selected over three separate apps. Three apps improve package separation but duplicate navigation, auth setup, and release work for this undergraduate MVP. UI-only guards are rejected as the security boundary because a modified client can bypass them; backend checks remain required.
- **Evidence:** `integration_test/three_role_journey_test.dart`; `functions/test/role_authorization.test.ts`; seeded demo accounts; live demonstration of three roles and one denied action.

### C2 — Real-time order status synchronization

- **Problem:** Two or more clients need to converge on the same order state; a stale client must not overwrite a newer transition.
- **Acceptance:** In **19 of 20** emulator trials, the other client displays the committed transition within **3 seconds**; invalid transitions are rejected in **100%** of attempts; reconnect displays current state within **5 seconds**; one event is written for each valid transition.
- **Decision:** Firestore snapshot listeners with server-validated state transitions are selected over periodic polling. Polling is simpler, but increases staleness and reads and widens the race window. Cached data must be marked stale; server validation is authoritative.
- **Evidence:** `integration_test/order_status_sync_test.dart`; `functions/test/transition_order_concurrency.test.ts`; `tools/run_order_sync_scenario.sh`; emulator log; live two-client update.

### C3 — Role-based data access

- **Problem:** Order records may contain customer notes, restaurant details, driver identity, and location. A role should receive only the fields and operations it needs.
- **Acceptance:** Emulator allow/deny matrix passes **100%** for: owner customer allowed; unrelated customer denied; assigned restaurant staff allowed; unrelated restaurant denied; assigned driver allowed; unrelated driver denied; direct client status writes denied; cross-account location denied.
- **Decision:** Deny-by-default rules, minimal data exposure, membership/role checks, separate location paths, and validated server operations are selected over reading broad documents and hiding fields in widgets. The latter saves implementation time but exposes data to modified clients.
- **Evidence:** `functions/test/firestore_rules_matrix.test.ts`; `test/firestore_rules_test.dart`; emulator log; Rules Simulator; live allowed and denied reads.

### C4 — Driver assignment by proximity and load

- **Problem:** The nearest driver may be offline, stale, at capacity, or too slow; two drivers must not claim one order.
- **Acceptance:** Eligible iff online status age is under **60 seconds**, active load is below **2**, ETA is at most **45 minutes**, and pickup distance at most **25 km**. No ineligible driver is selected. **20 concurrent claims** produce exactly one winner. Service failure uses fallback; no feasible candidate abstains.
- **Decision:** Nearest-only is retained as an explainable comparator but rejected as the sole recommendation because it ignores load and ETA. A bounded cloud scoring endpoint may rank eligible candidates; validation and deterministic fallback handle bad outputs. The endpoint does **not** own the order; a server-validated transaction must reserve the assignment.
- **Evidence:** `functions/test/assignment_ranking_and_fallback.test.ts`; `functions/test/accept_assignment_race.test.ts`; `tools/evaluate_assignment_scenarios.ts`; versioned fixture; live candidate, race, and no-feasible demonstrations.

## Featured AI Logic Contract

### Boundary and contract

The proposal places a bounded recommendation in the normal ready-order workflow. It is not a chat screen and cannot assign a driver. The planned server callable `suggestDriverAssignment` receives the order identifier, loads authoritative features, filters candidates, calls Gemini 2.5 Flash, validates a constrained response, and returns a recommendation. Only a driver's explicit acceptance followed by the assignment transaction changes ownership. The supplied code excerpt does not include the scorer implementation or a verified endpoint run; the team reports that fixed-scenario evaluation was run, but its per-case output was not present in the files reviewed for this package.

```json
{
  "schemaVersion": 1,
  "order": {"orderId": "demo-order-104", "readyAtEpochSeconds": 1795032000, "maxEtaMinutes": 45},
  "candidates": [
    {"driverId": "demo-driver-a", "distanceKm": 1.8, "activeLoad": 1, "capacity": 2, "etaMinutes": 12, "online": true}
  ]
}
```

```json
{
  "schemaVersion": 1,
  "rankedCandidates": [
    {"driverId": "demo-driver-a", "rank": 1, "reasonCodes": ["BALANCED_LOAD", "FEASIBLE_ETA"]}
  ],
  "selectedDriverId": "demo-driver-a",
  "confidenceBand": "medium",
  "source": "model"
}
```

Only `BALANCED_LOAD`, `FEASIBLE_ETA`, and `SHORT_PICKUP` reason codes are allowed. Ranks must be unique and contiguous. Returned IDs must belong to the eligible input set. No free-text explanation is accepted.

### Data provenance, privacy, and evaluation

Use only the proposal’s 12 synthetic scenarios, versioned as `assignment_scenarios_v1.json`. Send pseudonymous IDs and numeric distance/load/ETA/capacity; omit names, emails, addresses, notes, exact live coordinates, and account UIDs. Do not log the raw request. Record scenario ID, service status, latency, validation outcome, source, and selected synthetic ID.

The nearest-driver comparator sorts eligible candidates by distance, then ETA, then ID. The deterministic service-failure fallback minimizes:

`0.50 × (ETA / 45) + 0.30 × (activeLoad / capacity) + 0.20 × (distanceKm / 25)`

Ties break by ETA, then driver ID. The output is evaluated on the same 12 scenarios using: (1) feasibility rate = valid feasible selections / scenarios with at least one feasible candidate; (2) lateness rate = selected ETAs >30 minutes / all selected assignments; (3) mean selected distance = sum of selected distances / assignments; and (4) infeasible abstention rate = abstentions when no candidate is feasible / no-feasible scenarios. Targets for feasibility and infeasible abstention are **100%**.

### Uncertainty and fallback

On an 8-second timeout, 429/5xx, malformed output, unknown or ineligible ID, or low confidence, discard the response and use the deterministic fallback. If no candidate is eligible, abstain with “No eligible driver. Refresh when a driver becomes available.” Show the result source and input values; never invent a driver or promise a delivery time.

## Rubric trace

| Undergraduate rubric area | Evidence location |
|---|---|
| Engagement and collaboration | `README.md` ownership matrix; GitHub issues/PRs/commits; recorded two-person demo |
| Understanding of concepts | Architecture trace from Flutter page → state/backend → Firebase operation; live change by each owner |
| Firebase integration | `docs/architecture.md`, service status, screenshots and service-specific verification logs |
| Creativity/problem-solving | C1–C4 decisions and measured outcomes above |
| Assignment logic | Featured contract, fixed dataset, comparator, fallback, and report in `docs/assignment-evaluation.md` |
| Reliability/testing | F1–F7 criteria, C1–C4 concurrency/access/offline tests, `docs/test-results.md` |
| Milestones/scope | Proposal PDF, milestone tag for proposal only, README and final evidence index |
| Code quality/security | `docs/security.md`, actual rules/functions review, clean build and no client server secrets |
| Transparency/ownership | `AI_Usage_Log.md`, named ownership, attributable Git history, live defense |
| Presentation/reflection | 20–25 minute two-person presentation, FOO-U1/U2, `docs/reflection.md` |

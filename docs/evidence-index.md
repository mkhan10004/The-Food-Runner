# Evidence Index

This index maps each proposal feature/challenge and the two mandatory defense questions to the evidence available in this package. Eight app screenshots are included under `docs/evidence/screenshots/`; Firebase-console screenshots and app screens exposing emails or UIDs are excluded from this public-ready package. The exact measurable criteria, decision records, assignment contract, and planned test names are in [`requirements-contracts.md`](requirements-contracts.md).

**Evidence labels:** `Observed` means the supplied screenshot or source visibly supports the behavior. `Team-reported` means the team reported a test/result, but the runner output is not in the uploaded file set. `Not evidenced` means the available artifacts do not show the required proof yet.

| Requirement | Owner | Current evidence | Status and gap |
|---|---|---|---|
| F1 Authentication and role routing | Afeef | `sign_in_test.dart`, uploaded source `main(2).dart`; customer/kitchen sign-in screenshots were not bundled because they show account emails. Firebase Auth account-list screenshot was excluded because it exposes account identifiers. | Sign-in and roles observed. Auth test pass is team-reported; add test-run output and role-denial proof. |
| F2 Restaurant discovery and menu | Afeef | `evidence/screenshots/F2_restaurant_browse.jpg`; Firebase console restaurant/menu screenshot withheld from package because it contains project/account context. | Browse and restaurant data observed. Menu item availability/closed-state test not shown in supplied screenshots. |
| F3 Order creation and status transitions | Samad | `evidence/screenshots/F3_order_placed_restaurant_actions.jpg`, `F3_order_accepted.jpg`, `F3_order_preparing.jpg`, `F3_order_ready.jpg`; delivered-state screenshot was provided but withheld because it exposes a driver UID. | Included screenshots show placed through ready; a delivered-state screenshot was supplied but withheld because it exposes a driver UID. Automated test outputs and refresh/relaunch proof need repo links. |
| F4 Driver accept/decline/complete | Samad | `evidence/screenshots/F4_driver_open_offer.jpg`; assigned-state screenshot was provided but withheld because it exposes a driver UID. | Single driver offer and assigned delivery observed. Competing simultaneous acceptance winner/loser evidence not supplied. |
| F5 Order history and editable review | Afeef | Uploaded source `main(2).dart` includes review read/write UI; no review screenshot was identified in the supplied set. | Not evidenced in screenshots. Add delivered-order review and edit proof plus ownership test output. |
| F6 Permission-safe location/progress | Samad | `evidence/screenshots/F6_location_unavailable_status_continues.jpg`; this proves the unavailable-state message and independent order progress, not a successful fresh-coordinate update. | Loss/unavailable state observed. Successful waypoint sharing and cross-account denial not shown. |
| F7 Assignment recommendation | Both | Proposal contract; `main.dart` and `backend.dart` source excerpts; fixed-case results are computed in `docs/assignment-evaluation.md` | Code excerpts do not include scoring implementation or a model output report. Deterministic baseline analysis is computed from proposal cases; actual external scorer comparison remains unverified. |
| C1 Three distinct user experiences | Afeef | Customer browse, kitchen queue, and driver jobs: `evidence/screenshots/F2_restaurant_browse.jpg`, `C1_kitchen_queue.jpg`, `F4_driver_open_offer.jpg` | Three role views observed; unauthorized route/action denial test not shown. |
| C2 Real-time status synchronization | Samad | Order status screenshots from different stages; source uses Firestore snapshots | Sequence is observed. A timed two-client sync trial with latency/result output is not supplied. |
| C3 Role-based data access | Afeef | Firebase Auth users and Firestore collections/screens; source contains role routing | Data exists by role; deployed allow/deny rules matrix and test logs are not supplied. |
| C4 Proximity/load assignment and race safety | Samad | Driver offer and assigned state screenshots; proposal fixed-case contract | One assignment is visible in the supplied but withheld UID-bearing screenshot. Proximity/load evaluation output and concurrent two-driver trace are not included in this package. |
| FOO-U1 presentation | Afeef leads; Samad operates second driver | Order-flow screenshots above | Deck includes presenter roles. Add final video URL and timestamp after recording; show winner and losing driver live. |
| FOO-U2 presentation | Samad leads; Afeef opens staff recommendation view | Proposal contract and deterministic calculations in assignment report | Deck reports computed baseline results and labels the scorer result unverified. Insert actual evaluation output and recording timestamp if available. |

## GitHub traceability fields to complete

The repository URL is `https://github.com/mkhan10004/The-Food-Runner`. The supplied information does not include per-feature issue IDs, PR links, or a final commit SHA. Add those references to the table as real GitHub links before the final submission. Do not use the repository homepage as a substitute for issue/PR traceability.

## Included screenshot inventory

- `evidence/screenshots/F2_restaurant_browse.jpg` — customer restaurant browse
- `evidence/screenshots/C1_kitchen_queue.jpg` — restaurant order queue
- `evidence/screenshots/F3_order_placed_restaurant_actions.jpg` — placed order and restaurant actions
- `evidence/screenshots/F3_order_accepted.jpg` — accepted state
- `evidence/screenshots/F3_order_preparing.jpg` — preparing state
- `evidence/screenshots/F3_order_ready.jpg` — ready state
- `evidence/screenshots/F4_driver_open_offer.jpg` — driver offer controls
- `evidence/screenshots/F6_location_unavailable_status_continues.jpg` — location unavailable while order timeline continues

Sign-in, assignment/delivered views, and Firebase console screenshots remain in the original user-provided evidence set but are not bundled because they expose account emails or UIDs. The Analytics screenshot identified by the team as fake is excluded completely. Add only reviewed, appropriately redacted copies if the instructor needs them.

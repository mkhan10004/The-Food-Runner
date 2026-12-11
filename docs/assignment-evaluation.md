# Featured Assignment Evaluation

## Scope and evidence boundary

The proposal defines 12 fixed synthetic scenarios and a nearest-driver baseline. This report computes the expected outcomes for the nearest-driver baseline and the deterministic fallback formula from those published scenario inputs. It does **not** claim a completed external scoring/model run: the scorer source, per-scenario returned IDs, provider response log, and evaluation output were not included in the supplied code/evidence files. The team reported that the evaluation works, but the actual scorer output is not present in the available file set. The table is therefore a reproducible recalculation of the proposal fixture’s nearest and deterministic fallback methods, not a claim about the external service result.

## Contract used

Eligibility from the proposal: online status younger than 60 seconds, active load below capacity, distance from 0 to 25 km, ETA from 1 to 45 minutes, and at most five candidates. Capacity is two except where specified. Nearest-driver orders eligible candidates by distance, then ETA, then driver ID.

Deterministic fallback score:

`0.50 × (ETA / 45) + 0.30 × (activeLoad / capacity) + 0.20 × (distanceKm / 25)`

Lowest score wins; ties break by ETA, then driver ID. If no candidate is feasible, the result abstains.

## Recomputed baseline results

The table below transcribes the proposal’s 12 fixed cases. “Fallback result” is calculated using the formula above after filtering ineligible candidates. It is a reproducible calculation from the proposal fixture, not a recorded external service response.

| Case | Feasible candidate(s) | Nearest-driver result | Deterministic fallback result | Reason |
|---:|---|---|---|---|
| 01 | B | B | B | A is at capacity |
| 02 | B | B | B | A exceeds the 45-minute ETA limit |
| 03 | A, B | A | B | Nearest A is slower; fallback favors lower ETA/load |
| 04 | A, B | A | A | Equal values; tie breaks by ID |
| 05 | None | Abstain | Abstain | Both candidates offline |
| 06 | None | Abstain | Abstain | Empty candidate list |
| 07 | None | Abstain | Abstain | Only candidate is at capacity |
| 08 | B | B | B | A’s status is 60 seconds old |
| 09 | A, B | A | B | A is closest; fallback favors B’s lower load/ETA score |
| 10 | A | A | A | A is exactly at the distance and ETA limits |
| 11 | A, B | A | B | Unknown returned ID must be discarded; fallback score selects B |
| 12 | A, B | A | B | Timeout/429 must use fallback; score selects B |

## Metrics from the fixed cases

For this report, lateness means a selected simulated ETA greater than 30 minutes. Abstentions are excluded from the lateness denominator, as in the proposal.

| Metric | Nearest-driver baseline | Deterministic fallback baseline | Calculation |
|---|---:|---:|---|
| Feasibility rate | 100% | 100% | 9 valid selections / 9 cases with at least one feasible candidate |
| Infeasible abstention rate | 100% | 100% | 3 abstentions / 3 cases with no feasible candidate |
| Lateness rate | 44.4% | 11.1% | Nearest: 4 / 9; fallback: 1 / 9 selected ETAs over 30 minutes |
| Mean selected distance | 4.33 km | 5.22 km | Nearest: 39 km / 9; fallback: 47 km / 9 |
| External scorer metric | Not verified | Not applicable | No per-case scorer response or provider run report supplied |

The fallback lowers the fixture’s late-selection rate by choosing lower ETA candidates, while increasing mean distance. The nearest-driver numerator includes case 10 (45-minute ETA) plus cases 03, 11, and 12 (35-minute ETA), so the correct rate is 4/9 = 44.4%. The fixed set has only 12 hand-authored scenarios and does not establish production delivery performance.

## Required next evidence for a complete FOO-U2 claim

1. Run the same versioned 12-case JSON through the actual assignment scorer.
2. Save each returned rank/selection, source (`model`, `baseline_fallback`, or `no_feasible_candidate`), latency, and validation outcome.
3. Recompute feasibility, lateness, and distance from actual scorer results using the formulas above.
4. Attach the run output and code/test links to the evidence index. In the presentation, distinguish calculated baselines from observed scorer results.

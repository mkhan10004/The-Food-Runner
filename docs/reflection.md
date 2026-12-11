# Team Reflection and Next-Step Record

## What the team reports

Afeef reports that Firebase setup initially failed and he reworked the integration until sign-in and app flows worked against the deployed project. Samad reports that the backend hung during development and that restarting the servers restored the workflow. The team says it revised the feature flow to feel more seamless. These notes come from the team’s account; no dated before/after feedback artifact was supplied with the code files.

## What the screenshots show

The supplied app screenshots document a customer browse/sign-in view, a restaurant queue, driver offers, and one order moving through its status timeline to delivery. One screen reports location unavailable while the order timeline continues. Firebase console screenshots show the deployed project, authenticated accounts, Firestore user/restaurant/order collections, and an Android app registration. The team identified one Analytics screenshot as fake, so it is omitted from evidence and conclusions.

## Limits to state during the demo

- The screenshot set shows a single successful assignment, not a simultaneous two-driver acceptance race.
- The location screenshot demonstrates an unavailable state; the supplied screenshot set does not show successful fresh location updates to the customer.
- The visible client code writes orders and stage updates directly through Firestore. The actual deployed Security Rules and Cloud Functions source were not supplied here, so server-enforced authorization and concurrency guarantees remain to be verified from the complete repository.
- The assignment report computes the proposal’s nearest-driver and deterministic fallback baselines. It does not contain the actual external scorer’s per-case output.
- Several Firebase integrations appear in the supplied source and are reported as partial. A source call alone does not establish that deployed service behavior was observed.

## Iteration note

The team describes the change as making the app flow more seamless. The current screenshots show a complete order state sequence, but the specific user feedback, prior screen/behavior, changed implementation, and measured improvement were not supplied. Use the actual before/after evidence in the demo if available; otherwise describe this as a team-reported design iteration without claiming a measured improvement.

## Post-release backlog

1. Verify that account roles cannot be escalated by editing the client-written `users/{uid}` profile.
2. Run and save a two-driver concurrent acceptance test proving one assignment wins and the other receives a conflict.
3. Verify deployed Storage upload, FCM delivery/deep link, Remote Config fetch, Analytics event receipt, and Crashlytics report using safe test data.
4. Add the full rule/function source and emulator/security test output to the repository.
5. Attach the actual 12-case scorer run, then recompute model-versus-baseline metrics.
6. Redact account emails and Firebase UIDs from public evidence screenshots.

This backlog lists verification and documentation work identified from the supplied artifacts. It does not override the team’s report that the app currently works.

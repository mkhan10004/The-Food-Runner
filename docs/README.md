# The Food Runner

**Undergraduate Flutter and Firebase project**  
Final course deadline: December 13, 2026, 11:59 PM  
Team: Mohammed Afeefuddin (@afeefuddin2007) and Muhammad Samad Khan (@mkhan10004)  
Repository: <https://github.com/mkhan10004/The-Food-Runner>  
Firebase project shown in the supplied console evidence: `project2-d5b5f`

## Project summary

The Food Runner coordinates one food order across three roles: a customer places and tracks it, restaurant staff process it, and a driver accepts and completes the delivery. The app uses Flutter and Firebase. The supplied Android APK was reported by the team to install and run on a Samsung Android phone, with `EMULATORS=false`.

The demonstrated order journey reaches `placed`, `accepted`, `preparing`, `ready`, `assigned`, `picked_up`, and `delivered`. The submitted screenshots also show restaurant browsing, a kitchen queue, driver jobs, and the tracking-unavailable message while the order timeline continues.

## Team ownership

| Member | Owned work in the proposal |
|---|---|
| Mohammed Afeefuddin | F1 authentication and role routing; F2 restaurant discovery; F5 order history and reviews; F7 assignment explanation UI and widget tests; C1 role experiences; C3 role-based access controls |
| Muhammad Samad Khan | F3 order creation and status transitions; F4 driver actions; F6 driver location and progress; F7 ranking, baseline, and evaluation; C2 status synchronization; C4 assignment by proximity and load |

Both members share integration and review. Afeef connects checkout and restaurant controls to Samad’s order interface. Samad reviews access-rule changes and supports the integration demo.

## Current evidence summary

The supplied screenshots show the deployed Firebase project, Android app registration, Authentication accounts, Firestore collections, restaurant/menu data, and the Android order flow. Eight app-flow screenshots are included under `docs/evidence/screenshots/`. Firebase-console screenshots and app screens exposing account email addresses or UIDs are not republished here. The Analytics screenshot the team identified as fake is excluded.

The team reports that Flutter/Dart tests, Functions tests, integration/manual checks, invalid/boundary checks, and offline/network-failure checks pass with no failures or skips. The source file supplied here includes `sign_in_test.dart`; the complete test runner output and full source archive were not included in the documentation inputs. See [`docs/test-results.md`](docs/test-results.md) for the distinction between team-reported outcomes and directly inspectable artifacts.

## Architecture and security

- Architecture: [`docs/architecture.md`](docs/architecture.md)
- Security and privacy: [`docs/security.md`](docs/security.md)
- Evidence map: [`docs/evidence-index.md`](docs/evidence-index.md)
- Test record: [`docs/test-results.md`](docs/test-results.md)
- Requirements contracts and challenge decisions: [`docs/requirements-contracts.md`](docs/requirements-contracts.md)
- Assignment evaluation: [`docs/assignment-evaluation.md`](docs/assignment-evaluation.md)
- Signable statements: [`docs/commitment-statements.md`](docs/commitment-statements.md)
- Reflection and backlog: [`docs/reflection.md`](docs/reflection.md)
- Assistance transparency: [`AI_Usage_Log.md`](AI_Usage_Log.md)

## Repository traceability

Create one GitHub issue per feature/challenge and include its F/C acceptance ID in branch names, commits, tests, and pull requests. Use the feature owner as PR author and require review by the other member. Record actual issue/PR URLs and the merged commit SHA in `docs/evidence-index.md`. The `milestone-1-achieved` tag identifies the proposal milestone only; do not present it as proof of final application testing. The current package does not include a verified tag or final commit SHA.

## Build and run

The supplied source targets Android and initializes Firebase from `firebase_options.dart`. The supplied APK was reported as built for the deployed Firebase project with `EMULATORS=false`.

From the project root, restore packages and run the Android app:

```powershell
flutter pub get
flutter run --dart-define=EMULATORS=false
```

Run the supplied sign-in tests from the project root:

```powershell
flutter test test/sign_in_test.dart
```

The full project ZIP was not supplied with the documentation inputs. The individually uploaded sources include `backend.dart`, `main(2).dart`, `firebase_options.dart`, and `sign_in_test.dart`; the project checkout should use its normal `lib/main.dart` and `test/sign_in_test.dart` paths. Verify commands against the final checkout’s `pubspec.yaml` before publishing.

## Demo accounts and data

The app uses synthetic demo restaurants, menu items, orders, and roles. The Firebase console evidence contains account email addresses and user identifiers, so do not publish raw screenshots containing those values. Share any required demo credentials privately through the course’s approved submission channel. No passwords or server credentials belong in this README.

## Release artifacts

- APK: the supplied `app-debug.apk` was reported to install and open on a Samsung Android phone. It is not duplicated inside this documentation ZIP; attach the APK to a GitHub Release and link it here before final hand-in.
- Slide deck: see the accompanying presentation. Add the exported `.pptx` to this repository or link it here.
- Demo video: the professor requires a grader-accessible 20–25 minute video. No recording or URL was supplied. Add the link here after the team records the presentation and checks grader access.

## Scope and limitations

This is a course prototype using synthetic demo data. The uploaded source shows client-side Firestore writes for order creation and stage transitions, along with a transaction for driver acceptance. The Firestore and Storage rules source, Cloud Functions source, complete assignment scorer, full project archive, and assignment run report were not part of the supplied code files. Therefore, server-enforced authorization, simultaneous-acceptance behavior, deployment of all eight required Firebase services, and model-versus-baseline results should be described only to the level supported by the final repository and repeatable evidence.

Items that still require the team’s own action before the whole course submission is complete: add actual issue/PR links and the final commit SHA; record the 20–25 minute video URL; sign/date both member statements; commit full test output; and attach the actual fixed-scenario service output. The proposal, deck, and signable statement template are included here; the signatures and recording must come from the team. Do not represent an unverified item as passed.

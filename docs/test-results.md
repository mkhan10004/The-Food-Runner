# Test Results and Verification Record

## Summary

The team reports that the Flutter/Dart tests, Functions tests, integration/manual tests, invalid/boundary tests, and offline/network-failure tests all passed, with no failed or skipped tests. These are recorded as **team-reported results**. The documentation inputs included `sign_in_test.dart` and app/Firebase screenshots, but did not include a complete test-run transcript, full test source tree, `functions/package.json`, or CI report. This record does not invent test counts or claim an independent rerun.

## Directly inspectable test source

The uploaded `sign_in_test.dart` contains four checks:

| Test | Expected behavior | Result recorded here |
|---|---|---|
| Android Firebase options target configured Firebase project | Android options use project `project2-d5b5f` and the specified app ID | Team reports pass; runner output not included |
| Firebase failures log operation, code, message, and stack | Error output includes operation, Firebase code/plugin/message, and stack | Team reports pass; runner output not included |
| Invalid credentials stay on form before backend call | Invalid input shows validation and remains on the sign-in screen | Team reports pass; runner output not included |
| Reset mode only asks for email | Reset mode has one text field and a Request reset action | Team reports pass; runner output not included |

Reproduction command for the supplied test file:

```powershell
flutter test test/sign_in_test.dart
```

## Team-reported test coverage

| Area | Team-reported result | Supporting material supplied | What to retain in the repo |
|---|---|---|---|
| Flutter/Dart tests | Pass | `sign_in_test.dart`; screenshots of app states | Full `flutter test` output and test filenames |
| Cloud Functions tests | Pass | User report only; Functions test files/output not supplied | Functions test command, output, and source paths |
| Integration/manual flow | Pass | App screenshots from sign-in through delivered order | Repeatable script, two-account/race proof, and recording timestamp |
| Invalid/boundary inputs | Pass | `sign_in_test.dart` includes invalid sign-in/reset UI cases; other cases reported by team | Named test outputs for invalid quantity, unavailable item, illegal transition, review limits |
| Offline/network failure | Pass | Screenshot shows location unavailable while order updates continue | Test output for offline behavior and reconnection/recovery |
| Failures/skips | None reported | Team’s statement | Full runner summary to substantiate counts |

## Screenshot-backed app behavior

The supplied Android screenshots show the customer browse screen, kitchen queue, order stage controls, driver job offer, and an order timeline progressing through delivery. The location screenshot shows “Location unavailable. Order updates continue.” These support a demonstrable app journey. Screenshots do not establish exact automated test counts or a concurrent two-driver race outcome.

## Verification commands

Run from a clean checkout after restoring dependencies:

```powershell
flutter pub get
flutter test
```

The Functions test command depends on the `functions/package.json` scripts in the full project archive, which was not supplied with this documentation set. Use the command defined there and capture the complete terminal summary. The source upload does not include the full Functions directory.

## Test evidence naming convention

When adding test output to the repository, use `docs/evidence/test-runs/` with dated files such as `flutter-test-YYYY-MM-DD.txt`, `functions-test-YYYY-MM-DD.txt`, and `integration-order-flow-YYYY-MM-DD.txt`. Keep the original output, command, environment, and pass/fail summary together. Redact account emails, UIDs, tokens, and secrets.

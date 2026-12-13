# Verification record
- Flutter 3.38.5: dependency resolution succeeded. Static analysis returned no issues. Both sign-in widget tests passed. The release web build compiled successfully.
- Node: 18 assignment eligibility, ranking, validation and fallback tests passed. See domain-test.txt and assignment-evaluation.json.
- Firebase Auth + Firestore emulators: journey.js --handlers exercised the actual callable handlers with emulator-issued identities. Duplicate checkout returned the same ID, competing driver claims produced one winner, the assigned driver published a synthetic waypoint and completed delivery, the customer edited their review, and another customer was denied access.
- The full Functions emulator transport test did not complete in the build host because its worker socket was unavailable. Run node functions/journey.js with the local Windows emulators to verify that transport.
- Android project files are included. An APK build was attempted but did not produce a verified APK in the build environment. Install and exercise the app on the target device before submitting mobile evidence.
- Push delivery, cloud reporting and the external provider still require the team's registered Firebase Android app, cloud configuration and device verification. No live service performance or mobile installation result is claimed.

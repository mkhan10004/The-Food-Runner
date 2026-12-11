# Security and Privacy Notes

## Data and trust boundaries

The app uses Firebase Authentication for identity and Firestore for profiles, restaurant catalog data, orders, status events, driver presence, tracking, and reviews. The client runs on an untrusted device. Hiding a route or button by role helps the experience, but does not enforce authorization. Firestore Security Rules and trusted server logic must reject unauthorized reads and writes.

The supplied `main.dart` lets a new user choose `customer`, `restaurant`, or `driver` at sign-up and writes that role to `users/{uid}` from the client. It also performs order creation, stage changes, driver acceptance, and review writes through client Firestore APIs. The actual Firestore/Storage rules and Cloud Functions source were not supplied, so this package cannot verify that the deployed backend blocks role escalation, illegal state transitions, duplicate acceptance, or cross-user reads. Treat those controls as a release gate and verify them in the full repository before claiming least-privilege enforcement.

## Required rule behavior

The deployed rules should enforce these checks, with corresponding emulator/rules tests:

- Deny by default. Require an authenticated Firebase UID for user-scoped operations.
- A customer can read and edit only their own profile, cart-related data, order, and review. A customer cannot set their own trusted role or alter order status.
- Restaurant staff can read orders only for their assigned restaurant and can request only legal status changes for that restaurant’s orders.
- A driver can read only eligible open offers and their assigned delivery. Only an authorized transaction can assign a driver. The server must reject a second competing assignment and enforce online/capacity/eligibility constraints.
- Only the assigned driver can progress pickup and delivery state or publish tracking for that active order.
- Other customers and unassigned drivers cannot read driver coordinates or private order fields.
- Reviews require a delivered order and the owning customer UID. Validate rating 1–5 and comment length at most 500 characters. Enforce the edit window in trusted rules/backend if the course contract requires it.
- Storage permits only the authorized restaurant account to upload a PNG cover at the permitted path, with content type and 2 MiB size limits. Deny public writes.
- Client writes must not bypass server-side checks by directly changing role, assignment, status, or protected fields.

These bullets describe the controls the implementation needs. They are not a statement that the current deployed rules already enforce each one.

## Location and demo data

The supplied source defines a set of synthetic Atlanta-area waypoints and requests foreground location permission before sharing. The provided app screenshot shows “Location unavailable. Order updates continue.” Use only synthetic or consented demo data. Do not put real delivery addresses, phone numbers, customer notes, or precise location traces in screenshots or logs.

## Credentials and configuration

`firebase_options.dart` contains Android Firebase client configuration. Firebase client configuration is required for the app to connect and is not a server credential. Do not commit service-account JSON, private keys, OAuth client secrets, passwords, production tokens, or CI credentials. Store server-side secrets with Firebase Functions Secret Manager. Use separate local and deployed configurations and ensure an emulator build cannot be mistaken for a production-connected build.

## Screenshots and logs

Several supplied screenshots display account emails and Firebase UIDs. Redact those values before adding the screenshots to a public repository or presentation. The team identified one Analytics screenshot as fake; this documentation excludes it. Keep logs limited to synthetic IDs and redact tokens, emails, and coordinates.

## Verification record

The supplied code and console screenshots provide evidence of Firebase Auth and Firestore use. The complete `firestore.rules`, Storage rules, Functions source, and passing authorization matrix were not included in the supplied materials. Add the exact deployed rules, test command/output, and allowed/denied matrix to the repository before claiming full security verification.

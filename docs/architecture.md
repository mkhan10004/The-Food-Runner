# Architecture and Data Flow

## System overview

The mobile client uses Flutter/Dart, Riverpod for authentication/profile state, and GoRouter for role-aware navigation. Firebase provides identity and application data. The supplied `backend.dart` initializes Firebase, switches between local emulators and deployed services using `EMULATORS`, configures Remote Config, handles notification-open events, logs Analytics events, and records fatal Flutter/platform errors in Crashlytics.

```mermaid
flowchart LR
  Customer[Customer app] --> Flutter[Flutter client]
  Kitchen[Restaurant app view] --> Flutter
  Driver[Driver app view] --> Flutter
  Flutter --> Auth[Firebase Auth]
  Flutter --> Store[Cloud Firestore]
  Flutter --> Files[Cloud Storage]
  Flutter --> Config[Remote Config]
  Flutter --> Push[FCM]
  Flutter --> Monitor[Analytics and Crashlytics]
  Flutter -. callable helper .-> Functions[Cloud Functions]
```

The diagram shows the service integrations present in the supplied code or reported by the team. It does not by itself prove that each service is deployed and working. The `command()` callable helper exists in `backend.dart`; no call site for it appears in the supplied `main.dart` excerpt. Order creation, order stage changes, driver acceptance, and review writes visible in that file use Firestore client APIs.

## Client layers

| Layer | Supplied implementation |
|---|---|
| App shell | `Runner`, `Busy`, and `Problem` widgets in `main.dart` |
| Identity/profile | Firebase Auth state stream and `users/{uid}` profile provider |
| Navigation | GoRouter routes for browse, menu, cart, kitchen, jobs, order, history, and account |
| State | Riverpod for authentication/profile; widget state and Firestore streams for page state |
| Persistence | Firestore for catalog, orders, profile, events, driver availability, tracking, and reviews; SharedPreferences for cart and review drafts |
| Platform integration | Geolocator permission checks, image_picker, Firebase Storage, Firebase Messaging |

## Main flows

1. **Sign-in and role routing:** Firebase Auth emits the signed-in user. The client reads `users/{uid}`, resolves the role, and routes customers to Browse, restaurant staff to Kitchen, and drivers to Driver Jobs. Route redirects return mismatched roles to their role home. The UI guard is not a security boundary; Firestore rules and trusted backend checks must enforce access.
2. **Browse and order:** Catalog and restaurant pages subscribe to Firestore streams. The cart is stored in SharedPreferences. The visible code creates an order document and an initial `events` document with a Firestore batch, then opens the order screen.
3. **Kitchen processing:** Restaurant staff view orders and advance the order through permitted stages. The visible stage update uses a Firestore transaction and writes a timeline event.
4. **Driver assignment and delivery:** Drivers toggle availability, view ready offers, decline or accept, then update pickup/delivery status. The visible client code uses a Firestore transaction for acceptance. The supplied evidence shows a successful assignment; it does not include a simultaneous two-driver race trace.
5. **Tracking and reviews:** Driver location sharing uses permission-gated synthetic waypoints. The UI shows a location-unavailable state while order status continues. A customer can create or edit a review under the order’s `reviews` subcollection.

## Proposed Firestore model

The following paths are visible in the supplied source and screenshots. Confirm fields and deployed indexes against the complete repository before release.

| Path | Purpose and observed fields |
|---|---|
| `users/{uid}` | Email, role, optional restaurant `shop`, update/create time, optional FCM token |
| `restaurants/{shopId}` | Name, cuisine, open flag, tier; screenshot shows a `menu` subcollection |
| `restaurants/{shopId}/menu/{itemId}` | Menu data consumed by restaurant menu screens; exact field set was not included in supplied source |
| `orders/{orderId}` | Shop/restaurant, customer UID, item lines, total, note, stage, version, driver, created timestamp |
| `orders/{orderId}/events/{eventId}` | Stage, actor role, actor UID, version, timestamp |
| `orders/{orderId}/declines/{uid}` | A driver’s decline state and timestamp |
| `orders/{orderId}/tracking/current` | Active flag, synthetic point index, latitude/longitude, timestamp |
| `orders/{orderId}/reviews/{uid}` | Customer UID, rating, comment, update timestamp |
| `availableOrders/{orderId}` | Ready, unassigned offer summary for driver discovery |
| `drivers/{uid}` | UID, online state, update timestamp |

Cart and unsynced review drafts are stored locally with SharedPreferences keys scoped by user/order. The source uses snapshot listeners and local cache metadata to show cache/offline state. It disables order submission while the cart is pending and disables driver acceptance for cached offers.

## Firebase service status

Status values use the team’s requested labels: **Working**, **Partial**, or **Not implemented**. They reflect the provided code/screenshots and team statements; the excluded Analytics screenshot is not counted as evidence.

| Service | Source or evidence observed | Status for this submission |
|---|---|---|
| Firebase Auth | Sign-in screen, Auth SDK calls, deployed account list screenshot | Working for sign-in, team verified |
| Cloud Firestore | Client queries/writes, deployed collections and order-flow screenshots | Partial — user/profile and restaurant/order flows are shown; menu/live synchronization and rule coverage remain under verification |
| Cloud Storage | Cover upload/download logic in `main.dart`; team reported partial | Partial — implementation path exists; successful upload evidence not supplied |
| FCM | Permission/token flow and notification-open listeners in `backend.dart` / `main.dart` | Partial — tap listeners are wired; delivery/deep-link evidence not supplied |
| Cloud Functions | `command()` helper in `backend.dart`; team reports `functions/seed.js` and callable helper | Partial — callable result and full Functions source not supplied; helper has no visible call site in supplied `main.dart` |
| Remote Config | Defaults, fetch/activate timeout, stale/lost thresholds, feature flag | Partial — fetch path is wired; live parameter receipt not supplied |
| Analytics | `logAction()` calls Analytics when not local | Partial — code path reported; fake Analytics screenshot excluded and event receipt is not verified here |
| Crashlytics | Fatal Flutter/platform error handlers in non-web deployed mode | Partial — handlers reported; console evidence not supplied |

## Assignment logic

Acceptance thresholds, challenge decisions, the input/output contract, and the planned named evidence are consolidated in [`requirements-contracts.md`](requirements-contracts.md).


The proposal defines a bounded driver recommendation using distance, current load, and simulated ETA, with nearest-driver as the baseline and a deterministic fallback. The supplied Dart sources declare `EXTERNAL_SCORING` and a Remote Config feature flag, but do not include the scoring implementation or its evaluation results. The accompanying assignment report computes the two documented deterministic baselines from the proposal’s 12 fixed cases and keeps the model result explicitly unverified.

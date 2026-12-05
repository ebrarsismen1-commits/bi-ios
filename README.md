# bi’

A personal wellness app for iPhone. It learns how sleep, mood, energy, stress, movement, water and meals connect for each person, and shows what changed from one week to the next.

The app is written in SwiftUI. Its backend (Firestore security rules and Cloud Functions) lives in the same repository.

## Features

- **Today:** a daily check-in for sleep, mood, energy and stress, plus water and meal logging
- **Insights:** the last 7 days compared with the 7 before, and suggestions computed on the server
- **Ada:** a small island the person decorates with coins earned by logging
- **Account:** email sign-in with verification, explicit consent before any health data is processed, and full account deletion
- Turkish and English, light and dark mode

## Tech

| Part | Stack |
|---|---|
| App | Swift 6, SwiftUI, `@Observable`, iOS 26+, no third-party UI or state libraries |
| Backend | Firebase Auth, Firestore, Cloud Functions v2 (TypeScript, Node 22) |
| Tests | Swift Testing for the app; vitest for backend logic, security rules and end-to-end flows on the Firebase emulators |

## Design decisions

- **Views never talk to Firebase.** A view reads an `@Observable` model, and the model talks to a `Backend` protocol. Tests swap in a fake backend.
- **The client writes only what the person owns:** profile, consent and daily entries. Meals, coins, purchases and suggestions are written by Cloud Functions, and the security rules refuse them from a client.
- **Backend rules are plain functions.** Input checks, coin payouts and suggestions live in `logic.ts` and are unit tested without an emulator.
- **Debug builds cannot reach production.** They always use the local emulators. Release builds read a `GoogleService-Info.plist` that is not in the repository.
- **One theme file.** Every color and size comes from `Theme.swift`.

## Layout

```
bi/App/       app entry, auth switch, tab bar
bi/Auth/      session model, sign in, create account, reset password, verify email
bi/Data/      models and the Backend protocol with its Firebase implementation
bi/Today/     daily screen, check-in, water, meals
bi/Insights/  weekly comparison and suggestions
bi/Ada/       island, coins, shop
bi/Profile/   onboarding, settings, consent, delete account
biTests/      app tests

backend/firestore.rules     who may read and write what
backend/functions/src/      Cloud Functions
backend/functions/test/     logic, rules and end-to-end tests
```

## Run it

The app needs Xcode with the iOS 26 SDK. Debug builds expect the Firebase emulators on `localhost`.

Start the backend, from `backend/functions` (Node 22 and Java 21):

```bash
npm install
npm run build && firebase emulators:start --config ../firebase.json --project demo-bi
npm run seed:emulator   # in a second terminal: fills the Ada shop
```

Then open `bi.xcodeproj` and run the `bi` scheme.

## Tests

```bash
xcodebuild -project bi.xcodeproj -scheme bi -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

In `backend/functions`:

```bash
npm test             # logic
npm run test:rules   # security rules
npm run test:e2e     # whole backend on the emulators
```

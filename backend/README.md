# bi' backend

Firestore rules and Cloud Functions for the Takımada (shared islands) feature.
Project: `bi--wellness` (see `.firebaserc`). Functions run in `europe-west1`.

## Functions

- `createCircle`, `joinCircle`, `leaveCircle`: membership is written only by the server.
- `interact`: a nudge, drop or applause, once a day per neighbor. A drop adds one to the
  neighbor's count on the circle.
- `cleanUpDeletedUser`: takes a deleted account out of its circle and removes its profile.

Neighbors see only a profile card: nickname, level, streak, drops, and how many habits were
done today out of how many. Nothing else from the app leaves the device for them.

## Local work

Java 21 must be on PATH:

```bash
export PATH="/opt/homebrew/opt/openjdk@21/bin:$PATH"
cd backend/functions && npm install && npm run build
cd .. && firebase emulators:start --only auth,firestore,functions --project demo-bi
```

Then run the app in a Debug build with the launch argument `-firebaseEmulators`.
Without that argument and without `GoogleService-Info.plist`, the app works on its local
copy alone and the Takımada tab says sharing is unavailable.

Tests:

```bash
cd backend/functions
npm test                # logic
npm run test:emulator   # the whole flow against fresh emulators
```

## Deploying

Cloud Functions need the Blaze plan on the project.

```bash
cd backend
firebase deploy --only firestore:rules,functions --project bi--wellness
```

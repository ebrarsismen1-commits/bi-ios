# bi' backend

Firestore rules and Cloud Functions for the Takımada (shared islands) feature.
Project: `bi--wellness` (see `.firebaserc`). Functions run in `europe-west1`.

## Functions

- `createCircle`, `joinCircle`, `leaveCircle`: membership is written only by the server.
- `interact`: a nudge, drop or applause, once a day per neighbor. A drop adds one to the
  neighbor's count on the circle.
- `analyzeMeal`: a meal photo (JPEG, base64) and/or up to 300 characters about it, back as
  foods with portions and approximate calories. Gemini answers; nothing is stored.
- `chat`: the next answer in a conversation the app keeps in memory (the last 20 turns are sent).
- Both count calls per person per Istanbul day in `usage/{uid}` (meal 20, chat 60), which no
  client can read or write. A call Gemini could not answer is not counted.
- `cleanUpDeletedUser`: takes a deleted account out of its circle and removes its profile and
  its usage counts.

### Gemini key

The key lives in Secret Manager, never in the app or the repo. Use a key from a Google Cloud
project with billing on: on the paid tier Google does not use prompts or photos to train its
models, which the consent screen and privacy policy rely on.

```bash
firebase functions:secrets:set GEMINI_API_KEY --project bi--wellness
```

For the emulators, put `GEMINI_API_KEY=...` in `functions/.secret.local` (git-ignored); without it
the two functions answer with an error and the app shows "Bağlanamadım".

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

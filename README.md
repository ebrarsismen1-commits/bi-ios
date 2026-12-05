# bi’

A wellness app for iPhone. A person does a few small habits a day ("bi' şey"); with a bi'+ membership each one grows a wellness island.

This branch is a rebuild from the new design. It replaces the earlier app and backend.

## What works

- Onboarding in six steps: goals, areas, first habits, pace, nickname, summary
- Adam: today's habits, streak, and the island (locked without bi'+)
- Bugün: mood and a journal line
- Ben: the last seven days, settings, deleting all data
- State is kept on the device and, when Firebase is configured, in Firestore under an anonymous account

## Not built yet

- Real purchases: the bi'+ button only opens the island on the device (`AppModel.setPremium`)
- Nutrition, fitness, guided sessions, the shared archipelago and visiting islands
- Reminders, cycle tracking, Turkish/English localization, island artwork and the display font

## Run it

Open `bi.xcodeproj` in Xcode with the iOS 26 SDK and run the `bi` scheme.

Without a `GoogleService-Info.plist` in `bi/` the app runs on local storage alone. To use Firebase, add the plist for the `app.bi.wellness` bundle, enable Anonymous sign-in in Firebase Authentication, and deploy the rules:

```bash
cd backend && firebase deploy --only firestore:rules
```

## Layout

```
bi/App/         entry point and tabs
bi/Data/        models, the store protocol, local and Firebase stores, the app model
bi/Onboarding/  welcome and the six steps
bi/Ada/         home tab and the island
bi/Today/       mood and journal
bi/Profile/     week summary and settings
bi/Paywall/     the bi'+ offer
bi/Shared/      theme and shared controls
biTests/        tests for streaks, day keys and encoding
backend/        Firestore security rules
```

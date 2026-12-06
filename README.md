# bi’

A wellness app for iPhone. A person does a few small habits a day ("bi' şey"); with a bi'+ membership each one grows a wellness island.

This branch is a rebuild from the new design. It replaces the earlier app and backend.

## What works

- Onboarding in six steps, then the bi'+ offer
- Adam: today's habits, streak, and the island (locked without bi'+)
- Bugün: mood, journal, a cycle day counter, guided breathing and stretching sessions
- Beslenme: meals, water, optional calories with a self-set goal (1200 kcal or more)
- Onboarding can estimate that goal from age, height, weight, activity and aim; the three numbers are not stored
- Hareket: workouts with a rough calorie estimate and the last seven days
- Takımada: the shared island and visiting neighbors, on sample data
- Ben: the last seven days, sharing, settings, renaming, deleting all data
- State is kept on the device and, when Firebase is configured, in Firestore under an anonymous account

## Screens that are UI only for now

- bi'+ purchase: the button opens the island on the device (`AppModel.setPremium`); StoreKit is not wired
- Takımada: neighbors come from `SampleCircle`; invites, nudges, drops and applause change nothing on a server
- Reminders: the hour is saved, no notification is scheduled
- Steps: shown as "–" until HealthKit is connected
- Not started: Turkish/English localization, island artwork, the display font

Nothing on this branch has been compiled yet. The first job is to build it in Xcode and fix what the compiler reports.

Design canvas: https://claude.ai/artifact/54mkdviwp4TfpC3UT94Y6g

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
bi/Today/       mood, journal, nutrition, fitness, guided sessions
bi/Circle/      the shared archipelago and visiting an island
bi/Profile/     week summary and settings
bi/Paywall/     the bi'+ offer
bi/Shared/      theme and shared controls
biTests/        tests for streaks, day keys and encoding
backend/        Firestore security rules
```

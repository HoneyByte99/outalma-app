# Local development against the Firebase emulators

The app can run entirely on the local Firebase emulators, with a large seeded
data set, so bugs can be reproduced without touching production.

Everything runs under the project id `demo-outalma`. A `demo-` id makes the
emulators refuse to reach any real Google service, and an emulator build of the
app moves its Firebase options onto that project, so even a real
`firebase_options.dart` cannot route it to prod.

## One-time setup

These files are gitignored; create them if they are missing.

- `lib/firebase_options.dart`: keep the real one. Emulator mode moves it onto
  `demo-outalma` by itself, so there is no need for a demo copy, and a normal
  build refuses to start on a `demo-` project (builds 37 and 39 shipped with
  one and showed no listings and no working sign-in). If it is lost, rebuild it
  from `firebase apps:sdkconfig` for the iOS app `com.honeybyte.outalmaApp`,
  the Android app `com.honeybyte.outalma_app` and the web app.
- `ios/Flutter/Secrets.xcconfig`: `MAPS_API_KEY = <key>`. A placeholder lets the
  app start, but maps stay blank without a real key.
- `functions/.secret.local`: dummy values for `OTP_HASH_KEY`,
  `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_VERIFY_SERVICE_SID`.
- `npm --prefix functions run build` after any change in `functions/src`.

firebase-tools needs Java 21 or later.

### iOS simulator and ML Kit

ML Kit ships its arm64 slice for devices only, so the Podfile excludes arm64
from simulator builds, and iOS 26 simulators run arm64 only. Before a
simulator build, after any `pod install`:

```bash
/bin/sh scripts/ios/mlkit_sim_arm64.py patch
```

It retags the ML Kit arm64 objects for the simulator and lifts the exclusion in
the generated Pods project, keeping the originals next to them. Before any
device or TestFlight build:

```bash
/bin/sh scripts/ios/mlkit_sim_arm64.py restore
```

A device build on patched Pods fails at link time; it cannot ship silently.

## Run

```bash
firebase emulators:start --project demo-outalma --config firebase.emulators.json
```

```bash
node scripts/emulators/seed.js
```

```bash
flutter run --dart-define=OUTALMA_EMULATORS=true
```

The seed wipes the emulators first and is deterministic: rerun it to get back
to a known state. The emulator UI is at http://localhost:4000.

For an Android emulator, add `--dart-define=OUTALMA_EMULATOR_HOST=10.0.2.2`.

To land signed in, and stay signed in across hot restarts, add
`--dart-define=OUTALMA_EMULATOR_SIGN_IN=prestataire@outalma.test` (any seeded
account below). It is ignored unless `OUTALMA_EMULATORS` is on.

## Accounts

All accounts sign in by email with the password `Outalma2026!`.

| Email | Who | What to test with it |
|---|---|---|
| client@outalma.test | Awa Diop, client, SN | a booking in every status, unread messages, a blocked provider, reviews given and received |
| prestataire@outalma.test | Moussa Ndiaye, provider, SN, verified | 6 services, requests to answer (one already past, one in two hours), in progress, done, reviews including a hidden one, blocked slots |
| client.fr@outalma.test | Camille Bernard, client, FR | the French catalogue and bookings |
| prestataire.fr@outalma.test | Julien Moreau, provider, FR, verification pending | a rejected service notification |
| nouveau@outalma.test | new account, no phone, no gender, no avatar, terms not accepted | first-run flows |
| suspendu@outalma.test | suspended provider | suspension handling, unpublished services |
| pause@outalma.test | provider who paused availability | hidden provider |
| sans.service@outalma.test | provider with no service | empty states |
| admin@outalma.test | admin custom claim | admin and moderation paths |

Forty generated accounts complete the set (`pro1@` to `pro18@`, `client19@` to
`client40@` on `outalma.test`). The data covers both countries, the four
price modes, extra tasks, services with one to three photos (one left bare:
the first of `pro5@`), services without description, unpublished, pending and rejected services, legacy bookings without
`scheduledAt`, addresses without coordinates, image, edited, deleted, replied
and reacted messages, and long names, titles and messages.

## Limits

- Phone codes are not sent: on the emulators every code is `123456` (sign-in, sign-up, phone change). Nothing is written to Twilio.
- Push notifications are not delivered; the in-app notification list is seeded.
- Scheduled functions (reminders, auto-close) do not run in the emulator.
- Derived documents (`public_profiles`, `provider_ratings`, `rating_events`,
  `provider_trust`) are written by the seed with the triggers paused; after
  the seed, the real triggers keep them up to date.

# Authentication — Production Flow

> Status: **production-ready** (mai 2026, après élimination du workaround email-derived et du password classique).

## Overview

Outalma supports two authentication paths:

| Path | Identifier | Backend |
|---|---|---|
| **Email + magic link** | Email | Firebase Auth `sendSignInLinkToEmail` + Universal/App Links |
| **Phone + OTP** | E.164 phone number | Twilio Verify (via 3 Cloud Functions) |

Both paths share the same Firestore `users/{uid}` document and the same `AuthState` machine. The active path is chosen by the user in the sign-in / sign-up tabs.

## Phone OTP — server-side contract

Three callable Cloud Functions form the canonical pipeline:

### `requestPhoneOtp({ phone, channel? })`
- Turns `phone` into its canonical E.164 string (`functions/src/phone_canonical.ts`): spaces and dashes dropped, the national trunk zero dropped for the dial codes that have one (Italy and Côte d'Ivoire keep theirs). Twilio, Firebase Auth, the `users` document and the quota only ever see that string, so Start and Check always match and one subscriber cannot hold two accounts. Refused with `invalid-argument` when it is not E.164.
- Calls Twilio Verify `Verifications` endpoint on the `sms` channel, forced server-side: any other `channel` is refused with `invalid-argument` (voice costs more per verification, and this endpoint is unauthenticated).
- Returns `{ sentAt, channel, retryAfterMs }`. Throws `invalid-argument` when Twilio refuses the number itself (60200 invalid parameter, 60205 landline), `unavailable` on any other Twilio failure.
- **No authentication required** — anyone with a phone number can trigger an OTP.
  Rate limiting is ours, server-side, and runs BEFORE Twilio is called (`functions/src/otp_rate_limit.ts`): dial codes limited to the selector's allowlist, a backoff of 60 / 120 / 300 s between sends, 6 sends per rolling hour and 15 per rolling 24 h per number, and a global alert at 300 then stop at 600 sends per day. The hourly and daily caps and the global alert and stop can be tuned live through `otp_config/thresholds`, each bounded by a constant in the code; the backoff and the allowlist cannot. A refusal throws `resource-exhausted` with a stable `code` (`otp/prefix-not-allowed`, `otp/backoff`, `otp/window-cap`, `otp/day-cap`, `otp/global-cap`) and `retryAfterMs` in its details.

### `verifyPhoneOtpAndSignIn({ phone, code })`
- Canonicalises `phone` as above; validates `code` (6 digits).
- Calls Twilio `VerificationCheck`. Throws `permission-denied` if the code is wrong or expired, with one message for both: a verification Twilio no longer knows (404 / 20404, or 60202 once the attempts are spent) reads exactly like a wrong code.
- Looks up the account in Firebase Auth by phone number (`getUserByPhoneNumber`): Auth enforces phone uniqueness, so it is the only trustworthy source. The `users` document is not read for this.
  - **No user found** → returns `{ newUser: true, phoneE164 }`. The client routes to sign-up.
  - **User found** → mints a **custom token**, returns `{ newUser: false, customToken, uid }`. The client signs in via `signInWithCustomToken`.

### `verifyPhoneOtpAndSignUp({ phone, code, displayName, country })`
- Canonicalises `phone` as above, so the account is created under the canonical number; validates `code`, `displayName`, `country` (`FR` or `SN`) and `gender`.
- Calls Twilio `VerificationCheck`. Throws `permission-denied` if the code is wrong or expired, with one message for both: a verification Twilio no longer knows (404 / 20404, or 60202 once the attempts are spent) reads exactly like a wrong code.
- Asserts the phone is **not already taken**. Throws `already-exists` otherwise.
- Creates the Firebase Auth user via `createUser({ phoneNumber, displayName })` — **no fake email, no password**.
- Creates the matching Firestore `users/{uid}` doc with:
  ```json
  {
    "displayName": "...",
    "email": "",
    "phoneE164": "+33...",
    "country": "FR" | "SN",
    "activeMode": "client",
    "createdAt": <Timestamp>
  }
  ```
- Mints a custom token; the client signs in via `signInWithCustomToken`.

All three functions use **`firebase-admin`** which bypasses Firestore rules — uniqueness checks and account creation are server-authoritative.

## Client-side flow

### Sign-up (phone)
1. Step 1 — user types name + phone, taps "Recevoir le code".
2. App calls `requestPhoneOtp(phone)`.
3. Step 2 — Twilio sends SMS. User enters the code.
4. App calls `verifyPhoneOtpAndSignUp({ phone, code, displayName, country })`.
5. On success: custom token → `signInWithCustomToken` → `authStateChanges` fires → router redirects to `/home`.

### Sign-in (phone)
1. Step 1 — user types phone, taps "Recevoir le code".
2. App calls `requestPhoneOtp(phone)`.
3. Step 2 — user enters the code.
4. App calls `verifyPhoneOtpAndSignIn({ phone, code })`.
5. If `newUser: false` → custom token → signed in.
6. If `newUser: true` → toast "Aucun compte trouvé" + redirect to sign-up.

### Country detection
Best-effort from the E.164 prefix:
- `+33...` → `FR`
- `+221...` → `SN`
- Anything else → `FR` (sensible default for the marketplace's main market). Country cannot be changed in the app yet.

## What is **not** allowed

- No phone change from the profile screen. Phone is set at signup and read-only afterwards. A dedicated OTP-verified phone change flow will be added later.
- No `isPhoneTaken` query from the client. Uniqueness is enforced exclusively by `verifyPhoneOtpAndSignUp` server-side.
- No fake-email derivation. Phone-based accounts have `email = ''` in Firestore and rely on `phoneNumber` as the canonical Firebase Auth identifier.

## Provider choice

Twilio Verify is the production OTP provider. Rationale:
- Works uniformly on iOS, Android, and Web — no APNs / no reCAPTCHA friction.
- Twilio can also verify by voice call, but `requestPhoneOtp` refuses it: reopening it means changing the callable and pricing it into the quota.
- Server-side integration is simple HTTP, well-documented.

The OTP Lab (`/otp-lab` in debug builds) keeps a Firebase Phone Auth path for benchmarking, but Firebase Phone Auth is **not** wired to the production sign-in / sign-up flow.

## Observability

- Cloud Functions log every Twilio failure as `{ status, twilioCode }` and nothing else: Twilio's reply echoes the phone number in its `message`, so it is never logged (budget line S12). A refusal caused by the user's input (bad number, dead code) is a `warn`, any other failure an `error`.
- Firebase Auth records account creation; Firestore records the user doc creation timestamp.
- Twilio console lists every verification attempt (sandbox / production).

## Rotating Twilio credentials

Stored as Firebase secrets — never in code or repo:
- `TWILIO_ACCOUNT_SID`
- `TWILIO_AUTH_TOKEN`
- `TWILIO_VERIFY_SERVICE_SID`

Rotation:
```bash
firebase functions:secrets:set TWILIO_AUTH_TOKEN
firebase deploy --only functions:requestPhoneOtp,functions:verifyPhoneOtpAndSignIn,functions:verifyPhoneOtpAndSignUp
```

## Adding or changing the phone number

From Profile (the phone row) or from a booking that asks for a number:

1. The app checks the sign-in is under 9 minutes old. Otherwise it proves the
   account first: the password for an email account, or a code sent to the
   current number for a phone account.
2. `requestPhoneOtp` sends a code to the new number.
3. `changeMyPhone({phone, code})` checks the session is under 10 minutes old,
   checks the code, refuses a number held by another account (Firebase Auth is
   the source of truth), then sets the number on the Auth user and on
   `users/{uid}`. Phone shares on bookings still under way move to the new
   number; the others are deleted. The account gets a notification.

An email account that adds a number can then also sign in by phone. No SMS is
sent to the old number: Twilio Verify only sends codes.

## Future work

- WhatsApp channel as a cheaper alternative to SMS in Senegal — to evaluate during Phase 3 deliverability tests.
- Phase 3 deliverability tests (FR + SN, real numbers) to confirm Twilio is the right provider or trigger a switch to Vonage.

---

# Email Magic Link — Production Flow

## Overview

The email path is **passwordless**: users receive a one-time sign-in link in their inbox. Clicking it opens the app (via Universal Links on iOS / App Links on Android) and signs them in automatically. No password ever stored.

## Required Firebase Console setup (one-time)

These must be configured by an admin in Firebase Console before the flow works end-to-end:

1. **Authentication → Sign-in method → Email/Password** : ensure provider is enabled. **Toggle "Email link (passwordless sign-in)" ON.**
2. **Authentication → Settings → Authorized domains** : ensure `outalmaservice-d1e59.firebaseapp.com` and `outalmaservice-d1e59.web.app` are listed (added by default).
3. **Authentication → Templates → Email address sign-in** : customise sender display name to `Outalma`, subject to e.g. `Connectez-vous à Outalma`. Body text can be lightly customised; the link itself is auto-generated.

## Native setup (already done in repo)

- **iOS** : `ios/Runner/Runner.entitlements` declares Associated Domains for `applinks:outalmaservice-d1e59.firebaseapp.com` and `applinks:outalmaservice-d1e59.web.app`. The Xcode project references the entitlements file via `CODE_SIGN_ENTITLEMENTS`. Firebase auto-hosts the `apple-app-site-association` file at those domains, so no extra hosting setup is needed.
- **Android** : intent filter in `AndroidManifest.xml` declares `autoVerify="true"` for the same two hosts. Firebase auto-hosts `assetlinks.json`.

## Client flow

### Sign-up (email)
1. Step 1 — user types name + email, taps "Recevoir le lien".
2. App calls `AuthNotifier.requestEmailMagicLink(email, displayName, country)`. The notifier:
   - calls Firebase `sendSignInLinkToEmail` with `ActionCodeSettings` pointing at `https://outalmaservice-d1e59.firebaseapp.com/__/auth/links` and `handleCodeInApp: true`,
   - stores `email`, `displayName`, `country` in SharedPreferences so the link-handling step can recover them.
3. Step 2 — UI shows "Lien envoyé à xyz@..., ouvrez votre boîte mail".
4. User taps the link inside the email. The OS routes it to the Outalma app via Universal/App Links.
5. App's `OutalmaServiceApp` listens for incoming `Uri` via the `app_links` package and calls `AuthNotifier.completeEmailMagicLink(uri)`.
6. The notifier validates the link, signs in via `signInWithEmailLink(email, link)`, and — for first-time sign-ins — creates the Firestore user doc using the stashed displayName/country.
7. `authStateChanges` fires → router redirects to `/home`.

### Sign-in (email)
Same as sign-up, except no name/country are stashed. The link signs the user into the existing account.

## Cross-device caveat

Magic links must be opened **on the device that requested them** because the email address is stashed locally in SharedPreferences (Firebase API requirement). If the user requests the link on their phone but clicks it on a desktop, the desktop browser cannot complete the flow — the user must reopen the email on the phone.

A future hardening step could store the pending email server-side (keyed by an unguessable token in the link) and let the app fetch it.

## Limitations of the Firebase-native template

The email body is Firebase's standard template — we can customise:
- Sender display name (set to "Outalma")
- Subject line
- The `from` address suffix
- The body text (limited rich-text editor in Firebase Console)

For a fully branded HTML email, we would need to send the email ourselves (e.g. via SendGrid) using `admin.auth().generateSignInWithEmailLink(...)`. Out of scope for the current MVP.

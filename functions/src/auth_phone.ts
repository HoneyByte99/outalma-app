// ---------------------------------------------------------------------------
// Phone authentication via OTP - production flow
// ---------------------------------------------------------------------------
//
// Three callable functions form the canonical phone-auth pipeline:
//
//   requestPhoneOtp({ phone })
//     → Sends an OTP via Twilio Verify. The channel is FORCED to SMS
//       server-side: any other value is refused with `invalid-argument`.
//       Rate-limited BEFORE Twilio is touched (budget line S8), so a refusal
//       costs nothing; it carries a stable `details.code` and, when the wait is
//       a wait, a `retryAfterMs`. A success carries `retryAfterMs` too: the
//       delay before a resend would be accepted.
//
//   verifyPhoneOtpAndSignIn({ phone, code })
//     → Confirms the code, returns a Firebase custom token for the existing
//       user. If no user exists for this phone, returns { newUser: true } with
//       a short-lived signUpTicket, so the sign-up screen finishes the account
//       without a second SMS (the Twilio code is one-shot).
//
//   verifyPhoneOtpAndSignUp({ phone, code | signUpTicket, displayName, country, gender })
//     → Confirms the code (or the ticket), creates the Firebase Auth user
//       (phoneNumber-native, no fake email) and the Firestore user doc, returns
//       a Firebase custom token. A number that already has an account is
//       signed in to that account instead: the code proved it.
//
// All three are server-authoritative: client cannot bypass uniqueness or
// claim a phone without a fresh code. All three first turn the number typed
// into its canonical E.164 string (phone_canonical.ts), the one string that
// Twilio, Firebase Auth and the quota ever see.

import { createHmac, timingSafeEqual } from 'crypto';
import * as admin from 'firebase-admin';
// The namespace forms are undefined in the Functions emulator runtime.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import * as logger from 'firebase-functions/logger';
import { GENDERS, Gender } from './public_profiles';
import { consumeOtpQuota } from './otp_rate_limit';
import { canonicalPhone } from './phone_canonical';
import { createNotification } from './notify';
import {
  checkFailure,
  INVALID_OR_EXPIRED_CODE,
  startFailure,
  twilioLogFields,
} from './twilio_errors';

const TWILIO_ACCOUNT_SID = defineSecret('TWILIO_ACCOUNT_SID');
const TWILIO_AUTH_TOKEN = defineSecret('TWILIO_AUTH_TOKEN');
const TWILIO_VERIFY_SERVICE_SID = defineSecret('TWILIO_VERIFY_SERVICE_SID');

/// Keys the HMAC that turns a phone number into a quota key. A bare digest
/// would be brute-forceable over the phone number space in seconds, so the
/// guard documents would be personal data barely disguised.
export const OTP_HASH_KEY = defineSecret('OTP_HASH_KEY');

const db = () => admin.firestore();

// ---------------------------------------------------------------------------
// Sign-up ticket: proof that a code for this number was checked moments ago
// ---------------------------------------------------------------------------

export const SIGN_UP_TICKET_TTL_MS = 15 * 60 * 1000;

function ticketMac(phone: string, expMs: number): string {
  const key = OTP_HASH_KEY.value();
  if (!key) throw new HttpsError('internal', 'Sign-up ticket key missing');
  return createHmac('sha256', key)
    .update(`sign-up|${phone}|${expMs}`)
    .digest('base64url');
}

export function issueSignUpTicket(phone: string, nowMs = Date.now()): string {
  const expMs = nowMs + SIGN_UP_TICKET_TTL_MS;
  return `${expMs}.${ticketMac(phone, expMs)}`;
}

/// Throws permission-denied unless [ticket] was issued for [phone] and is fresh.
export function assertSignUpTicket(
  phone: string,
  ticket: unknown,
  nowMs = Date.now()
): void {
  const parts = typeof ticket === 'string' ? ticket.split('.') : [];
  const expMs = Number(parts[0]);
  if (parts.length !== 2 || !Number.isSafeInteger(expMs) || expMs < nowMs) {
    throw new HttpsError('permission-denied', INVALID_OR_EXPIRED_CODE);
  }
  const given = Buffer.from(parts[1] ?? '');
  const expected = Buffer.from(ticketMac(phone, expMs));
  if (given.length !== expected.length || !timingSafeEqual(given, expected)) {
    throw new HttpsError('permission-denied', INVALID_OR_EXPIRED_CODE);
  }
}

// ---------------------------------------------------------------------------
// Validation helpers
// ---------------------------------------------------------------------------

function assertCode(value: unknown): string {
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', 'code must be a string');
  }
  const trimmed = value.trim();
  // Twilio Verify default code length is 6 digits. Tighten the regex to
  // exactly 6 to shrink the brute-force space (M4 from security review).
  if (!/^\d{6}$/.test(trimmed)) {
    throw new HttpsError('invalid-argument', 'code must be 6 digits');
  }
  return trimmed;
}

// Strip Unicode control + format characters (zero-width joiners, RTL overrides,
// etc.) that could bypass length checks or spoof other users' names.
const CONTROL_CHARS = /[\p{Cc}\p{Cf}]/gu;

function assertDisplayName(value: unknown, max = 80, min = 2): string {
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', 'displayName must be a string');
  }
  const cleaned = value.normalize('NFC').replace(CONTROL_CHARS, '').trim();
  if (cleaned.length < min) {
    throw new HttpsError('invalid-argument', `displayName must be at least ${min} chars`);
  }
  if (cleaned.length > max) {
    throw new HttpsError('invalid-argument', 'displayName too long');
  }
  if (/[\r\n]/.test(cleaned)) {
    throw new HttpsError('invalid-argument', 'displayName must be a single line');
  }
  return cleaned;
}

/// The declared gender, MANDATORY on this path exactly as it is on the email
/// one. Rejecting the call is the point: the phone sign-up writes its own
/// `users` document server-side, so a tolerated absence here would be the one
/// way to create an account without the field and quietly reopen the hole.
///
/// Vocabulary is the client enum's, `male`/`female`, and nothing else is
/// accepted: this value ends up in a world-readable projection and is drawn as
/// a pictogram beside a person's name.
function assertGender(value: unknown): Gender {
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', 'gender must be a string');
  }
  if (!GENDERS.includes(value as Gender)) {
    throw new HttpsError('invalid-argument', 'gender must be male or female');
  }
  return value as Gender;
}

function assertCountry(value: unknown): string {
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', 'country must be a string');
  }
  const v = value.trim().toUpperCase();
  // For now restrict to FR / SN. Extend as the marketplace grows.
  if (v !== 'FR' && v !== 'SN') {
    throw new HttpsError('invalid-argument', 'country must be FR or SN');
  }
  return v;
}

// ---------------------------------------------------------------------------
// Twilio Verify HTTP helpers
// ---------------------------------------------------------------------------

function basicAuthHeader(sid: string, token: string): string {
  return `Basic ${Buffer.from(`${sid}:${token}`).toString('base64')}`;
}

async function postForm(
  url: string,
  auth: string,
  body: Record<string, string>
): Promise<{ status: number; json: unknown }> {
  const res = await fetch(url, {
    method: 'POST',
    headers: {
      'Authorization': auth,
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: new URLSearchParams(body).toString(),
  });
  let json: unknown = null;
  try {
    json = await res.json();
  } catch {
    /* not JSON */
  }
  return { status: res.status, json };
}

/// The HTTP call to Twilio, behind a swappable function.
///
/// `setTwilioClient` below replaces the WHOLE client, so a test that uses it
/// never runs the code that reads Twilio's answer: the error mapping and the
/// log line stay untested. This seam sits one level lower. The live client runs
/// unchanged and only the network call is faked, so a test can hand it the
/// exact reply Twilio sends in production.
export type TwilioTransport = (
  url: string,
  auth: string,
  body: Record<string, string>
) => Promise<{ status: number; json: unknown }>;

let activeTransport: TwilioTransport = postForm;

export function setTwilioTransport(transport: TwilioTransport): void {
  activeTransport = transport;
}

export function resetTwilioTransport(): void {
  activeTransport = postForm;
}

/// One line per failed Twilio call, with numbers only (see twilioLogFields).
/// A refusal the user's own input caused (bad number, dead code) is a warning;
/// anything still read as an outage is an error. Limit accepted: a Check that
/// fails on a broken Service SID would only warn, but the Start call of the
/// same flow fails first, as an error.
function logTwilioFailure(
  label: string,
  failure: HttpsError,
  status: number,
  json: unknown
): void {
  const fields = twilioLogFields(status, json);
  if (failure.code === 'unavailable') {
    logger.error(label, fields);
  } else {
    logger.warn(label, fields);
  }
}

async function twilioStartVerification(
  phone: string,
  channel: 'sms' | 'call'
): Promise<void> {
  const url = `https://verify.twilio.com/v2/Services/${TWILIO_VERIFY_SERVICE_SID.value()}/Verifications`;
  const auth = basicAuthHeader(
    TWILIO_ACCOUNT_SID.value(),
    TWILIO_AUTH_TOKEN.value()
  );
  const { status, json } = await activeTransport(url, auth, {
    To: phone,
    Channel: channel,
  });
  if (status >= 400) {
    const failure = startFailure(status, json);
    logTwilioFailure('Twilio Verifications failed', failure, status, json);
    throw failure;
  }
}

async function twilioCheckVerification(
  phone: string,
  code: string
): Promise<void> {
  const url = `https://verify.twilio.com/v2/Services/${TWILIO_VERIFY_SERVICE_SID.value()}/VerificationCheck`;
  const auth = basicAuthHeader(
    TWILIO_ACCOUNT_SID.value(),
    TWILIO_AUTH_TOKEN.value()
  );
  const { status, json } = await activeTransport(url, auth, {
    To: phone,
    Code: code,
  });
  if (status >= 400) {
    const failure = checkFailure(status, json);
    logTwilioFailure('Twilio VerificationCheck failed', failure, status, json);
    throw failure;
  }
  const j = json as { status?: string; valid?: boolean };
  if (j.status !== 'approved' || j.valid !== true) {
    throw new HttpsError('permission-denied', INVALID_OR_EXPIRED_CODE);
  }
}


// ---------------------------------------------------------------------------
// Twilio seam
// ---------------------------------------------------------------------------

/// The two Twilio calls, behind a swappable object.
///
/// `postForm` is private and not exported, so without this seam there is no way
/// to assert the claim that actually protects the money: "Twilio was NOT called
/// when the cap was reached". An unobservable claim is not a tested one. Same
/// reasoning, and same shape, as `setTextExtractor` in identity_verification.
export type TwilioClient = {
  startVerification(phone: string, channel: 'sms' | 'call'): Promise<void>;
  checkVerification(phone: string, code: string): Promise<void>;
};

const liveTwilioClient: TwilioClient = {
  startVerification: twilioStartVerification,
  checkVerification: twilioCheckVerification,
};

/// Local emulators only: no SMS, and the code is always 123456. Both checks
/// must hold, and neither can in production, where the project is never demo-.
export const EMULATOR_OTP_CODE = '123456';
const emulatorTwilioClient: TwilioClient = {
  async startVerification(phone) {
    logger.info('Emulator OTP, no SMS sent', { phone, code: EMULATOR_OTP_CODE });
  },
  async checkVerification(_phone, code) {
    if (code !== EMULATOR_OTP_CODE) {
      throw new HttpsError('permission-denied', INVALID_OR_EXPIRED_CODE);
    }
  },
};
const onLocalEmulator =
  process.env.FUNCTIONS_EMULATOR === 'true' &&
  (process.env.GCLOUD_PROJECT ?? '').startsWith('demo-');

let activeTwilioClient: TwilioClient = onLocalEmulator ? emulatorTwilioClient : liveTwilioClient;

export function setTwilioClient(client: TwilioClient): void {
  activeTwilioClient = client;
}

export function resetTwilioClient(): void {
  activeTwilioClient = onLocalEmulator ? emulatorTwilioClient : liveTwilioClient;
}

// ---------------------------------------------------------------------------
// User lookup helpers - Firebase Auth is the source of truth for phone↔uid
// mapping. We DELIBERATELY do not look up via Firestore mirror, because the
// users collection allows client-side updates and could be poisoned to redirect
// sign-ins to an attacker-owned uid (cf. security review C1 / C2).
// ---------------------------------------------------------------------------

interface AuthErrorLike {
  code?: string;
}

async function findUserUidByPhone(phone: string): Promise<string | null> {
  try {
    const user = await admin.auth().getUserByPhoneNumber(phone);
    return user.uid;
  } catch (e) {
    const err = e as AuthErrorLike;
    if (err.code === 'auth/user-not-found') return null;
    throw e;
  }
}

// ---------------------------------------------------------------------------
// requestPhoneOtp
// ---------------------------------------------------------------------------

export const requestPhoneOtp = onCall(
  {
    secrets: [
      TWILIO_ACCOUNT_SID,
      TWILIO_AUTH_TOKEN,
      TWILIO_VERIFY_SERVICE_SID,
      OTP_HASH_KEY,
    ],
    region: 'us-central1',
  },
  async (request) => {
    const phone = canonicalPhone(request.data?.phone);

    // The channel is FORCED server-side. No surface of this product asks for
    // the voice channel (the app and the web both send 'sms'), and voice costs
    // more per verification: leaving it caller-controlled handed an attacker a
    // pricier channel at the same quota price. This endpoint is unauthenticated
    // and therefore called from outside our own interfaces by definition, so
    // "no caller asks for it" is not a reason to accept it.
    const channelRaw = request.data?.channel;
    if (channelRaw !== undefined && channelRaw !== 'sms') {
      throw new HttpsError(
        'invalid-argument',
        'channel must be sms'
      );
    }
    const channel = 'sms' as const;

    // Reserve the credit and COMMIT before touching Twilio. A Firestore
    // transaction is replayed on contention, so a network call inside it would
    // bill one SMS per replay.
    const outcome = await db().runTransaction((tx) =>
      consumeOtpQuota(db(), tx, phone, OTP_HASH_KEY.value(), Date.now())
    );

    if (!outcome.allowed) {
      // A stable machine code plus structured data, never a display string:
      // the app is bilingual and composes the message from its own catalogue.
      throw new HttpsError(
        'resource-exhausted',
        'OTP request refused by rate limit',
        { code: outcome.code, retryAfterMs: outcome.retryAfterMs }
      );
    }

    // The CANONICAL string, which `verifyPhoneOtpAndSignIn` and
    // `verifyPhoneOtpAndSignUp` also derive through `canonicalPhone`: Start and
    // Check must receive exactly the same string, or the user gets a billed
    // SMS and a code that can never be validated.
    await activeTwilioClient.startVerification(phone, channel);
    // `retryAfterMs` on a SUCCESS: how long before a resend would be accepted.
    // The app runs its countdown on this value rather than on a copy of the
    // backoff table, so the brake follows `otp_config` without a client release.
    return {
      sentAt: new Date().toISOString(),
      channel,
      retryAfterMs: outcome.nextRetryAfterMs,
    };
  }
);

// ---------------------------------------------------------------------------
// verifyPhoneOtpAndSignIn
// ---------------------------------------------------------------------------

export const verifyPhoneOtpAndSignIn = onCall(
  {
    secrets: [
      TWILIO_ACCOUNT_SID,
      TWILIO_AUTH_TOKEN,
      TWILIO_VERIFY_SERVICE_SID,
      OTP_HASH_KEY,
    ],
    region: 'us-central1',
  },
  async (request) => {
    const phone = canonicalPhone(request.data?.phone);
    const code = assertCode(request.data?.code);

    await activeTwilioClient.checkVerification(phone, code);

    // Auth-side lookup: Firebase Auth enforces phoneNumber uniqueness, so this
    // is the only trustworthy identity resolution path.
    const uid = await findUserUidByPhone(phone);
    if (uid === null) {
      // Pad the latency a touch to make timing-based enumeration harder
      // (H2 from security review). The constant-time padding is best-effort.
      await new Promise((r) => setTimeout(r, 50));
      return {
        newUser: true,
        phoneE164: phone,
        signUpTicket: issueSignUpTicket(phone),
      };
    }

    const customToken = await admin.auth().createCustomToken(uid, {
      provider: 'phone-otp',
    });

    return { newUser: false, customToken, uid };
  }
);

// ---------------------------------------------------------------------------
// verifyPhoneOtpAndSignUp
// ---------------------------------------------------------------------------

export const verifyPhoneOtpAndSignUp = onCall(
  {
    secrets: [
      TWILIO_ACCOUNT_SID,
      TWILIO_AUTH_TOKEN,
      TWILIO_VERIFY_SERVICE_SID,
      OTP_HASH_KEY,
    ],
    region: 'us-central1',
  },
  async (request) => {
    const phone = canonicalPhone(request.data?.phone);
    const ticket = request.data?.signUpTicket;
    const code = (ticket ?? null) === null ? assertCode(request.data?.code) : null;
    const displayName = assertDisplayName(request.data?.displayName);
    const country = assertCountry(request.data?.country);
    // Validated BEFORE the Twilio check, with the other arguments: a malformed
    // call must not consume the user's one-shot verification code before being
    // rejected on a field the client could have checked itself.
    const gender = assertGender(request.data?.gender);

    if (code === null) {
      assertSignUpTicket(phone, ticket);
    } else {
      await activeTwilioClient.checkVerification(phone, code);
    }

    // The number is proven: an existing account is simply signed in, rather
    // than refused after the one-shot code has been spent.
    const existingUid = await findUserUidByPhone(phone);
    if (existingUid !== null) {
      const customToken = await admin.auth().createCustomToken(existingUid, {
        provider: 'phone-otp',
      });
      return { customToken, uid: existingUid, existing: true };
    }

    const auth = admin.auth();

    // Create Firebase Auth user with phoneNumber as the primary identifier.
    // No fake email, no deterministic password. Firebase Auth enforces phone
    // uniqueness natively - if a concurrent request beat us to it, createUser
    // throws `auth/phone-number-already-exists` which we rethrow as a clean
    // already-exists error (H3 from security review).
    let created;
    try {
      created = await auth.createUser({
        phoneNumber: phone,
        displayName,
        disabled: false,
      });
    } catch (e) {
      const err = e as AuthErrorLike;
      if (err.code === 'auth/phone-number-already-exists') {
        throw new HttpsError(
          'already-exists',
          'Phone number already registered'
        );
      }
      throw e;
    }

    const uid = created.uid;

    await db().collection('users').doc(uid).set({
      id: uid,
      displayName,
      email: '',
      phoneE164: phone,
      country,
      gender,
      activeMode: 'client',
      createdAt: Timestamp.now(),
      // Consent proof (RGPD) - the sign-up screen gates submission on acceptance.
      termsAcceptedAt: Timestamp.now(),
    });

    const customToken = await auth.createCustomToken(uid, {
      provider: 'phone-otp',
    });

    return { customToken, uid };
  }
);

// ---------------------------------------------------------------------------
// changeMyPhone: add or replace the phone number of the signed-in account
// ---------------------------------------------------------------------------

/// How recent the caller's sign-in must be. Past it, the app proves the
/// account again (password, or a code on the current number) and retries.
export const RECENT_LOGIN_SECONDS = 10 * 60;

const ACTIVE_SHARE_STATUSES = ['accepted', 'in_progress'];

/// Points the caller's phone shares at the new number: kept on bookings still
/// under way, removed elsewhere so a past contact no longer gets any number.
async function refreshPhoneShares(uid: string, phone: string): Promise<number> {
  const [asCustomer, asProvider] = await Promise.all([
    db().collection('bookings').where('customerId', '==', uid).get(),
    db().collection('bookings').where('providerId', '==', uid).get(),
  ]);
  let touched = 0;
  for (const booking of [...asCustomer.docs, ...asProvider.docs]) {
    const share = booking.ref.collection('phoneShares').doc(uid);
    if (!(await share.get()).exists) continue;
    if (ACTIVE_SHARE_STATUSES.includes(booking.get('status'))) {
      await share.update({ phone });
    } else {
      await share.delete();
    }
    touched++;
  }
  return touched;
}

export const changeMyPhone = onCall(
  {
    secrets: [TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_VERIFY_SERVICE_SID],
    region: 'us-central1',
  },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'Sign in first');
    const phone = canonicalPhone(request.data?.phone);
    const code = assertCode(request.data?.code);

    // Checked before the code is spent, so a stale session costs no SMS.
    const authTime = Number(request.auth?.token?.auth_time ?? 0);
    if (Date.now() / 1000 - authTime > RECENT_LOGIN_SECONDS) {
      throw new HttpsError('failed-precondition', 'Recent sign-in required', {
        code: 'requires-recent-login',
      });
    }

    const userRef = db().collection('users').doc(uid);
    const current = (await userRef.get()).get('phoneE164');
    if (current === phone) {
      throw new HttpsError('invalid-argument', 'This is already your number', {
        code: 'same-phone',
      });
    }

    await activeTwilioClient.checkVerification(phone, code);

    const owner = await findUserUidByPhone(phone);
    if (owner !== null && owner !== uid) {
      throw new HttpsError('already-exists', 'Phone number already registered', {
        code: 'phone-taken',
      });
    }
    try {
      await admin.auth().updateUser(uid, { phoneNumber: phone });
    } catch (e) {
      if ((e as AuthErrorLike).code === 'auth/phone-number-already-exists') {
        throw new HttpsError('already-exists', 'Phone number already registered', {
          code: 'phone-taken',
        });
      }
      throw e;
    }
    await userRef.update({
      phoneE164: phone,
      phoneChangedAt: FieldValue.serverTimestamp(),
    });

    const shares = await refreshPhoneShares(uid, phone);
    logger.info('Phone changed', { uid, added: !current, shares });

    // The account holder learns of the change even if someone else made it.
    const audience = (await userRef.get()).get('activeMode') === 'provider' ? 'provider' : 'client';
    await createNotification(uid, {
      type: 'phone_changed',
      title: current ? 'Numéro de téléphone modifié' : 'Numéro de téléphone ajouté',
      body: "Si vous n'êtes pas à l'origine de ce changement, contactez le support.",
      audience,
    });

    return { phoneE164: phone };
  }
);

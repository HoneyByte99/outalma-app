// `requestPhoneOtp` with the rate limit wired in. Admin SDK path, so the
// security rules are bypassed here by design; the rules themselves are covered
// by otp_rules.test.ts.
//
// The assertion that matters in this file is not the error code, it is
// `twilio.sent.length`: what protects the money is that Twilio is NOT called
// once the cap is reached.
//
// It also holds the canonical number: whatever the caller typed, Twilio sees
// ONE string at Start and at Check, and the account is found, or created,
// under that string. The live Twilio client (replies, logs) is covered by
// auth_phone_twilio.test.ts.
import functionsTest from 'firebase-functions-test';

const tf = functionsTest({
  projectId: 'demo-outalma',
  storageBucket: 'demo-outalma.appspot.com',
});

// Read by SecretParam.value() at call time.
process.env.OTP_HASH_KEY = 'test-hmac-key';

import * as fns from '../src/index';
import * as admin from 'firebase-admin';
import {
  setTwilioClient,
  resetTwilioClient,
  TwilioClient,
  issueSignUpTicket,
  SIGN_UP_TICKET_TTL_MS,
} from '../src/auth_phone';
import {
  DEFAULT_LIMITS,
  OTP_ERROR,
  OTP_COUNTERS,
  OTP_STATES,
  OTP_CONFIG,
  OTP_CONFIG_DOC,
  dayKey,
  phoneHash,
} from '../src/otp_rate_limit';
import { clearFirestore } from './helpers';

const db = () => admin.firestore();
const wrap = (fn: unknown) => tf.wrap(fn as never);

const SN = '+221771234567';
const FR_TRUNK = '+330612345678';
const FR_CLEAN = '+33612345678';

/** Records every call instead of reaching verify.twilio.com. */
function recordingTwilio() {
  const sent: Array<{ phone: string; channel: string }> = [];
  const checked: Array<{ phone: string; code: string }> = [];
  const client: TwilioClient = {
    async startVerification(phone, channel) {
      sent.push({ phone, channel });
    },
    async checkVerification(phone, code) {
      checked.push({ phone, code });
    },
  };
  return { sent, checked, client };
}

let twilio = recordingTwilio();

const request = (data: Record<string, unknown>) =>
  wrap(fns.requestPhoneOtp)({ data } as never);

const signInWith = (phone: string) =>
  wrap(fns.verifyPhoneOtpAndSignIn)({
    data: { phone, code: '123456' },
  } as never) as Promise<Record<string, unknown>>;

const signUpWith = (phone: string) =>
  wrap(fns.verifyPhoneOtpAndSignUp)({
    data: {
      phone,
      code: '123456',
      displayName: 'Test User',
      country: 'FR',
      gender: 'female',
    },
  } as never) as Promise<Record<string, unknown>>;

/// functions/test/helpers.ts clears Firestore only; the Auth emulator keeps
/// every account between tests unless it is emptied explicitly.
async function clearAuthEmulator(): Promise<void> {
  const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  if (!host) throw new Error('FIREBASE_AUTH_EMULATOR_HOST is not set');
  await fetch(`http://${host}/emulator/v1/projects/demo-outalma/accounts`, {
    method: 'DELETE',
  });
}

/** Rewrites the guard document's timestamps: the emulator has no clock to move. */
async function ageCredits(phone: string, byMs: number): Promise<void> {
  const ref = db().collection(OTP_STATES).doc(phoneHash(phone, 'test-hmac-key'));
  const snap = await ref.get();
  const ts = (snap.data()?.creditTimestampsMs ?? []) as number[];
  await ref.set({
    creditTimestampsMs: ts.map((t) => t - byMs),
    updatedAtMs: Date.now() - byMs,
  });
}

async function setGlobalCount(count: number, alerted = false): Promise<void> {
  await db()
    .collection(OTP_COUNTERS)
    .doc(dayKey(Date.now()))
    .set({ count, alerted, updatedAtMs: Date.now() });
}

beforeEach(async () => {
  await clearFirestore();
  twilio = recordingTwilio();
  setTwilioClient(twilio.client);
});

afterAll(() => {
  resetTwilioClient();
  tf.cleanup();
});

describe('requestPhoneOtp, happy path', () => {
  it('sends once on a fresh number', async () => {
    const res = await request({ phone: SN });
    expect(res).toMatchObject({ channel: 'sms' });
    expect(twilio.sent).toEqual([{ phone: SN, channel: 'sms' }]);
  });

  it('answers with the delay the resend countdown runs on', async () => {
    // The app must not carry its own copy of the backoff table: `otp_config`
    // can move these values without a client release.
    const res = await request({ phone: SN });
    expect(res).toMatchObject({ retryAfterMs: DEFAULT_LIMITS.backoffMs[0] });
  });

  it('sends the CANONICAL string to Twilio, not the one typed', async () => {
    // +330612345678 is refused by Twilio (60200): a French user who types the
    // national zero, as everyone does, used to get no SMS at all.
    await request({ phone: FR_TRUNK });
    expect(twilio.sent[0]?.phone).toBe(FR_CLEAN);
  });

  it('hands Twilio the SAME string at Start and at Check', async () => {
    // The invariant the canonical form rests on: if Start and Check ever saw
    // two strings, the user would get a billed SMS for a code that can never
    // be validated. Both calls go through the same canonicalPhone.
    await request({ phone: FR_TRUNK });
    await expect(signInWith(FR_TRUNK)).resolves.toBeDefined();

    expect(twilio.checked[0]?.phone).toBe(twilio.sent[0]?.phone);
    expect(twilio.checked[0]?.phone).toBe(FR_CLEAN);
  });

  it.each([
    ['asked under the trunk zero, checked under spaces', FR_TRUNK, '+3306 12 34 56 78'],
    ['asked clean, checked under the trunk zero', FR_CLEAN, FR_TRUNK],
    ['asked under spaces, checked clean', '+33 6 12 34 56 78', FR_CLEAN],
  ])('lands on one string when %s', async (_label, asked, checked) => {
    // An app already installed sends whatever the user typed: the server alone
    // has to make both ends meet.
    await request({ phone: asked });
    await expect(signInWith(checked)).resolves.toBeDefined();
    expect(twilio.sent.map((c) => c.phone)).toEqual([FR_CLEAN]);
    expect(twilio.checked.map((c) => c.phone)).toEqual([FR_CLEAN]);
  });

  it('stores no phone number, in the document id nor in its fields', async () => {
    await request({ phone: SN });
    const docs = await db().collection(OTP_STATES).get();
    expect(docs.size).toBe(1);
    const only = docs.docs[0]!;
    expect(only.id).not.toContain('771234567');
    expect(JSON.stringify(only.data())).not.toContain('771234567');
  });
});

describe('requestPhoneOtp refusals do NOT call Twilio', () => {
  it('refuses a second send inside the backoff', async () => {
    await request({ phone: SN });
    await expect(request({ phone: SN })).rejects.toMatchObject({
      code: 'resource-exhausted',
      details: { code: OTP_ERROR.backoff },
    });
    expect(twilio.sent).toHaveLength(1);
  });

  it('refuses a dial code outside the allowlist', async () => {
    await expect(request({ phone: '+79123456789' })).rejects.toMatchObject({
      code: 'resource-exhausted',
      details: { code: OTP_ERROR.prefixNotAllowed },
    });
    expect(twilio.sent).toHaveLength(0);
  });

  it('refuses the voice channel outright', async () => {
    await expect(request({ phone: SN, channel: 'call' })).rejects.toMatchObject({
      code: 'invalid-argument',
    });
    expect(twilio.sent).toHaveLength(0);
  });

  it('refuses once the global stop is reached', async () => {
    await setGlobalCount(DEFAULT_LIMITS.stopAt);
    await expect(request({ phone: SN })).rejects.toMatchObject({
      code: 'resource-exhausted',
      details: { code: OTP_ERROR.globalCap },
    });
    expect(twilio.sent).toHaveLength(0);
  });

  it('refuses the 7th send inside the hour', async () => {
    for (let i = 0; i < DEFAULT_LIMITS.maxPerWindow; i++) {
      await request({ phone: SN });
      await ageCredits(SN, 6 * 60 * 1000);
    }
    await expect(request({ phone: SN })).rejects.toMatchObject({
      details: { code: OTP_ERROR.windowCap },
    });
    expect(twilio.sent).toHaveLength(DEFAULT_LIMITS.maxPerWindow);
  });

  it('carries retryAfterMs so the client can show a countdown', async () => {
    await request({ phone: SN });
    await expect(request({ phone: SN })).rejects.toMatchObject({
      details: { retryAfterMs: expect.any(Number) },
    });
  });
});

describe('quota key', () => {
  it('gives the two spellings of one French number a SINGLE quota', async () => {
    await request({ phone: FR_TRUNK });
    // Different string, same subscriber: must hit the backoff, not a fresh slot.
    await expect(request({ phone: FR_CLEAN })).rejects.toMatchObject({
      details: { code: OTP_ERROR.backoff },
    });
    expect(twilio.sent).toHaveLength(1);
  });
});

describe('the account is found under the canonical form', () => {
  // Fictitious range (ARCEP 06 39 98).
  const CLEAN = '+33639981234';

  beforeEach(clearAuthEmulator);

  it('signs in the EXISTING account when the number is typed another way', async () => {
    const existing = await admin.auth().createUser({ phoneNumber: CLEAN });
    const res = await signInWith('+3306 39 98 12 34');
    expect(res).toMatchObject({ newUser: false, uid: existing.uid });
  });

  it('creates the account under the canonical number, in Auth and in users', async () => {
    const res = await signUpWith('+330639981234');
    const uid = res.uid as string;
    expect((await admin.auth().getUser(uid)).phoneNumber).toBe(CLEAN);
    expect((await db().collection('users').doc(uid).get()).data()?.phoneE164).toBe(CLEAN);
  });

  it('signs in the existing account instead of creating a second one', async () => {
    const first = await signUpWith('+330639981234');
    const again = await signUpWith(CLEAN);
    expect(again).toMatchObject({ uid: first.uid, existing: true });
    expect(typeof again.customToken).toBe('string');
    const users = await admin.auth().listUsers();
    expect(users.users.filter((u) => u.phoneNumber === CLEAN)).toHaveLength(1);
  });
});

describe('sign-up ticket from the sign-in screen', () => {
  const CLEAN = '+33639981235';
  const signUpWithTicket = (phone: string, signUpTicket: unknown) =>
    wrap(fns.verifyPhoneOtpAndSignUp)({
      data: {
        phone,
        signUpTicket,
        displayName: 'Test User',
        country: 'FR',
        gender: 'female',
      },
    } as never) as Promise<Record<string, unknown>>;

  beforeEach(clearAuthEmulator);

  it('an unknown number gets a ticket that finishes sign-up with no second code', async () => {
    const res = await signInWith(CLEAN);
    expect(res).toMatchObject({ newUser: true, phoneE164: CLEAN });
    const created = await signUpWithTicket(CLEAN, res.signUpTicket);
    expect((await admin.auth().getUser(created.uid as string)).phoneNumber).toBe(CLEAN);
    expect(twilio.checked).toHaveLength(1);
  });

  it('refuses a ticket issued for another number', async () => {
    await expect(
      signUpWithTicket(CLEAN, issueSignUpTicket('+33639981236'))
    ).rejects.toMatchObject({ code: 'permission-denied' });
  });

  it('refuses an expired ticket', async () => {
    const stale = issueSignUpTicket(CLEAN, Date.now() - SIGN_UP_TICKET_TTL_MS - 1);
    await expect(signUpWithTicket(CLEAN, stale)).rejects.toMatchObject({
      code: 'permission-denied',
    });
  });

  it('refuses a forged ticket', async () => {
    const [exp] = issueSignUpTicket(CLEAN).split('.');
    await expect(signUpWithTicket(CLEAN, `${exp}.forged`)).rejects.toMatchObject({
      code: 'permission-denied',
    });
  });
});

describe('concurrency', () => {
  it('lets exactly ONE of two simultaneous requests through', async () => {
    const results = await Promise.allSettled([
      request({ phone: SN }),
      request({ phone: SN }),
    ]);
    const ok = results.filter((r) => r.status === 'fulfilled');
    expect(ok).toHaveLength(1);
    expect(twilio.sent).toHaveLength(1);
  });
});

describe('global alert', () => {
  const alerts = () => db().collection('security_alerts').get();

  it('raises exactly one alert for the day, however many requests follow', async () => {
    await setGlobalCount(DEFAULT_LIMITS.alertAt - 1);
    await request({ phone: SN });
    expect((await alerts()).size).toBe(1);

    // A second crossing request must NOT write another alert, and must not
    // reopen the one an admin may have just resolved.
    const alertId = (await alerts()).docs[0]!.id;
    await db().collection('security_alerts').doc(alertId).update({ status: 'resolved' });
    await request({ phone: '+221770000001' });
    const after = await alerts();
    expect(after.size).toBe(1);
    expect(after.docs[0]!.data().status).toBe('resolved');
  });

  it('writes the same field set the admin dashboard already parses', async () => {
    await setGlobalCount(DEFAULT_LIMITS.alertAt - 1);
    await request({ phone: SN });
    const doc = (await alerts()).docs[0]!.data();
    expect(doc).toMatchObject({
      type: 'otp_global_cap',
      severity: 'high',
      status: 'open',
      resolvedAt: null,
      resolvedBy: null,
    });
    expect(doc.createdAt).toBeTruthy();
    expect(typeof doc.description).toBe('string');
  });

  it('stays silent below the alert threshold', async () => {
    await setGlobalCount(DEFAULT_LIMITS.alertAt - 5);
    await request({ phone: SN });
    expect((await alerts()).size).toBe(0);
  });
});

describe('live thresholds', () => {
  it('honours a sane override from otp_config', async () => {
    await db().collection(OTP_CONFIG).doc(OTP_CONFIG_DOC).set({ stopAt: 5, alertAt: 2 });
    await setGlobalCount(5);
    await expect(request({ phone: SN })).rejects.toMatchObject({
      details: { code: OTP_ERROR.globalCap },
    });
  });

  it('ignores an aberrant override rather than switching the guard off', async () => {
    await db().collection(OTP_CONFIG).doc(OTP_CONFIG_DOC).set({ stopAt: 1e9 });
    await setGlobalCount(DEFAULT_LIMITS.stopAt);
    await expect(request({ phone: SN })).rejects.toMatchObject({
      details: { code: OTP_ERROR.globalCap },
    });
    expect(twilio.sent).toHaveLength(0);
  });
});

describe('missing hash key', () => {
  it('refuses to serve rather than degrading to an unkeyed digest', async () => {
    const saved = process.env.OTP_HASH_KEY;
    process.env.OTP_HASH_KEY = '';
    try {
      await expect(request({ phone: SN })).rejects.toThrow();
      expect(twilio.sent).toHaveLength(0);
    } finally {
      process.env.OTP_HASH_KEY = saved;
    }
  });
});

import functionsTest from 'firebase-functions-test';

const tf = functionsTest({
  projectId: 'demo-outalma',
  storageBucket: 'demo-outalma.appspot.com',
});

process.env.OTP_HASH_KEY = 'test-hmac-key';

import * as fns from '../src/index';
import * as admin from 'firebase-admin';
import { setTwilioClient, resetTwilioClient, TwilioClient } from '../src/auth_phone';
import { clearFirestore } from './helpers';

const db = () => admin.firestore();
const wrap = (fn: unknown) => tf.wrap(fn as never);

const ME = 'cp-me';
const OTHER = 'cp-other';
const NEW_PHONE = '+221771112233';
const OLD_PHONE = '+221779998877';

let checked: Array<{ phone: string; code: string }> = [];
const twilio: TwilioClient = {
  async startVerification() {},
  async checkVerification(phone, code) {
    checked.push({ phone, code });
  },
};

const now = () => Math.floor(Date.now() / 1000);
const change = (data: Record<string, unknown>, authTime = now(), uid = ME) =>
  wrap(fns.changeMyPhone)({
    data,
    auth: { uid, token: { auth_time: authTime } },
  } as never);

async function resetAuth(uid: string, props: admin.auth.CreateRequest) {
  await admin.auth().deleteUser(uid).catch(() => undefined);
  await admin.auth().createUser({ uid, ...props });
}

async function codeOf(p: Promise<unknown>): Promise<string | undefined> {
  try {
    await p;
    return undefined;
  } catch (e) {
    return (e as { details?: { code?: string } }).details?.code ?? (e as { code?: string }).code;
  }
}

beforeEach(async () => {
  await clearFirestore();
  checked = [];
  setTwilioClient(twilio);
  await resetAuth(ME, { email: 'me@test.dev' });
  await db().doc(`users/${ME}`).set({ displayName: 'Me', email: 'me@test.dev', activeMode: 'client' });
});

afterAll(() => {
  resetTwilioClient();
  tf.cleanup();
});

describe('changeMyPhone', () => {
  it('refuses an anonymous caller', async () => {
    await expect(
      wrap(fns.changeMyPhone)({ data: { phone: NEW_PHONE, code: '123456' } } as never)
    ).rejects.toMatchObject({ code: 'unauthenticated' });
  });

  it('asks for a fresh sign-in before spending the code', async () => {
    const code = await codeOf(change({ phone: NEW_PHONE, code: '123456' }, now() - 3600));
    expect(code).toBe('requires-recent-login');
    expect(checked).toHaveLength(0);
  });

  it('adds a number to an email account and tells the owner', async () => {
    await expect(change({ phone: NEW_PHONE, code: '123456' })).resolves.toEqual({
      phoneE164: NEW_PHONE,
    });
    expect(checked).toEqual([{ phone: NEW_PHONE, code: '123456' }]);
    expect((await admin.auth().getUser(ME)).phoneNumber).toBe(NEW_PHONE);
    expect((await db().doc(`users/${ME}`).get()).get('phoneE164')).toBe(NEW_PHONE);
    const notifs = await db().collection(`notifications/${ME}/items`).get();
    expect(notifs.docs.map((d) => d.get('title'))).toEqual(['Numéro de téléphone ajouté']);
  });

  it('moves active shares to the new number and drops past ones', async () => {
    await resetAuth(ME, { email: 'me@test.dev', phoneNumber: OLD_PHONE });
    await db().doc(`users/${ME}`).update({ phoneE164: OLD_PHONE });
    for (const [id, status] of [['b-active', 'accepted'], ['b-done', 'done']]) {
      await db().doc(`bookings/${id}`).set({ customerId: ME, providerId: OTHER, status });
      await db().doc(`bookings/${id}/phoneShares/${ME}`).set({ phone: OLD_PHONE });
    }
    await db().doc(`bookings/b-other/phoneShares/${OTHER}`).set({ phone: '+221700000000' });

    await change({ phone: NEW_PHONE, code: '123456' });

    expect((await db().doc(`bookings/b-active/phoneShares/${ME}`).get()).get('phone')).toBe(NEW_PHONE);
    expect((await db().doc(`bookings/b-done/phoneShares/${ME}`).get()).exists).toBe(false);
    expect((await db().doc(`bookings/b-other/phoneShares/${OTHER}`).get()).exists).toBe(true);
    const notifs = await db().collection(`notifications/${ME}/items`).get();
    expect(notifs.docs[0]?.get('title')).toBe('Numéro de téléphone modifié');
  });

  it('refuses a number held by another account and changes nothing', async () => {
    await resetAuth(OTHER, { phoneNumber: NEW_PHONE });
    expect(await codeOf(change({ phone: NEW_PHONE, code: '123456' }))).toBe('phone-taken');
    expect((await admin.auth().getUser(ME)).phoneNumber).toBeUndefined();
    expect((await db().doc(`users/${ME}`).get()).get('phoneE164')).toBeUndefined();
  });

  it('refuses the number the account already has', async () => {
    await db().doc(`users/${ME}`).update({ phoneE164: NEW_PHONE });
    expect(await codeOf(change({ phone: NEW_PHONE, code: '123456' }))).toBe('same-phone');
    expect(checked).toHaveLength(0);
  });
});

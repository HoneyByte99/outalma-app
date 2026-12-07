// Firestore triggers with side-effects beyond notifications: onServiceCreated
// auto-provisions a providers/{id} doc so the public profile is never empty.
import functionsTest from 'firebase-functions-test';

const tf = functionsTest({ projectId: 'demo-outalma', storageBucket: 'demo-outalma.appspot.com' });

import * as fns from '../src/index';
import * as admin from 'firebase-admin';
import { clearFirestore, getProvider } from './helpers';

const db = () => admin.firestore();

beforeEach(async () => {
  await clearFirestore();
});
afterAll(async () => {
  tf.cleanup();
  await admin.firestore().terminate();
});

function serviceSnapshot(data: Record<string, unknown>, id = 'svc1') {
  return tf.firestore.makeDocumentSnapshot(data, `services/${id}`);
}

describe('onServiceCreated → provider auto-provision', () => {
  it('creates a providers/{id} doc when none exists', async () => {
    await tf.wrap(fns.onServiceCreated)({
      data: serviceSnapshot({ providerId: 'p1', published: true }),
      params: { serviceId: 'svc1' },
      id: 'evt-svc-1',
    } as never);

    const provider = await getProvider('p1');
    expect(provider).toBeDefined();
    expect(provider?.uid).toBe('p1');
    expect(provider?.active).toBe(true);
    expect(provider?.suspended).toBe(false);
  });

  it('does NOT overwrite an existing provider profile', async () => {
    await db()
      .collection('providers')
      .doc('p1')
      .set({ uid: 'p1', bio: 'Experienced plumber', suspended: true });

    await tf.wrap(fns.onServiceCreated)({
      data: serviceSnapshot({ providerId: 'p1' }),
      params: { serviceId: 'svc1' },
      id: 'evt-svc-2',
    } as never);

    const provider = await getProvider('p1');
    // Existing fields preserved — the trigger must not clobber onboarding data.
    expect(provider?.bio).toBe('Experienced plumber');
    expect(provider?.suspended).toBe(true);
  });
});

describe('onServiceDeleted → pending requests cancelled', () => {
  const book = (id: string, status: string, serviceId = 'svc1') =>
    db().collection('bookings').doc(id).set({ customerId: 'c1', providerId: 'p1', serviceId, status });

  it('cancels a waiting request on behalf of the system, leaves the rest', async () => {
    await book('req', 'requested');
    await book('acc', 'accepted');
    await book('other', 'requested', 'svc2');
    await tf.wrap(fns.onServiceDeleted)({
      data: serviceSnapshot({ providerId: 'p1' }),
      params: { serviceId: 'svc1' },
      id: 'evt-svc-del-1',
    } as never);

    const req = (await db().collection('bookings').doc('req').get()).data();
    expect(req?.status).toBe('cancelled');
    expect(req?.cancelledBy).toBe('system');
    expect(req?.cancelReason).toBe('service_removed');
    expect(req?.cancelledAt).toBeTruthy();
    expect((await db().collection('bookings').doc('acc').get()).get('status')).toBe('accepted');
    expect((await db().collection('bookings').doc('other').get()).get('status')).toBe('requested');
  });

  it('does nothing twice on a replay', async () => {
    await book('req', 'requested');
    expect(await fns.cancelRequestsOfRemovedService('svc1')).toBe(1);
    expect(await fns.cancelRequestsOfRemovedService('svc1')).toBe(0);
  });
});

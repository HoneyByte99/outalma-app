// Firestore security-rules tests, run the REAL production rules
// (firebase/firestore.rules) against the emulator via @firebase/rules-unit-testing.
// Locks the security fixes S2/S3/S4 and the core access invariants.
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
  RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  deleteField,
  setDoc,
  updateDoc,
  serverTimestamp,
  Timestamp,
  Firestore,
  collection,
  query,
  where,
  getDocs,
  deleteDoc,
} from 'firebase/firestore';
import { readFileSync } from 'fs';
import { resolve } from 'path';

let env: RulesTestEnvironment;

beforeAll(async () => {
  const hostPort = process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8085';
  const [host, port] = hostPort.split(':');
  // Same projectId as the emulator (single-project mode). The CF tests use the
  // Admin SDK which bypasses rules entirely, so loading the real (strict) rules
  // here never affects them; only these client-SDK tests are rule-checked.
  env = await initializeTestEnvironment({
    projectId: 'demo-outalma',
    firestore: {
      host,
      port: Number(port),
      rules: readFileSync(
        resolve(__dirname, '../../firebase/firestore.rules'),
        'utf8'
      ),
    },
  });
});

afterAll(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
});

// Seed data bypassing rules.
function seed(fn: (db: Firestore) => Promise<unknown>): Promise<void> {
  return env.withSecurityRulesDisabled(async (ctx) => {
    await fn(ctx.firestore() as unknown as Firestore);
  });
}

const asUser = (uid: string, claims?: Record<string, unknown>) =>
  env.authenticatedContext(uid, claims).firestore() as unknown as Firestore;
const asAdmin = () => asUser('boss', { admin: true });
const anon = () => env.unauthenticatedContext().firestore() as unknown as Firestore;

// The pricing grid, as it lives in config/pricing (archi section 3.1). Seeded
// (rules disabled) before any test that writes a service, since the price guard
// reads it on every service create/update.
const PRICING_GRID = {
  version: 1,
  currency: 'XOF',
  boundedCategories: ['menage', 'cuisine', 'gardeEnfants', 'repassage'],
  maxExtraTasks: 3,
  modes: {
    hourly: { min: 1000, max: 3500, extraBonusPercent: 25 },
    daily: { min: 2000, max: 10000, extraBonusPercent: 25 },
    monthly: { min: 50000, max: 150000, extraBonusPercent: 0, isRange: true },
  },
};
const seedPricing = () =>
  seed((db) => setDoc(doc(db, 'config/pricing'), PRICING_GRID));

// ---------------------------------------------------------------------------
// S2, providers: owner cannot self-clear moderation fields
// ---------------------------------------------------------------------------
describe('S2 providers moderation fields', () => {
  beforeEach(async () => {
    await seed((db) =>
      setDoc(doc(db, 'providers/p1'), { uid: 'p1', suspended: true, bio: 'x' })
    );
  });

  test('owner CANNOT set suspended:false on themselves', async () => {
    await assertFails(
      updateDoc(doc(asUser('p1'), 'providers/p1'), { suspended: false })
    );
  });

  test('owner CAN edit a non-moderation field (bio)', async () => {
    await assertSucceeds(
      updateDoc(doc(asUser('p1'), 'providers/p1'), { bio: 'updated' })
    );
  });

  test('owner CAN flip their own availability (active)', async () => {
    // `active` is the owner-controlled Disponible/En pause switch, not a
    // moderation field, so self-writes are allowed.
    await assertSucceeds(
      updateDoc(doc(asUser('p1'), 'providers/p1'), { active: false })
    );
  });

  test('admin CAN lift suspension', async () => {
    await assertSucceeds(
      updateDoc(doc(asAdmin(), 'providers/p1'), { suspended: false })
    );
  });
});

// ---------------------------------------------------------------------------
// S3, bookings are server-authoritative; no client update
// ---------------------------------------------------------------------------
describe('S3 bookings update is admin-only', () => {
  beforeEach(async () => {
    await seed((db) =>
      setDoc(doc(db, 'bookings/b1'), {
        customerId: 'alice',
        providerId: 'bob',
        serviceId: 's1',
        status: 'requested',
      })
    );
  });

  test('participant CANNOT update any booking field', async () => {
    await assertFails(
      updateDoc(doc(asUser('alice'), 'bookings/b1'), {
        scheduledAt: Timestamp.now(),
      })
    );
    await assertFails(
      updateDoc(doc(asUser('bob'), 'bookings/b1'), { chatId: 'forged' })
    );
  });

  test('participant CAN still read their booking', async () => {
    await assertSucceeds(getDoc(doc(asUser('alice'), 'bookings/b1')));
  });

  test('a non-participant cannot read the booking', async () => {
    await assertFails(getDoc(doc(asUser('stranger'), 'bookings/b1')));
  });

  test('admin can update the booking', async () => {
    await assertSucceeds(
      updateDoc(doc(asAdmin(), 'bookings/b1'), { status: 'accepted' })
    );
  });

  test('client cannot create a booking directly', async () => {
    await assertFails(
      setDoc(doc(asUser('alice'), 'bookings/b2'), {
        customerId: 'alice',
        providerId: 'bob',
        serviceId: 's1',
        status: 'requested',
      })
    );
  });
});

// ---------------------------------------------------------------------------
// S4, chat reactions own-key only; edit locked after booking done
// ---------------------------------------------------------------------------
describe('S4 chat message integrity', () => {
  async function seedChat(opts: { bookingId?: string; bookingStatus?: string }) {
    await seed(async (db) => {
      await setDoc(doc(db, 'chats/c1'), {
        participantIds: ['alice', 'bob'],
        bookingId: opts.bookingId ?? null,
      });
      await setDoc(doc(db, 'chats/c1/messages/m1'), {
        senderId: 'bob',
        text: 'hello',
        reactions: {},
        createdAt: Timestamp.now(),
      });
      if (opts.bookingId) {
        await setDoc(doc(db, `bookings/${opts.bookingId}`), {
          customerId: 'alice',
          providerId: 'bob',
          serviceId: 's1',
          status: opts.bookingStatus ?? 'accepted',
        });
      }
    });
  }

  test('participant CAN set their OWN reaction', async () => {
    await seedChat({});
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'chats/c1/messages/m1'), {
        'reactions.alice': '❤️',
      })
    );
  });

  test("participant CANNOT set the OTHER user's reaction", async () => {
    await seedChat({});
    await assertFails(
      updateDoc(doc(asUser('alice'), 'chats/c1/messages/m1'), {
        'reactions.bob': '😂',
      })
    );
  });

  test('sender CAN edit own message while booking active', async () => {
    await seedChat({ bookingId: 'b1', bookingStatus: 'accepted' });
    await assertSucceeds(
      updateDoc(doc(asUser('bob'), 'chats/c1/messages/m1'), {
        text: 'edited',
        edited: true,
      })
    );
  });

  test('sender CANNOT edit once the booking is done (read-only)', async () => {
    await seedChat({ bookingId: 'b1', bookingStatus: 'done' });
    await assertFails(
      updateDoc(doc(asUser('bob'), 'chats/c1/messages/m1'), {
        text: 'sneaky edit',
        edited: true,
      })
    );
  });

  test('a non-participant cannot read messages', async () => {
    await seedChat({});
    await assertFails(getDoc(doc(asUser('stranger'), 'chats/c1/messages/m1')));
  });
});

// ---------------------------------------------------------------------------
// Message create gating, blocked pair cannot message
// ---------------------------------------------------------------------------
describe('message create gating', () => {
  beforeEach(async () => {
    await seed((db) =>
      setDoc(doc(db, 'chats/c1'), {
        participantIds: ['alice', 'bob'],
        bookingId: null,
      })
    );
  });

  // The exact shape the app writes (FirestoreCollections.newMessageData).
  const appMessage = (extra: Record<string, unknown> = {}) => ({
    chatId: 'c1',
    senderId: 'alice',
    type: 'text',
    createdAt: serverTimestamp(),
    text: 'hi',
    mediaUrl: null,
    readBy: [],
    deleted: false,
    edited: false,
    ...extra,
  });

  function newMessage(db: Firestore, id: string, extra: Record<string, unknown> = {}) {
    return setDoc(doc(db, `chats/c1/messages/${id}`), appMessage(extra));
  }

  test('participant CAN send when not blocked', async () => {
    await assertSucceeds(newMessage(asUser('alice'), 'msg1'));
  });

  test('sender CANNOT spoof another senderId', async () => {
    await assertFails(
      setDoc(doc(asUser('alice'), 'chats/c1/messages/spoof'), appMessage({ senderId: 'bob' }))
    );
  });

  // Regression 2026-12-06 (audit E2-03): a modified client could forge an
  // official-looking system message, a read receipt or a date.
  test('a participant CANNOT write a system message', async () => {
    await assertFails(newMessage(asUser('alice'), 'sys', { type: 'system', text: 'Outalma : payez un acompte' }));
  });

  test('a participant CANNOT pick the message time', async () => {
    await assertFails(newMessage(asUser('alice'), 'past', { createdAt: Timestamp.fromDate(new Date('2020-01-01')) }));
    await assertFails(newMessage(asUser('alice'), 'future', { createdAt: Timestamp.fromDate(new Date('2099-01-01')) }));
  });

  test('a new message CANNOT arrive already read, edited or deleted', async () => {
    await assertFails(newMessage(asUser('alice'), 'read', { readBy: ['bob'] }));
    await assertFails(newMessage(asUser('alice'), 'edited', { edited: true }));
    await assertFails(newMessage(asUser('alice'), 'deleted', { deleted: true }));
  });

  test('a new message CANNOT carry fields outside the schema', async () => {
    await assertFails(newMessage(asUser('alice'), 'extra', { official: true }));
    await assertFails(newMessage(asUser('alice'), 'other-chat', { chatId: 'c2' }));
  });

  test('a reply keeps its quote fields', async () => {
    await assertSucceeds(
      newMessage(asUser('alice'), 'reply', { replyToId: 'm0', replyToText: 'ok', replyToSenderId: 'bob' })
    );
  });

  test('a cancelled booking keeps its chat readable but closed to new messages', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'bookings/b9'), { customerId: 'alice', providerId: 'bob', status: 'cancelled' });
      await setDoc(doc(db, 'chats/c1'), { participantIds: ['alice', 'bob'], bookingId: 'b9' });
      await setDoc(doc(db, 'chats/c1/messages/old'), { senderId: 'bob', text: 'avant', createdAt: Timestamp.now() });
    });
    await assertFails(newMessage(asUser('alice'), 'after-cancel'));
    await assertSucceeds(getDoc(doc(asUser('alice'), 'chats/c1/messages/old')));
  });

  test('a read receipt only adds the reader', async () => {
    await seed((db) =>
      setDoc(doc(db, 'chats/c1/messages/m5'), { senderId: 'bob', text: 'yo', readBy: [], createdAt: Timestamp.now() })
    );
    await assertFails(updateDoc(doc(asUser('bob'), 'chats/c1/messages/m5'), { readBy: ['alice'] }));
    await assertFails(updateDoc(doc(asUser('alice'), 'chats/c1/messages/m5'), { readBy: ['alice', 'bob'] }));
    await assertSucceeds(updateDoc(doc(asUser('alice'), 'chats/c1/messages/m5'), { readBy: ['alice'] }));
  });

  test('blocked pair CANNOT message', async () => {
    await seed((db) =>
      setDoc(doc(db, 'users/bob/blockedUsers/alice'), { at: Timestamp.now() })
    );
    await assertFails(newMessage(asUser('alice'), 'msg2'));
  });
});

// ---------------------------------------------------------------------------
// Reviews create gating, bilateral after done, but never between a blocked
// pair (coupure totale).
// ---------------------------------------------------------------------------
describe('reviews block gating', () => {
  beforeEach(async () => {
    await seed((db) =>
      setDoc(doc(db, 'bookings/b1'), {
        customerId: 'alice',
        providerId: 'bob',
        status: 'done',
      })
    );
  });

  function review(db: Firestore) {
    return setDoc(doc(db, 'reviews/b1_alice'), {
      bookingId: 'b1',
      reviewerId: 'alice',
      revieweeId: 'bob',
      reviewerRole: 'client',
      rating: 5,
      createdAt: serverTimestamp(),
    });
  }

  test('client CAN review provider after done when not blocked', async () => {
    await assertSucceeds(review(asUser('alice')));
  });

  test('CANNOT review when the reviewer blocked the reviewee', async () => {
    await seed((db) =>
      setDoc(doc(db, 'users/alice/blockedUsers/bob'), { at: Timestamp.now() })
    );
    await assertFails(review(asUser('alice')));
  });

  test('CANNOT review when the reviewee blocked the reviewer', async () => {
    await seed((db) =>
      setDoc(doc(db, 'users/bob/blockedUsers/alice'), { at: Timestamp.now() })
    );
    await assertFails(review(asUser('alice')));
  });
});

// ---------------------------------------------------------------------------
// Reviews create shape: app fields only, server time, a bounded comment, the
// author's real side of the booking, and a 14-day window after the end.
// ---------------------------------------------------------------------------
describe('reviews create shape', () => {
  const DAY = 24 * 3600 * 1000;
  async function seedBooking(doneAgoDays: number | null) {
    await seed((db) =>
      setDoc(doc(db, 'bookings/b2'), {
        customerId: 'alice',
        providerId: 'bob',
        status: 'done',
        ...(doneAgoDays === null
          ? {}
          : { doneAt: Timestamp.fromMillis(Date.now() - doneAgoDays * DAY) }),
      })
    );
  }

  const byClient = (extra: Record<string, unknown> = {}) =>
    setDoc(doc(asUser('alice'), 'reviews/b2_alice'), {
      bookingId: 'b2',
      reviewerId: 'alice',
      revieweeId: 'bob',
      reviewerRole: 'client',
      rating: 4,
      comment: 'Ponctuel et soigneux.',
      categoryId: 'menage',
      hidden: false,
      createdAt: serverTimestamp(),
      ...extra,
    });

  test('CAN create a well formed review within the window', async () => {
    await seedBooking(2);
    await assertSucceeds(byClient());
  });

  test('CAN create when the booking predates doneAt', async () => {
    await seedBooking(null);
    await assertSucceeds(byClient());
  });

  test('the provider CAN review the client with the provider role', async () => {
    await seedBooking(1);
    await assertSucceeds(
      setDoc(doc(asUser('bob'), 'reviews/b2_bob'), {
        bookingId: 'b2',
        reviewerId: 'bob',
        revieweeId: 'alice',
        reviewerRole: 'provider',
        rating: 5,
        createdAt: serverTimestamp(),
      })
    );
  });

  test('CANNOT backdate createdAt', async () => {
    await seedBooking(1);
    await assertFails(byClient({ createdAt: Timestamp.fromMillis(Date.now() - 30 * DAY) }));
  });

  test('CANNOT add a field the app does not write', async () => {
    await seedBooking(1);
    await assertFails(byClient({ verified: true }));
  });

  test('CANNOT write a comment over 1000 characters', async () => {
    await seedBooking(1);
    await assertFails(byClient({ comment: 'a'.repeat(1001) }));
    await assertSucceeds(byClient({ comment: 'a'.repeat(1000) }));
  });

  test('CANNOT claim the other side of the booking', async () => {
    await seedBooking(1);
    await assertFails(byClient({ reviewerRole: 'provider' }));
  });

  test('CANNOT review once the 14-day window has passed', async () => {
    await seedBooking(15);
    await assertFails(byClient());
  });
});

// ---------------------------------------------------------------------------
// Reviews are PUBLICLY readable, but a moderated review never is.
//
// A visitor must be able to read the reviews of a provider before creating an
// account. `reviews` used to be `allow read: if signedIn()`, so a visitor got
// PERMISSION_DENIED and any public surface showed an error block that could
// never succeed.
//
// The rule is `signedIn() || resource.data.hidden == false`, and the shape is
// load bearing. These tests pin down BOTH directions plus the two forms that
// look equivalent and are not, because each fails in a way no reading of the
// rule file would reveal.
// ---------------------------------------------------------------------------
// ---------------------------------------------------------------------------
// users.gender: written by its owner and nobody else, and only ever one of the
// two canonical values.
//
// The value check is the part worth pinning. This field is projected into the
// world-readable `public_profiles` and drawn as a pictogram beside a person's
// name, so a patched client writing an arbitrary string must be refused at the
// door rather than filtered downstream. Absence stays legal: every account
// created before the field existed must still be able to change its avatar.
// ---------------------------------------------------------------------------
describe('users declared gender', () => {
  const base = {
    displayName: 'Awa',
    email: 'awa@example.com',
    country: 'SN',
    activeMode: 'client',
  };

  beforeEach(async () => {
    await seed((db) => setDoc(doc(db, 'users/alice'), base));
  });

  test('the owner CAN declare male', async () => {
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), { gender: 'male' })
    );
  });

  test('the owner CAN declare female', async () => {
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), { gender: 'female' })
    );
  });

  test('the owner CANNOT write a value outside the two', async () => {
    for (const bad of ['Male', 'homme', 'other', '', 1, true]) {
      await assertFails(
        updateDoc(doc(asUser('alice'), 'users/alice'), { gender: bad })
      );
    }
  });

  test('a THIRD PARTY cannot write anyone else gender', async () => {
    await assertFails(
      updateDoc(doc(asUser('bob'), 'users/alice'), { gender: 'male' })
    );
  });

  test('an account with NO gender can still be updated', async () => {
    // The 50 accounts in production. A rule demanding the field would freeze
    // every one of them out of a mode switch or an avatar change.
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), { country: 'FR' })
    );
  });

  test('a create carrying a valid gender is accepted', async () => {
    await assertSucceeds(
      setDoc(doc(asUser('carol'), 'users/carol'), {
        displayName: 'Carol',
        email: 'carol@example.com',
        country: 'SN',
        activeMode: 'client',
        gender: 'female',
        createdAt: serverTimestamp(),
      })
    );
  });

  test('a create carrying a bogus gender is refused', async () => {
    await assertFails(
      setDoc(doc(asUser('dave'), 'users/dave'), {
        displayName: 'Dave',
        email: 'dave@example.com',
        country: 'SN',
        activeMode: 'client',
        gender: 'M',
        createdAt: serverTimestamp(),
      })
    );
  });
});

// ---------------------------------------------------------------------------
// public_profiles: the PII-free display projection a visitor reads instead of
// `users`. Opening it is only defensible while `users` stays shut AND while the
// document itself carries nothing sensitive, so both are asserted here.
// ---------------------------------------------------------------------------
describe('public_profiles guest read', () => {
  beforeEach(async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'public_profiles/bob'), {
        displayName: 'Bob Ndiaye',
        photoPath: 'https://storage.example/avatars/bob.png',
        country: 'SN',
        phoneVerified: true,
        // The two keys added after the original audit. Seeded so the assertion
        // below describes a production-shaped document: a fixture missing them
        // would leave the test VACANT for exactly the fields most likely to
        // start leaking something.
        gender: 'male',
        avatarId: 'human_afro1_t2',
      });
      // The source document, carrying the PII the projection exists to keep out.
      await setDoc(doc(db, 'users/bob'), {
        displayName: 'Bob Ndiaye',
        email: 'bob@example.com',
        phoneE164: '+221770000000',
        country: 'SN',
      });
    });
  });

  test('a VISITOR can read a public profile', async () => {
    // The reason the collection exists: without it a service card shown to
    // someone with no account has no provider name and no avatar.
    await assertSucceeds(getDoc(doc(anon(), 'public_profiles/bob')));
  });

  test('a VISITOR still CANNOT read the users doc behind it', async () => {
    // The other half of the same decision. Opening `public_profiles` is only
    // acceptable while `users` stays shut: that is where email and phone live.
    await assertFails(getDoc(doc(anon(), 'users/bob')));
  });

  test('what a VISITOR reads carries no email and no phone number', async () => {
    // Rules authorise a DOCUMENT, never a field, so the guarantee is only as
    // good as what the document contains. This asserts the content a visitor
    // actually receives, not the intent of the function that wrote it.
    const snap = await getDoc(doc(anon(), 'public_profiles/bob'));
    expect(Object.keys(snap.data() ?? {}).sort()).toEqual([
      'avatarId',
      'country',
      'displayName',
      'gender',
      'phoneVerified',
      'photoPath',
    ]);
  });

  test('a VISITOR cannot write a public profile', async () => {
    await assertFails(
      setDoc(doc(anon(), 'public_profiles/bob'), { displayName: 'Impostor' })
    );
  });

  test('the SUBJECT cannot write their own public profile', async () => {
    // A self-writable projection would hand the display name shown next to
    // every listing back to the client, which is what denormalising the name
    // onto `services` would have done and why it was not done.
    await assertFails(
      setDoc(doc(asUser('bob'), 'public_profiles/bob'), {
        displayName: 'Bob the Verified',
        phoneVerified: true,
      })
    );
  });

  test('even an ADMIN cannot write it from a client', async () => {
    // `write: if false` with no exemption, like provider_trust and
    // provider_ratings: derived from `users` by the Admin SDK, never typed.
    await assertFails(
      setDoc(doc(asAdmin(), 'public_profiles/bob'), { displayName: 'x' })
    );
  });
});

describe('reviews public read', () => {
  beforeEach(async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'reviews/visible'), {
        bookingId: 'b1',
        reviewerId: 'alice',
        revieweeId: 'bob',
        rating: 5,
        hidden: false,
      });
      await setDoc(doc(db, 'reviews/masked'), {
        bookingId: 'b2',
        reviewerId: 'carol',
        revieweeId: 'bob',
        rating: 1,
        hidden: true,
      });
      // The historical corpus: 85 documents with NO `hidden` field at all.
      await setDoc(doc(db, 'reviews/legacy'), {
        bookingId: 'b3',
        reviewerId: 'dave',
        revieweeId: 'bob',
        rating: 4,
      });
    });
  });

  const visibleQuery = (db: Firestore) =>
    query(
      collection(db, 'reviews'),
      where('revieweeId', '==', 'bob'),
      where('hidden', '==', false)
    );

  test('a VISITOR can read a visible review', async () => {
    await assertSucceeds(getDoc(doc(anon(), 'reviews/visible')));
  });

  test('a VISITOR CANNOT read a moderated review', async () => {
    // The whole point of moderation. If this passes, hiding a review became
    // cosmetic for exactly the audience that has no account.
    await assertFails(getDoc(doc(anon(), 'reviews/masked')));
  });

  test('a VISITOR can LIST visible reviews of a provider', async () => {
    const snap = await assertSucceeds(getDocs(visibleQuery(anon())));
    expect(snap.docs.map((d) => d.id)).toEqual(['visible']);
  });

  test('a VISITOR listing WITHOUT the hidden filter is DENIED', async () => {
    // Not a limitation, the mechanism. For a `list`, rules are evaluated
    // against the fields the QUERY constrains, so an unconstrained query cannot
    // satisfy `resource.data.hidden == false` and is refused outright. That
    // refusal is what makes it impossible to reach a masked review by simply
    // dropping the filter.
    await assertFails(
      getDocs(query(collection(anon(), 'reviews'), where('revieweeId', '==', 'bob')))
    );
  });

  test('the masked review is absent from a VISITOR list even by id order', async () => {
    // A second angle on the same guarantee: the filtered list is the only list
    // a visitor can run, and it cannot contain the masked document.
    const snap = await getDocs(visibleQuery(anon()));
    expect(snap.docs.map((d) => d.id)).not.toContain('masked');
  });

  test('a SIGNED-IN account keeps its unfiltered read', async () => {
    // The already shipped client lists reviews with no `hidden` filter and
    // filters in Dart. Breaking this would blank every profile in the app.
    const snap = await assertSucceeds(
      getDocs(query(collection(asUser('zoe'), 'reviews'), where('revieweeId', '==', 'bob')))
    );
    expect(snap.docs).toHaveLength(3);
  });

  test('a SIGNED-IN account can still read a masked review', async () => {
    // Unchanged on purpose: `watchForBooking` reads a booking's reviews
    // INCLUDING moderated ones, so the review form is not offered twice.
    await assertSucceeds(getDoc(doc(asUser('zoe'), 'reviews/masked')));
  });

  // ---- the field is a hard prerequisite, not a nicety ----

  test('a review with NO hidden field is UNREADABLE by a visitor', async () => {
    // This is why scripts/normalize-review-hidden.py has to run BEFORE this
    // rule is deployed. Absent is not false: the rule cannot evaluate, and the
    // read is refused.
    await assertFails(getDoc(doc(anon(), 'reviews/legacy')));
  });

  test('a review with NO hidden field is missed by the visitor QUERY', async () => {
    // The trap in its second form. A Firestore query on an absent field
    // matches nothing, so even the correct filtered query silently drops the
    // legacy corpus rather than failing loudly.
    const snap = await getDocs(visibleQuery(anon()));
    expect(snap.docs.map((d) => d.id)).not.toContain('legacy');
  });

  test('normalising the legacy document makes it publicly readable', async () => {
    // The other end of the same statement: the script's single-field write is
    // all that stands between the corpus and public visibility.
    await seed((db) => setDoc(doc(db, 'reviews/legacy'), { hidden: false }, { merge: true }));
    await assertSucceeds(getDoc(doc(anon(), 'reviews/legacy')));
    const snap = await getDocs(visibleQuery(anon()));
    expect(snap.docs.map((d) => d.id).sort()).toEqual(['legacy', 'visible']);
  });

  // ---- hidden stays a server-owned verdict ----

  describe('a client cannot own the hidden flag', () => {
    beforeEach(async () => {
      await seed((db) =>
        setDoc(doc(db, 'bookings/b9'), {
          customerId: 'alice',
          providerId: 'bob',
          status: 'done',
        })
      );
    });

    const write = (db: Firestore, extra: Record<string, unknown>) =>
      setDoc(doc(db, 'reviews/b9_alice'), {
        bookingId: 'b9',
        reviewerId: 'alice',
        revieweeId: 'bob',
        reviewerRole: 'client',
        rating: 5,
        createdAt: serverTimestamp(),
        ...extra,
      });

    test('CAN create with hidden false, which the client now always writes', async () => {
      await assertSucceeds(write(asUser('alice'), { hidden: false }));
    });

    test('CAN still create with hidden absent, for clients in the wild', async () => {
      await assertSucceeds(write(asUser('alice'), {}));
    });

    test('CANNOT create with hidden TRUE', async () => {
      // An allowlist of one value, not a denylist (S4). Without it, opening the
      // read would have handed the moderation flag to the author.
      await assertFails(write(asUser('alice'), { hidden: true }));
    });

    test('CANNOT unhide a moderated review', async () => {
      await assertFails(
        updateDoc(doc(asUser('carol'), 'reviews/masked'), { hidden: false })
      );
    });

    test('CANNOT delete a review', async () => {
      await assertFails(deleteDoc(doc(asUser('alice'), 'reviews/visible')));
    });

    test('an ADMIN can still moderate', async () => {
      await assertSucceeds(
        updateDoc(doc(asAdmin(), 'reviews/visible'), { hidden: true })
      );
    });
  });
});

// ---------------------------------------------------------------------------
// Services publish gate, a service goes live only with an active provider
// profile (E1). Drafts are always allowed.
// ---------------------------------------------------------------------------
describe('services publish gate', () => {
  // menage is a bounded category, so the price guard now applies: seed the grid
  // and give the service an in-range hourly price + empty extraTasks.
  beforeEach(seedPricing);

  function svc(db: Firestore, published: boolean) {
    return setDoc(doc(db, 'services/s1'), {
      providerId: 'alice',
      published,
      title: 'x',
      categoryId: 'menage',
      priceType: 'hourly',
      price: 2000,
      extraTasks: [],
    });
  }

  test('draft is allowed without any provider profile', async () => {
    await assertSucceeds(svc(asUser('alice'), false));
  });

  test('publish is allowed without a profile (active by default)', async () => {
    await assertSucceeds(svc(asUser('alice'), true));
  });

  test('publish is blocked when the provider profile is suspended', async () => {
    await seed((db) =>
      setDoc(doc(db, 'providers/alice'), { active: true, suspended: true })
    );
    await assertFails(svc(asUser('alice'), true));
  });

  test('publish is allowed with an active, non-suspended profile', async () => {
    await seed((db) =>
      setDoc(doc(db, 'providers/alice'), { active: true, suspended: false })
    );
    await assertSucceeds(svc(asUser('alice'), true));
  });

  test('rejects an off-catalogue categoryId', async () => {
    await assertFails(
      setDoc(doc(asUser('alice'), 'services/s2'), {
        providerId: 'alice',
        published: false,
        title: 'x',
        categoryId: 'hacking',
      })
    );
  });

  test('accepts a catalogue categoryId (draft)', async () => {
    await assertSucceeds(
      setDoc(doc(asUser('alice'), 'services/s2'), {
        providerId: 'alice',
        published: false,
        title: 'x',
        categoryId: 'plomberie',
      })
    );
  });
});

// ---------------------------------------------------------------------------
// Encadre pricing guard (spec pricing-ranges): the server, not the app, is the
// source of truth for price bounds. Reads config/pricing on every write.
// ---------------------------------------------------------------------------
describe('pricing guard', () => {
  beforeEach(seedPricing);

  const base = (over: Record<string, unknown> = {}) => ({
    providerId: 'alice',
    published: false,
    title: 'x',
    categoryId: 'menage',
    priceType: 'hourly',
    price: 2000,
    extraTasks: [] as string[],
    ...over,
  });
  const write = (over: Record<string, unknown> = {}, id = 's1') =>
    setDoc(doc(asUser('alice'), `services/${id}`), base(over));

  // Validates the three rule constructs the design assumes (archi 4.2, R4):
  // let-bindings, toSet().hasOnly() on a list, nested ternary. If any were
  // unsupported the in-range accept below would error out instead of passing.
  test('accepts an in-range hourly price', async () => {
    await assertSucceeds(write());
  });

  test('rejects a price below the floor', async () => {
    await assertFails(write({ price: 999 }));
  });

  test('rejects a price above the ceiling', async () => {
    await assertFails(write({ price: 3501 }));
  });

  test('accepts the exact floor and ceiling', async () => {
    await assertSucceeds(write({ price: 1000 }, 'floor'));
    await assertSucceeds(write({ price: 3500 }, 'ceil'));
  });

  test('one extra task raises the ceiling to 4375', async () => {
    await assertSucceeds(write({ price: 4375, extraTasks: ['cuisine'] }, 'x1'));
    await assertFails(write({ price: 4376, extraTasks: ['cuisine'] }, 'x2'));
  });

  test('the floor never moves with extra tasks', async () => {
    // Still 1000, not raised by the extra task (spec decision 10).
    await assertSucceeds(write({ price: 1000, extraTasks: ['cuisine'] }, 'f1'));
    await assertFails(write({ price: 999, extraTasks: ['cuisine'] }, 'f2'));
  });

  test('rejects more than three extra tasks', async () => {
    await assertFails(
      write({
        price: 3000,
        extraTasks: ['cuisine', 'gardeEnfants', 'repassage', 'menage'],
      })
    );
  });

  test('rejects an extra task equal to the main category', async () => {
    await assertFails(write({ extraTasks: ['menage'] }));
  });

  test('duplicate extra tasks cannot inflate the ceiling', async () => {
    // Three copies of one task must NOT unlock the N=3 cap (6125); the list
    // has duplicates and covers only one real extra, so 6125 is rejected and
    // the true one-extra ceiling (4375) still applies.
    await assertFails(
      write({ price: 6125, extraTasks: ['cuisine', 'cuisine', 'cuisine'] }, 'dup1')
    );
    await assertFails(
      write({ price: 4375, extraTasks: ['cuisine', 'cuisine'] }, 'dup2')
    );
  });

  test('rejects a fractional (non-integer) price', async () => {
    await assertFails(write({ price: 2000.99 }));
  });

  test('rejects an extra task outside the bounded categories', async () => {
    await assertFails(write({ extraTasks: ['plomberie'] }));
  });

  test('rejects an unknown priceType', async () => {
    await assertFails(write({ priceType: 'weekly', price: 2000 }));
  });

  test('rejects a priceMax present outside the monthly mode', async () => {
    await assertFails(write({ price: 2000, priceMax: 3000 }));
  });

  describe('monthly range', () => {
    const monthly = (over: Record<string, unknown> = {}, id = 'm1') =>
      setDoc(
        doc(asUser('alice'), `services/${id}`),
        base({
          priceType: 'monthly',
          price: 60000,
          priceMax: 90000,
          ...over,
        })
      );

    test('accepts a valid min/max range', async () => {
      await assertSucceeds(monthly());
    });

    test('rejects a max below the min', async () => {
      await assertFails(monthly({ price: 90000, priceMax: 60000 }));
    });

    test('rejects a min below the floor', async () => {
      await assertFails(monthly({ price: 49000, priceMax: 90000 }));
    });

    test('rejects a max above the ceiling', async () => {
      await assertFails(monthly({ price: 60000, priceMax: 150001 }));
    });

    test('rejects a monthly listing missing priceMax', async () => {
      await assertFails(
        setDoc(
          doc(asUser('alice'), 'services/m_nomax'),
          base({ priceType: 'monthly', price: 60000 })
        )
      );
    });

    test('rejects a fractional priceMax', async () => {
      await assertFails(monthly({ price: 60000, priceMax: 90000.5 }));
    });
  });

  test('leaves the five off-launch categories at a free price', async () => {
    await assertSucceeds(
      setDoc(doc(asUser('alice'), 'services/free1'), {
        providerId: 'alice',
        published: false,
        title: 'x',
        categoryId: 'plomberie',
        priceType: 'hourly',
        price: 999999,
      })
    );
  });

  test('rejects an out-of-range price on UPDATE too', async () => {
    await seed((db) =>
      setDoc(doc(db, 'services/upd'), base({ price: 2000 }))
    );
    await assertFails(
      updateDoc(doc(asUser('alice'), 'services/upd'), { price: 50000 })
    );
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'services/upd'), { price: 3000 })
    );
  });

  test('fails closed when config/pricing is absent', async () => {
    await env.clearFirestore(); // remove the seeded grid
    await assertFails(write({ price: 2000 }));
  });

  describe('config/pricing document', () => {
    test('is readable by an anonymous client', async () => {
      await assertSucceeds(getDoc(doc(anon(), 'config/pricing')));
    });

    test('cannot be written by an authenticated client', async () => {
      await assertFails(
        setDoc(doc(asUser('alice'), 'config/pricing'), PRICING_GRID)
      );
    });

    test('cannot be written even by an admin (console-only)', async () => {
      await assertFails(
        setDoc(doc(asAdmin(), 'config/pricing'), PRICING_GRID)
      );
    });
  });
});

// ---------------------------------------------------------------------------
// Data export requests, owner + support read; client cannot self-create
// ---------------------------------------------------------------------------
describe('data export requests', () => {
  beforeEach(async () => {
    await seed((db) =>
      setDoc(doc(db, 'data_export_requests/r1'), {
        userId: 'alice',
        email: 'alice@example.com',
        status: 'pending',
      })
    );
  });

  test('owner can read their own request', async () => {
    await assertSucceeds(getDoc(doc(asUser('alice'), 'data_export_requests/r1')));
  });

  test('another user cannot read it', async () => {
    await assertFails(getDoc(doc(asUser('bob'), 'data_export_requests/r1')));
  });

  test('support can read it', async () => {
    await assertSucceeds(
      getDoc(doc(asUser('sup', { support: true }), 'data_export_requests/r1'))
    );
  });

  test('a client cannot create a request directly (Cloud Function only)', async () => {
    await assertFails(
      setDoc(doc(asUser('alice'), 'data_export_requests/r2'), {
        userId: 'alice',
        email: 'alice@example.com',
        status: 'pending',
      })
    );
  });
});

// ---------------------------------------------------------------------------
// Core invariants, users PII guard, notifications, default deny
// ---------------------------------------------------------------------------
describe('core access invariants', () => {
  test('user create cannot include phoneE164 (server-only)', async () => {
    await assertFails(
      setDoc(doc(asUser('alice'), 'users/alice'), {
        displayName: 'Alice',
        phoneE164: '+33600000000',
      })
    );
    await assertSucceeds(
      setDoc(doc(asUser('alice'), 'users/alice'), { displayName: 'Alice' })
    );
  });

  test('user cannot change their email after create', async () => {
    await seed((db) =>
      setDoc(doc(db, 'users/alice'), { displayName: 'A', email: 'a@x.dev' })
    );
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), { email: 'evil@x.dev' })
    );
  });

  test('notifications: owner reads own, cannot create, can only flip read', async () => {
    await seed((db) =>
      setDoc(doc(db, 'notifications/alice/items/n1'), {
        type: 'x',
        read: false,
      })
    );
    await assertSucceeds(
      getDoc(doc(asUser('alice'), 'notifications/alice/items/n1'))
    );
    await assertFails(
      getDoc(doc(asUser('bob'), 'notifications/alice/items/n1'))
    );
    await assertFails(
      setDoc(doc(asUser('alice'), 'notifications/alice/items/n2'), {
        type: 'y',
        read: false,
      })
    );
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'notifications/alice/items/n1'), {
        read: true,
      })
    );
    await assertFails(
      updateDoc(doc(asUser('alice'), 'notifications/alice/items/n1'), {
        type: 'tampered',
      })
    );
  });

  test('reviews reject out-of-range ratings / unauthenticated', async () => {
    await assertFails(
      setDoc(doc(anon(), 'reviews/x'), { rating: 5, reviewerId: 'a' })
    );
  });

  test('default-deny: unknown collection is not readable', async () => {
    await assertFails(getDoc(doc(asUser('alice'), 'secret_stuff/x')));
  });
});

// ---------------------------------------------------------------------------
// The avatarId guard on `users`. Budget line S2: every rule touched gets a
// test that PASSES for the allowed and FAILS for the forbidden.
// ---------------------------------------------------------------------------
describe('users avatarId is a catalogue token', () => {
  beforeEach(async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'users/alice'), {
        displayName: 'Alice',
        email: 'alice@example.com',
        country: 'FR',
      });
    });
  });

  test('the owner CAN set a well-formed token', async () => {
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), {
        avatarId: 'human_afro1_t2',
      })
    );
  });

  test('the owner CAN clear it with null', async () => {
    // Present-with-null is what a client sends right after an erasure, and a
    // rule refusing it would block the very write that clears an avatar. Do
    // NOT tighten this without reading avatarIdOk: `in` treats absent and null
    // as different things.
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), { avatarId: null })
    );
  });

  test('a path traversal is REFUSED', async () => {
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), {
        avatarId: 'human_../../etc/passwd',
      })
    );
  });

  test('a non-string is REFUSED', async () => {
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), { avatarId: 42 })
    );
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), { avatarId: { tone: 3 } })
    );
  });

  test('an oversized value is REFUSED', async () => {
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), {
        avatarId: 'human_' + 'a'.repeat(5000),
      })
    );
  });

  test('uppercase is REFUSED, not normalised', async () => {
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), {
        avatarId: 'Human_afro1_t2',
      })
    );
  });

  test('a tone outside the closed range is REFUSED', async () => {
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), {
        avatarId: 'human_afro1_t7',
      })
    );
  });

  test('a document with NO avatarId is still writable', async () => {
    // The compatibility test everyone forgets. Every account in production is
    // in this state.
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), { displayName: 'Alice B' })
    );
  });

  test('a legacy off-grammar value does not FREEZE the document', async () => {
    // THE test the affectedKeys() scoping exists for, and it only works
    // written as updateDoc. A setDoc here would be a full overwrite, avatarId
    // would be absent from request.resource.data, avatarIdOk would return true
    // through its `!('avatarId' in ...)` branch, and removing the scoping
    // would make NOTHING go red: the guard against a frozen account would be
    // declared verified by a test that never touches it.
    //
    // Every client write to `users` is a merge, including the single-key
    // pushToken refresh on every app start, so an unscoped guard would lock
    // this document out of all of them.
    await seed(async (db) => {
      await setDoc(
        doc(db, 'users/alice'),
        { avatarId: 'legacy-value-from-elsewhere' },
        { merge: true }
      );
    });
    await assertSucceeds(
      updateDoc(doc(asUser('alice'), 'users/alice'), { displayName: 'Alice B' })
    );
  });

  test('but CHANGING one off-grammar value for another is REFUSED', async () => {
    // The scoping is not a hole: a write that touches the field is judged.
    await seed(async (db) => {
      await setDoc(
        doc(db, 'users/alice'),
        { avatarId: 'legacy-value-from-elsewhere' },
        { merge: true }
      );
    });
    await assertFails(
      updateDoc(doc(asUser('alice'), 'users/alice'), {
        avatarId: 'another-bad-value',
      })
    );
  });

  test('CREATE with an off-grammar token is REFUSED', async () => {
    // Covered independently of update: the create rule has its own guard, and
    // a hostile client would otherwise just write the value at sign-up.
    await assertFails(
      setDoc(doc(asUser('carol'), 'users/carol'), {
        displayName: 'Carol',
        email: 'carol@example.com',
        avatarId: '../../etc/passwd',
      })
    );
  });

  test('CREATE with a well-formed token is allowed', async () => {
    await assertSucceeds(
      setDoc(doc(asUser('dave'), 'users/dave'), {
        displayName: 'Dave',
        email: 'dave@example.com',
        avatarId: 'animal_blob1',
      })
    );
  });

  test('the REAL erase write shape is allowed', async () => {
    // Every test above uses updateDoc, but the app writes
    // set({photoPath: deleteField(), avatarId: ...}, {merge: true}) from
    // FirestoreUserRepository.setProfileImage. All branches of avatarIdOk are
    // covered by the other cases, yet the exact request shape of the erase
    // path was never put in front of the rules: if it were refused, every
    // "pick an avatar over a photo" and every "remove" would fail with
    // PERMISSION_DENIED and only a smoke test would notice.
    await assertSucceeds(
      setDoc(
        doc(asUser('alice'), 'users/alice'),
        { photoPath: deleteField(), avatarId: 'animal_blob1' },
        { merge: true }
      )
    );
    // And the same shape carrying a bad token is still refused.
    await assertFails(
      setDoc(
        doc(asUser('alice'), 'users/alice'),
        { photoPath: deleteField(), avatarId: '../../etc/passwd' },
        { merge: true }
      )
    );
  });

  test('a THIRD PARTY cannot write somebody else avatarId', async () => {
    await assertFails(
      updateDoc(doc(asUser('mallory'), 'users/alice'), {
        avatarId: 'animal_blob1',
      })
    );
  });
});

// Regression 2026-12-06: any signed-in account could read anyone's users doc,
// phone number and email included, and could share any number on a booking.
describe('contact details stay private', () => {
  beforeEach(async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'users/bob'), {
        displayName: 'Bob',
        email: 'bob@example.com',
        phoneE164: '+221770000000',
        country: 'SN',
      });
      await setDoc(doc(db, 'users/alice'), {
        displayName: 'Alice',
        email: 'alice@example.com',
        phoneE164: '+33612345678',
        country: 'FR',
      });
      await setDoc(doc(db, 'bookings/b1'), {
        customerId: 'alice',
        providerId: 'bob',
        status: 'accepted',
      });
    });
  });

  test('another signed-in account CANNOT read a users doc', async () => {
    await assertFails(getDoc(doc(asUser('mallory'), 'users/bob')));
    await assertFails(getDoc(doc(asUser('alice'), 'users/bob')));
  });

  test('the owner and support staff can', async () => {
    await assertSucceeds(getDoc(doc(asUser('bob'), 'users/bob')));
    await assertSucceeds(getDoc(doc(asUser('agent', { support: true }), 'users/bob')));
    await assertSucceeds(getDoc(doc(asAdmin(), 'users/bob')));
  });

  test('a participant shares the number on their account', async () => {
    await assertSucceeds(
      setDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/alice'), {
        phone: '+33612345678',
        createdAt: Timestamp.now(),
      })
    );
  });

  test('a participant CANNOT share a number that is not theirs', async () => {
    await assertFails(
      setDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/alice'), {
        phone: '+33699999999',
        createdAt: Timestamp.now(),
      })
    );
    await seed((db) =>
      setDoc(doc(db, 'bookings/b1/phoneShares/alice'), {
        phone: '+33612345678',
        createdAt: Timestamp.now(),
      })
    );
    await assertFails(
      setDoc(
        doc(asUser('alice'), 'bookings/b1/phoneShares/alice'),
        { phone: '+221770000000' },
        { merge: true }
      )
    );
  });

  test('a participant CANNOT share once the booking is done', async () => {
    await seed((db) => setDoc(doc(db, 'bookings/b1'), { customerId: 'alice', providerId: 'bob', status: 'done' }));
    await assertFails(
      setDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/alice'), {
        phone: '+33612345678',
        createdAt: Timestamp.now(),
      })
    );
  });

  test('a blocked pair no longer reads each other number, but each reads its own', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'bookings/b1/phoneShares/alice'), { phone: '+33612345678', createdAt: Timestamp.now() });
      await setDoc(doc(db, 'bookings/b1/phoneShares/bob'), { phone: '+221770000000', createdAt: Timestamp.now() });
    });
    await assertSucceeds(getDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/bob')));
    // The app reads each share by id: listing would bypass the block check.
    await assertFails(getDocs(collection(asUser('alice'), 'bookings/b1/phoneShares')));
    await seed((db) => setDoc(doc(db, 'users/bob/blockedUsers/alice'), { at: Timestamp.now() }));
    await assertFails(getDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/bob')));
    await assertFails(getDoc(doc(asUser('bob'), 'bookings/b1/phoneShares/alice')));
    await assertSucceeds(getDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/alice')));
  });

  test('the sharer can withdraw their number, after the end too', async () => {
    await seed(async (db) => {
      await setDoc(doc(db, 'bookings/b1'), { customerId: 'alice', providerId: 'bob', status: 'done' });
      await setDoc(doc(db, 'bookings/b1/phoneShares/alice'), { phone: '+33612345678', createdAt: Timestamp.now() });
      await setDoc(doc(db, 'bookings/b1/phoneShares/bob'), { phone: '+221770000000', createdAt: Timestamp.now() });
    });
    await assertSucceeds(deleteDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/alice')));
    // Nobody withdraws the other party's number.
    await assertFails(deleteDoc(doc(asUser('alice'), 'bookings/b1/phoneShares/bob')));
    await assertFails(deleteDoc(doc(asUser('mallory'), 'bookings/b1/phoneShares/bob')));
  });
});

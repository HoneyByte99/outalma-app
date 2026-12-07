// Test data for outalmaservice-d1e59: seed passwords, and one booking in every state for the outalma.test accounts, dated around the run.
// Usage from the app folder: node scripts/seed-test-2026.js [--dry-run]. Credentials: GOOGLE_APPLICATION_CREDENTIALS, scripts/service-account.json or gcloud.
// Safe to re-run: fixed t26_ ids, existing documents are left alone.

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const NM = path.join(__dirname, '../functions/node_modules/');
const admin = require(NM + 'firebase-admin');
const { Firestore, FieldValue, Timestamp } = require(NM + '@google-cloud/firestore');
const { OAuth2Client } = require(NM + 'google-auth-library');

const projectId = 'outalmaservice-d1e59';
const DRY = process.argv.includes('--dry-run');

function connect() {
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS || path.join(__dirname, 'service-account.json');
  if (fs.existsSync(key)) {
    admin.initializeApp({ projectId, credential: admin.credential.cert(key) });
    return { auth: admin.auth(), db: new Firestore({ projectId, keyFilename: key }) };
  }
  const token = () => execFileSync('gcloud', ['auth', 'print-access-token']).toString().trim();
  admin.initializeApp({
    projectId,
    credential: { getAccessToken: async () => ({ access_token: token(), expires_in: 3000 }) },
  });
  const authClient = new OAuth2Client();
  authClient.setCredentials({ access_token: token() });
  return { auth: admin.auth(), db: new Firestore({ projectId, authClient }) };
}

const { auth, db } = connect();

const TEST_PASSWORDS = {
  'admin.test@outalma-test.dev': 'OutalmaAdmin2026!',
  'mod.test@outalma-test.dev': 'OutalmaMod2026!',
};
const DEFAULT_PASSWORD = 'outalma2026!';
const SEED_EMAIL = /@(outalma\.test|outalma-test\.dev)$/;

const HOUR = 3600 * 1000;
const DAY = 24 * HOUR;
const now = Date.now();
// Dakar is UTC all year, so a whole UTC hour is a whole hour on the app's clock.
const at = (days, hour) => {
  const d = new Date(now + days * DAY);
  d.setUTCHours(hour, 0, 0, 0);
  return Timestamp.fromDate(d);
};
const ago = (ms) => Timestamp.fromMillis(now - ms);
const fixed = (iso) => Timestamp.fromDate(new Date(iso));

const counts = {};
const bump = (k) => { counts[k] = (counts[k] || 0) + 1; };

async function createOnce(ref, data, label) {
  if ((await ref.get()).exists) return false;
  bump(label);
  if (!DRY) await ref.set(data);
  return true;
}

async function setPasswords() {
  let pageToken;
  do {
    const page = await auth.listUsers(1000, pageToken);
    for (const u of page.users) {
      if (!SEED_EMAIL.test(u.email || '')) continue;
      bump('passwords');
      if (!DRY) await auth.updateUser(u.uid, { password: TEST_PASSWORDS[u.email] || DEFAULT_PASSWORD });
    }
    pageToken = page.pageToken;
  } while (pageToken);
}

async function uidOf(email) {
  return (await auth.getUserByEmail(email)).uid;
}

const ADDRESSES = {
  plateau: { address: 'Rue Carnot 12, Plateau, Dakar', lat: 14.6681, lng: -17.4387 },
  mermoz: { address: 'Mermoz Pyrotechnie, Villa 41, Dakar', lat: 14.7086, lng: -17.4741 },
  almadies: { address: 'Route des Almadies, Résidence Kër Gui, Dakar', lat: 14.7448, lng: -17.5167 },
  sacreCoeur: { address: 'Sacré-Coeur 3, Villa 120, Dakar', lat: 14.7104, lng: -17.4611 },
  ouakam: { address: 'Ouakam Cité Avion, Villa 18, Dakar', lat: 14.7228, lng: -17.4893 },
};

const NEW_SERVICES = (ahmed, pierre) => [
  {
    id: 't26_svc_ahmed_jardin', providerId: ahmed, categoryId: 'jardinage',
    title: 'Entretien de jardin et arrosage',
    description: 'Tonte, taille des haies, désherbage et arrosage. Je viens avec mon matériel et j\'emporte les déchets verts.',
    priceType: 'hourly', price: 4000, photos: ['https://images.unsplash.com/photo-1416879595882-3373a0480b5b?w=900&q=80'],
    serviceZones: [{ label: 'Dakar Almadies', lat: 14.7448, lng: -17.5167, radiusKm: 15 }],
  },
  {
    id: 't26_svc_ahmed_peinture', providerId: ahmed, categoryId: 'peinture',
    title: 'Peinture intérieure, chambre ou salon',
    description: 'Préparation des murs, deux couches, protection des meubles et des sols. Devis sur photo.',
    priceType: 'fixed', price: 45000, photos: ['https://images.unsplash.com/photo-1562259949-e8e7689d7828?w=900&q=80'],
    serviceZones: [{ label: 'Dakar Mermoz', lat: 14.7086, lng: -17.4741, radiusKm: 12 }],
  },
  {
    id: 't26_svc_pierre_plomberie', providerId: pierre, categoryId: 'plomberie',
    title: 'Fuite, robinet, chasse d\'eau',
    description: 'Dépannage plomberie dans la journée : fuites, robinets, chasses d\'eau, chauffe-eau. Pièces au prix coûtant.',
    priceType: 'hourly', price: 6000, photos: ['https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=900&q=80'],
    serviceZones: [{ label: 'Dakar Plateau', lat: 14.6681, lng: -17.4387, radiusKm: 15 }],
  },
  {
    id: 't26_svc_pierre_elec', providerId: pierre, categoryId: 'electricite',
    title: 'Électricité : prises, éclairage, tableau',
    description: 'Pose de prises et de luminaires, recherche de panne, mise aux normes du tableau électrique.',
    priceType: 'hourly', price: 7000, photos: ['https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=900&q=80'],
    serviceZones: [{ label: 'Dakar Sacré-Coeur', lat: 14.7104, lng: -17.4611, radiusKm: 15 }],
  },
];

async function main() {
  console.log(DRY ? 'Dry run, nothing is written.' : 'Writing to ' + projectId + '.');
  await setPasswords();

  const sophie = await uidOf('client1@outalma.test');
  const mamadou = await uidOf('client2@outalma.test');
  const marie = await uidOf('provider1@outalma.test');
  const ahmed = await uidOf('provider2@outalma.test');
  const pierre = await uidOf('provider3@outalma.test');
  const fatou = await uidOf('provider4@outalma.test');
  const names = { [sophie]: 'Sophie', [mamadou]: 'Mamadou', [marie]: 'Marie', [ahmed]: 'Ahmed', [pierre]: 'Pierre', [fatou]: 'Fatou' };

  if (!DRY) {
    await db.collection('users').doc(sophie).set({ activeMode: 'client' }, { merge: true });
    await db.collection('users').doc(mamadou).set({ activeMode: 'client' }, { merge: true });
    for (const uid of [marie, ahmed, pierre, fatou]) {
      await db.collection('users').doc(uid).set({ activeMode: 'provider' }, { merge: true });
    }
  }
  const profiles = {
    [ahmed]: { bio: 'Jardinier et peintre à Dakar depuis 10 ans. Travail propre, matériel fourni.', serviceArea: 'Dakar' },
    [pierre]: { bio: 'Plombier électricien, 12 ans de métier. Dépannage dans la journée à Dakar.', serviceArea: 'Dakar' },
  };
  for (const [uid, p] of Object.entries(profiles)) {
    const ref = db.collection('providers').doc(uid);
    const snap = await ref.get();
    if (snap.exists && !snap.get('bio')) {
      bump('provider bios');
      if (!DRY) await ref.set({ ...p, workingHourStart: 8, workingHourEnd: 19, active: true }, { merge: true });
    }
    await createOnce(ref, {
      uid, ...p, active: true, suspended: false, workingHourStart: 8, workingHourEnd: 19,
      createdAt: FieldValue.serverTimestamp(),
    }, 'providers');
  }

  for (const s of NEW_SERVICES(ahmed, pierre)) {
    const { id, ...data } = s;
    await createOnce(db.collection('services').doc(id), {
      ...data, published: true, extraTasks: [], pricingSchema: 2,
      createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
    }, 'services');
  }

  const serviceOf = async (uid, fallback) => {
    const s = await db.collection('services').where('providerId', '==', uid).limit(1).get();
    if (!s.empty) return { id: s.docs[0].id, categoryId: s.docs[0].get('categoryId') };
    return fallback;
  };
  const svc = {
    [marie]: await serviceOf(marie),
    [fatou]: await serviceOf(fatou),
    [ahmed]: { id: 't26_svc_ahmed_jardin', categoryId: 'jardinage' },
    [pierre]: { id: 't26_svc_pierre_plomberie', categoryId: 'plomberie' },
  };
  for (const uid of [marie, fatou]) if (!svc[uid]) throw new Error('No service for ' + names[uid]);

  // One booking in every state for the six test accounts, around today.
  const bookings = [
    { id: 't26_req_1', c: sophie, p: marie, status: 'requested', when: at(2, 10), addr: 'sacreCoeur', msg: 'Bonjour, ménage complet d\'un F3 avant l\'arrivée de ma famille.' },
    { id: 't26_req_2', c: mamadou, p: marie, status: 'requested', when: at(3, 15), addr: 'mermoz', msg: 'Pouvez-vous garder mes deux enfants de 15h à 19h ?' },
    { id: 't26_req_3', c: sophie, p: ahmed, status: 'requested', when: at(1, 9), addr: 'almadies', msg: 'Le jardin a besoin d\'une bonne taille, environ 200 m².' },
    { id: 't26_req_4', c: mamadou, p: fatou, status: 'requested', when: at(4, 11), addr: 'ouakam', msg: 'Repassage d\'une semaine de linge pour quatre personnes.' },
    { id: 't26_acc_now', c: sophie, p: marie, status: 'accepted', when: Timestamp.fromMillis(Math.ceil((now + HOUR / 2) / HOUR) * HOUR), addr: 'sacreCoeur', msg: 'Ménage de la cuisine et des sanitaires.', chat: true },
    { id: 't26_acc_later', c: mamadou, p: pierre, status: 'accepted', when: at(2, 9), addr: 'plateau', msg: 'Fuite sous l\'évier de la cuisine.', chat: true },
    { id: 't26_prog_1', c: sophie, p: fatou, status: 'in_progress', when: ago(2 * HOUR), startedAt: ago(90 * 60 * 1000), addr: 'sacreCoeur', msg: 'Repassage et rangement du linge.', chat: true },
    { id: 't26_prog_2', c: mamadou, p: marie, status: 'in_progress', when: ago(3 * HOUR), startedAt: ago(3 * HOUR), addr: 'mermoz', msg: 'Garde des enfants pour l\'après-midi.', chat: true },
    { id: 't26_done_fresh_1', c: sophie, p: marie, status: 'done', when: ago(DAY + 4 * HOUR), doneAt: ago(DAY), addr: 'sacreCoeur', msg: 'Grand ménage du salon.', chat: true },
    { id: 't26_done_fresh_2', c: mamadou, p: ahmed, status: 'done', when: ago(2 * DAY + 5 * HOUR), doneAt: ago(2 * DAY), addr: 'almadies', msg: 'Tonte et taille des haies.', chat: true },
    { id: 't26_done_1', c: sophie, p: pierre, status: 'done', when: fixed('2026-11-20T10:00:00Z'), doneAt: fixed('2026-11-20T13:00:00Z'), addr: 'sacreCoeur', msg: 'Le chauffe-eau ne chauffe plus.', chat: true,
      reviews: [[5, 'Pierre a trouvé la panne en dix minutes et a tout expliqué. Je recommande.'], [5, 'Cliente très accueillante, accès facile, paiement sans souci.']] },
    { id: 't26_done_2', c: mamadou, p: fatou, status: 'done', when: fixed('2026-11-10T09:00:00Z'), doneAt: fixed('2026-11-10T12:00:00Z'), addr: 'ouakam', msg: 'Ménage et repassage.', chat: true,
      reviews: [[4, 'Travail soigné, un peu de retard à l\'arrivée.'], [5, 'Très bon contact, consignes claires.']] },
    { id: 't26_done_3', c: sophie, p: ahmed, status: 'done', when: fixed('2026-10-15T08:00:00Z'), doneAt: fixed('2026-10-15T12:00:00Z'), addr: 'almadies', msg: 'Remise en état du jardin après la saison des pluies.', chat: true,
      reviews: [[5, 'Jardin méconnaissable, Ahmed est très soigneux.']] },
    { id: 't26_rej_1', c: mamadou, p: pierre, status: 'rejected', when: at(5, 16), addr: 'plateau', msg: 'Installation d\'un climatiseur.', rejectReason: 'Je ne pose pas de climatiseurs, désolé.' },
    { id: 't26_can_1', c: sophie, p: fatou, status: 'cancelled', when: at(6, 10), addr: 'sacreCoeur', msg: 'Ménage hebdomadaire.', chat: true, cancelledBy: 'client', cancelReason: 'Je serai en déplacement cette semaine.' },
    { id: 't26_exp_1', c: mamadou, p: ahmed, status: 'cancelled', when: ago(3 * DAY), addr: 'mermoz', msg: 'Arrosage pendant mes vacances.', cancelledBy: 'system', cancelReason: 'expired' },
  ];

  const CHAT_LINES = [
    ['c', 'Bonjour, merci d\'avoir accepté ! Le code du portail est au nom de la famille.'],
    ['p', 'Bonjour, avec plaisir. Je serai là à l\'heure prévue.'],
    ['c', 'Parfait, à tout à l\'heure.'],
  ];

  for (const b of bookings) {
    const ref = db.collection('bookings').doc(b.id);
    const accepted = !['requested', 'rejected'].includes(b.status) && !(b.status === 'cancelled' && !b.chat);
    const created = Timestamp.fromMillis(Math.min(now - HOUR, b.when.toMillis() - 2 * DAY));
    const doc = {
      customerId: b.c, providerId: b.p, serviceId: svc[b.p].id, status: b.status,
      requestMessage: b.msg, scheduledAt: b.when, schedule: null,
      addressSnapshot: ADDRESSES[b.addr], reminded24h: b.when.toMillis() < now + DAY, reminded1h: b.when.toMillis() < now + HOUR,
      createdAt: created,
      ...(accepted ? { acceptedAt: Timestamp.fromMillis(created.toMillis() + HOUR), chatId: 'chat_' + b.id } : {}),
      ...(b.startedAt || b.doneAt ? { startedAt: b.startedAt || b.when } : {}),
      ...(b.doneAt ? { doneAt: b.doneAt } : {}),
      ...(b.rejectReason ? { rejectReason: b.rejectReason, rejectedAt: Timestamp.fromMillis(created.toMillis() + 2 * HOUR) } : {}),
      ...(b.cancelledBy ? { cancelledBy: b.cancelledBy, cancelReason: b.cancelReason, cancelledAt: b.cancelledBy === 'system' ? b.when : ago(HOUR) } : {}),
    };
    await createOnce(ref, doc, 'bookings');

    if (accepted && b.chat) {
      const chatRef = db.collection('chats').doc('chat_' + b.id);
      const start = doc.acceptedAt.toMillis() + 10 * 60 * 1000;
      const last = Timestamp.fromMillis(start + (CHAT_LINES.length - 1) * 5 * 60 * 1000);
      if (await createOnce(chatRef, {
        bookingId: b.id, participantIds: [b.c, b.p], customerId: b.c, providerId: b.p,
        createdAt: doc.acceptedAt, lastMessageAt: last,
      }, 'chats')) {
        for (const [i, [who, text]] of CHAT_LINES.entries()) {
          const sender = who === 'c' ? b.c : b.p;
          await createOnce(chatRef.collection('messages').doc('m' + i), {
            chatId: chatRef.id, senderId: sender, type: 'text', text, mediaUrl: null,
            readBy: i === CHAT_LINES.length - 1 && b.status === 'accepted' ? [sender] : [b.c, b.p],
            createdAt: Timestamp.fromMillis(start + i * 5 * 60 * 1000),
          }, 'messages');
        }
      }
    }

    for (const [i, [rating, comment]] of (b.reviews || []).entries()) {
      const byClient = i === 0;
      const reviewer = byClient ? b.c : b.p;
      const reviewee = byClient ? b.p : b.c;
      const reviewRef = db.collection('reviews').doc(`${b.id}_${reviewer}`);
      const review = {
        bookingId: b.id, reviewerId: reviewer, revieweeId: reviewee, reviewerRole: byClient ? 'client' : 'provider',
        rating, comment, categoryId: svc[b.p].categoryId, hidden: false,
        createdAt: Timestamp.fromMillis(b.doneAt.toMillis() + (i + 1) * 3 * HOUR),
      };
      if ((await reviewRef.get()).exists) continue;
      bump('reviews');
      if (DRY) continue;
      await db.runTransaction(async (tx) => {
        if ((await tx.get(reviewRef)).exists) return;
        tx.set(reviewRef, review);
        if (!byClient) return;
        tx.set(db.collection('provider_ratings').doc(reviewee), {
          ratingSum: FieldValue.increment(rating), ratingCount: FieldValue.increment(1), updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        tx.set(db.collection('rating_events').doc(reviewRef.id), { counted: true, updatedAt: FieldValue.serverTimestamp() });
      });
    }
  }

  const notes = [
    [marie, 'provider', 'booking_requested', 'Nouvelle demande', 'Sophie demande un ménage dans deux jours.', 't26_req_1', false],
    [marie, 'provider', 'booking_requested', 'Nouvelle demande', 'Mamadou demande une garde d\'enfants.', 't26_req_2', false],
    [ahmed, 'provider', 'booking_requested', 'Nouvelle demande', 'Sophie demande un entretien de jardin demain.', 't26_req_3', false],
    [fatou, 'provider', 'booking_requested', 'Nouvelle demande', 'Mamadou demande du repassage.', 't26_req_4', false],
    [sophie, 'client', 'booking_accepted', 'Demande acceptée', 'Marie a accepté votre demande de ménage.', 't26_acc_now', false],
    [mamadou, 'client', 'booking_accepted', 'Demande acceptée', 'Pierre a accepté votre demande.', 't26_acc_later', true],
    [sophie, 'client', 'booking_in_progress', 'Prestation commencée', 'Fatou a commencé la prestation.', 't26_prog_1', false],
    [sophie, 'client', 'booking_done', 'Prestation terminée', 'Laissez un avis à Marie.', 't26_done_fresh_1', false],
    [mamadou, 'client', 'booking_rejected', 'Demande refusée', 'Pierre ne peut pas assurer cette prestation.', 't26_rej_1', true],
    [pierre, 'provider', 'review_received', 'Nouvel avis', 'Sophie vous a laissé 5 étoiles.', 't26_done_1', true],
  ];
  for (const [i, [uid, audience, type, title, body, bookingId, read]] of notes.entries()) {
    await createOnce(db.collection('notifications').doc(uid).collection('items').doc('t26_n' + i), {
      type, title, body, bookingId, chatId: null, audience, senderId: null, senderName: null, read,
      createdAt: Timestamp.fromMillis(now - (notes.length - i) * 20 * 60 * 1000),
    }, 'notifications');
  }

  console.log(counts);
  console.log('Seed accounts: ' + DEFAULT_PASSWORD + ' (admin.test and mod.test have their own, see TEST_PASSWORDS).');
}

main().then(() => process.exit(0)).catch((e) => { console.error(e); process.exit(1); });

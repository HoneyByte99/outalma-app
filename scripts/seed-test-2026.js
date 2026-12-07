// Test data for outalmaservice-d1e59: every seed account as prenom.nom@outalma.test with one password, both roles, a 2026 history and bookings in every state around the run.
// Usage from the app folder: node scripts/seed-test-2026.js [--dry-run]. Credentials: GOOGLE_APPLICATION_CREDENTIALS, scripts/service-account.json or gcloud.
// Safe to re-run: fixed t26_ and h26_ ids, existing documents are left alone, provider ratings are recomputed from the reviews.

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
  'admin@outalma.test': 'OutalmaAdmin2026!',
  'moderateur@outalma.test': 'OutalmaMod2026!',
};
const STAFF_EMAILS = {
  'admin.test@outalma-test.dev': 'admin@outalma.test',
  'mod.test@outalma-test.dev': 'moderateur@outalma.test',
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

// Rewrites the listed fields of an existing document when they differ.
async function syncFields(ref, want, fields, label) {
  const have = (await ref.get()).data() || {};
  const patch = {};
  for (const f of fields) if (want[f] !== undefined && JSON.stringify(have[f]) !== JSON.stringify(want[f])) patch[f] = want[f];
  if (!Object.keys(patch).length) return;
  bump(label);
  if (!DRY) await ref.update(patch);
}

const slug = (name) => name.normalize('NFD').replace(/[\u0300-\u036f]/g, '')
  .toLowerCase().replace(/[^a-z0-9]+/g, '.').replace(/^\.|\.$/g, '');

async function seedAccounts() {
  const out = [];
  let pageToken;
  do {
    const page = await auth.listUsers(1000, pageToken);
    out.push(...page.users.filter((u) => SEED_EMAIL.test(u.email || '')));
    pageToken = page.pageToken;
  } while (pageToken);
  return out;
}

// One address format for every seed, whatever its role: prenom.nom@outalma.test.
async function renameSeeds() {
  for (const u of await seedAccounts()) {
    if (Object.values(STAFF_EMAILS).includes(u.email)) continue;
    let email = STAFF_EMAILS[u.email];
    if (!email) {
      const doc = await db.collection('users').doc(u.uid).get();
      const name = doc.exists ? doc.get('displayName') : u.displayName;
      if (!name) continue;
      email = slug(name) + '@outalma.test';
    }
    if (email === u.email && u.emailVerified) continue;
    bump('emails');
    if (DRY) { console.log('  ' + email); continue; }
    await auth.updateUser(u.uid, { email, emailVerified: true });
    const ref = db.collection('users').doc(u.uid);
    if ((await ref.get()).exists) await ref.update({ email });
  }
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

const OLD_EMAILS = {
  'sophie.martin': 'client1', 'mamadou.diallo': 'client2', 'marie.leclerc': 'provider1',
  'ahmed.sow': 'provider2', 'pierre.dubois': 'provider3', 'fatou.ndiaye': 'provider4',
};

async function uidOf(email) {
  try {
    return (await auth.getUserByEmail(email)).uid;
  } catch (e) {
    const old = OLD_EMAILS[email.split('@')[0]];
    if (!DRY || !old) throw e;
    return (await auth.getUserByEmail(old + '@outalma.test')).uid;
  }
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
    id: 't26_svc_ahmed_jardin', providerId: ahmed, categoryId: 'cuisine',
    title: 'Cuisine sénégalaise pour la semaine',
    description: 'Je cuisine chez vous les plats de la semaine, mis en boîtes et étiquetés. Courses possibles la veille.',
    priceType: 'hourly', price: 3500, photos: ['seed/services/cuisine_01.jpg'],
    serviceZones: [{ label: 'Dakar Almadies', lat: 14.7448, lng: -17.5167, radiusKm: 15 }],
  },
  {
    id: 't26_svc_ahmed_peinture', providerId: ahmed, categoryId: 'repassage',
    title: 'Repassage à domicile, chemises et boubous',
    description: 'Repassage soigné du linge de la famille, tenues de fête comprises, pliage et rangement.',
    priceType: 'hourly', price: 2200, photos: ['seed/services/repassage_01.jpg'],
    serviceZones: [{ label: 'Dakar Mermoz', lat: 14.7086, lng: -17.4741, radiusKm: 12 }],
  },
  {
    id: 't26_svc_pierre_plomberie', providerId: pierre, categoryId: 'menage',
    title: 'Ménage de bureaux et d\'appartements',
    description: 'Ménage régulier ou ponctuel, bureaux et logements. Je m\'adapte à vos horaires, même tôt le matin.',
    priceType: 'hourly', price: 3000, photos: ['https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=900&q=80'],
    serviceZones: [{ label: 'Dakar Plateau', lat: 14.6681, lng: -17.4387, radiusKm: 15 }],
  },
  {
    id: 't26_svc_pierre_elec', providerId: pierre, categoryId: 'gardeEnfants',
    title: 'Garde d\'enfants le mercredi et le samedi',
    description: 'Sorties au parc, jeux, goûter et devoirs. Papa de trois enfants, patient et ponctuel.',
    priceType: 'hourly', price: 2000, photos: ['https://images.unsplash.com/photo-1503454537195-1dcabb73ffb9?w=900&q=80'],
    serviceZones: [{ label: 'Dakar Sacré-Coeur', lat: 14.7104, lng: -17.4611, radiusKm: 15 }],
  },
];

// ---------------------------------------------------------------------------
// History: every seed is both a client and a provider, with a year of bookings
// ---------------------------------------------------------------------------

const PHOTO = (id) => `https://images.unsplash.com/${id}?w=900&q=80`;
// Only the four categories the app shows during the MVP (CategoryId.visibleInClientFilter), two listings each.
const CATALOGUE = {
  menage: [
    { title: 'Ménage complet à domicile', desc: 'Sols, cuisine, sanitaires et poussières. Produits fournis sur demande.', price: 2500, type: 'hourly', photo: PHOTO('photo-1581578731548-c64695cc6952') },
    { title: 'Grand ménage et vitres', desc: 'Ménage de fond, vitres, placards et terrasse, idéal avant une arrivée ou un départ.', price: 15000, type: 'fixed', photo: PHOTO('photo-1581578731548-c64695cc6952') },
  ],
  repassage: [
    { title: 'Repassage et pliage du linge', desc: 'Repassage soigné, chemises et linge de maison, rangement compris.', price: 2000, type: 'hourly', photo: 'seed/services/repassage_01.jpg' },
    { title: 'Linge repassé dans la journée', desc: 'Je passe le matin, votre linge est repassé et rangé le soir même. Boubous et tenues de fête bienvenus.', price: 2500, type: 'hourly', photo: 'seed/services/repassage_01.jpg' },
  ],
  cuisine: [
    { title: 'Cuisine familiale à domicile', desc: 'Thiéboudienne, yassa, mafé : repas de la semaine préparés chez vous.', price: 3000, type: 'hourly', photo: 'seed/services/cuisine_01.jpg' },
    { title: 'Repas de fête et réceptions', desc: 'Baptêmes, anniversaires, Tabaski : menus pour 10 à 40 personnes, courses comprises sur devis.', price: 35000, type: 'fixed', photo: 'seed/services/cuisine_01.jpg' },
  ],
  gardeEnfants: [
    { title: 'Garde d\'enfants et aide aux devoirs', desc: 'Garde après l\'école, goûter, devoirs et coucher. Expérience avec les petits.', price: 1800, type: 'hourly', photo: PHOTO('photo-1503454537195-1dcabb73ffb9') },
    { title: 'Baby-sitting en soirée', desc: 'Garde du soir et du week-end, repas des enfants et coucher. Références sur demande.', price: 2000, type: 'hourly', photo: PHOTO('photo-1503454537195-1dcabb73ffb9') },
  ],
};
const CATS = Object.keys(CATALOGUE);
const PLACES = [
  ['Dakar Plateau', 14.6681, -17.4387], ['Dakar Mermoz', 14.7086, -17.4741], ['Dakar Almadies', 14.7448, -17.5167],
  ['Dakar Sacré-Coeur', 14.7104, -17.4611], ['Dakar Ouakam', 14.7228, -17.4893], ['Dakar Point E', 14.6950, -17.4630],
  ['Dakar Yoff', 14.7539, -17.4729], ['Dakar Liberté 6', 14.7266, -17.4565], ['Dakar Fann', 14.6890, -17.4670],
];
const REQUESTS = [
  'Bonjour, êtes-vous disponible à cette date ?',
  'Bonjour, c\'est pour un appartement de trois pièces.',
  'Merci de m\'appeler en arrivant, l\'interphone ne marche pas.',
  'Nous sommes deux à la maison, le travail est assez urgent.',
];
const CLIENT_REVIEWS = {
  5: ['Excellent travail, ponctuel et très soigneux.', 'Parfait du début à la fin, je recommande.'],
  4: ['Bon travail, un peu de retard à l\'arrivée.', 'Très bien, quelques détails à reprendre.'],
  3: ['Correct, sans plus.', 'Le travail est fait mais il a fallu insister.'],
  2: ['Déçu, le résultat ne correspond pas à l\'annonce.'],
};
const PROVIDER_REVIEWS = {
  5: ['Client très accueillant, consignes claires.', 'Tout était prêt à mon arrivée, merci.'],
  4: ['Bon contact, accès un peu compliqué.', 'Agréable, paiement rapide.'],
  3: ['Consignes changées en cours de route.'],
  2: ['Absent au rendez-vous, j\'ai dû attendre.'],
};
const CHAT = [
  ['c', 'Bonjour, merci d\'avoir accepté. Je vous envoie l\'adresse exacte.'],
  ['p', 'Bonjour, merci. Je serai là à l\'heure prévue.'],
  ['c', 'Parfait. Le code du portail est 2580.'],
  ['p', 'C\'est noté, à bientôt.'],
];
const START_2026 = Date.UTC(2026, 0, 1);
const pick = (arr, k) => arr[k % arr.length];

async function history() {
  const seeds = [];
  for (const u of await seedAccounts()) {
    const doc = await db.collection('users').doc(u.uid).get();
    if (doc.exists) seeds.push({ uid: u.uid, name: doc.get('displayName'), doc });
  }
  seeds.sort((a, b) => a.uid.localeCompare(b.uid));
  const n = seeds.length;
  const first = (x) => x.name.split(' ')[0];

  // Both roles for everyone: a complete profile, a provider profile, two services at least.
  const servicesOf = {};
  for (const [i, u] of seeds.entries()) {
    const patch = {};
    if (!u.doc.get('phoneE164')) patch.phoneE164 = '+3363998' + String(1000 + i).slice(-4);
    if (!u.doc.get('termsAcceptedAt')) patch.termsAcceptedAt = Timestamp.fromMillis(START_2026);
    if (Object.keys(patch).length) { bump('profiles completed'); if (!DRY) await u.doc.ref.update(patch); }

    const place = pick(PLACES, i);
    const pref = db.collection('providers').doc(u.uid);
    const psnap = await pref.get();
    if (!psnap.exists || !psnap.get('bio')) {
      bump('provider profiles');
      if (!DRY) await pref.set({
        uid: u.uid, bio: `${first(u)}, à votre service à ${place[0].replace('Dakar ', '')} et dans tout Dakar. Ponctualité et travail soigné.`,
        serviceArea: place[0], active: true, suspended: false, workingHourStart: 8, workingHourEnd: 19,
        ...(psnap.exists ? {} : { createdAt: Timestamp.fromMillis(START_2026) }),
      }, { merge: true });
    }

    const own = (await db.collection('services').where('providerId', '==', u.uid).get()).docs
      .filter((d) => d.get('published') !== false)
      .map((d) => ({ id: d.id, categoryId: d.get('categoryId') }));
    for (let k = own.length; k < 2; k++) {
      const cat = pick(CATS, i * 2 + k);
      const c = pick(CATALOGUE[cat], i);
      const id = `h26_svc_${u.uid}_${k}`;
      await createOnce(db.collection('services').doc(id), {
        providerId: u.uid, categoryId: cat, title: c.title, description: c.desc, priceType: c.type, price: c.price,
        published: true, extraTasks: [], pricingSchema: 2, photos: [c.photo],
        serviceZones: [{ label: place[0], lat: place[1], lng: place[2], radiusKm: 15 }],
        createdAt: Timestamp.fromMillis(START_2026), updatedAt: Timestamp.fromMillis(START_2026),
      }, 'services');
      own.push({ id, categoryId: cat });
    }
    servicesOf[u.uid] = own;
  }

  const existing = new Set((await db.collection('bookings').where(Firestore.FieldPath.documentId(), '>=', 'h26_').where(Firestore.FieldPath.documentId(), '<', 'h27').select().get()).docs.map((d) => d.id));
  const writer = db.bulkWriter();
  const put = (ref, data, label) => { bump(label); if (!DRY) writer.set(ref, data); };

  const book = (id, i, c, p, slot, status, extra = {}) => {
    if (existing.has(id)) return null;
    const svc = pick(servicesOf[p.uid], i);
    const place = pick(PLACES, i + 3);
    const created = Timestamp.fromMillis(Math.min(now - HOUR, slot - 3 * DAY));
    const accepted = !['requested', 'rejected'].includes(status) && extra.cancelledBy !== 'system' && !extra.beforeAccept;
    const { beforeAccept, ...fields } = extra;
    const doc = {
      customerId: c.uid, providerId: p.uid, serviceId: svc.id, status,
      requestMessage: pick(REQUESTS, i), scheduledAt: Timestamp.fromMillis(slot), schedule: null,
      addressSnapshot: { address: `Villa ${10 + (i % 90)}, ${place[0]}`, lat: place[1], lng: place[2] },
      reminded24h: slot < now + DAY, reminded1h: slot < now + HOUR, createdAt: created,
      ...(accepted ? { acceptedAt: Timestamp.fromMillis(created.toMillis() + 2 * HOUR), chatId: 'chat_' + id } : {}),
      ...fields,
    };
    put(db.collection('bookings').doc(id), doc, 'history bookings');
    if (accepted) {
      const chat = db.collection('chats').doc('chat_' + id);
      const t0 = doc.acceptedAt.toMillis() + 15 * 60 * 1000;
      put(chat, { bookingId: id, participantIds: [c.uid, p.uid], customerId: c.uid, providerId: p.uid,
        createdAt: doc.acceptedAt, lastMessageAt: Timestamp.fromMillis(t0 + (CHAT.length - 1) * 7 * 60 * 1000) }, 'history chats');
      CHAT.forEach(([who, text], k) => {
        const sender = who === 'c' ? c.uid : p.uid;
        put(chat.collection('messages').doc('m' + k), { chatId: chat.id, senderId: sender, type: 'text', text, mediaUrl: null,
          readBy: [c.uid, p.uid], createdAt: Timestamp.fromMillis(t0 + k * 7 * 60 * 1000) }, 'history messages');
      });
    }
    return { doc, svc };
  };

  const review = (bookingId, b, byClient, rating, k) => {
    const reviewer = byClient ? b.doc.customerId : b.doc.providerId;
    const texts = (byClient ? CLIENT_REVIEWS : PROVIDER_REVIEWS)[rating];
    put(db.collection('reviews').doc(`${bookingId}_${reviewer}`), {
      bookingId, reviewerId: reviewer, revieweeId: byClient ? b.doc.providerId : b.doc.customerId,
      reviewerRole: byClient ? 'client' : 'provider', rating, comment: pick(texts, k),
      categoryId: b.svc.categoryId, hidden: false,
      createdAt: Timestamp.fromMillis(b.doc.doneAt.toMillis() + (byClient ? 5 : 9) * HOUR),
    }, 'history reviews');
  };

  const note = (uid, audience, type, title, body, bookingId, read, when) => {
    put(db.collection('notifications').doc(uid).collection('items').doc('h26_n_' + bookingId + '_' + audience), {
      type, title, body, bookingId, chatId: null, audience, senderId: null, senderName: null, read, createdAt: Timestamp.fromMillis(when),
    }, 'history notifications');
  };

  for (const [i, c] of seeds.entries()) {
    // Eight past bookings as a client, spread over the year, with seven different providers.
    for (let m = 0; m < 8; m++) {
      const p = seeds[(i + 1 + ((m * 5) % (n - 1))) % n];
      const slot = START_2026 + (12 + m * 41 + ((i * 3) % 20)) * DAY + (8 + ((i + m) % 10)) * HOUR;
      const id = `h26_${c.uid}_${m}`;
      const kind = (i + m) % 10;
      const rating = (i + m) % 11 === 0 ? 2 : 3 + ((i * 7 + m) % 3);
      if (kind <= 6) {
        const b = book(id, i + m, c, p, slot, 'done', { startedAt: Timestamp.fromMillis(slot), doneAt: Timestamp.fromMillis(slot + 3 * HOUR) });
        if (b) {
          if ((i + m) % 4 !== 3) review(id, b, true, rating, i + m);
          if ((i + m) % 3 !== 2) review(id, b, false, 3 + ((i + 2 * m) % 3), i + m);
        }
      } else if (kind === 7) {
        book(id, i + m, c, p, slot, 'cancelled', { beforeAccept: true, cancelledBy: 'client', cancelReason: 'Je ne suis plus disponible ce jour-là.', cancelledAt: Timestamp.fromMillis(slot - 2 * DAY) });
      } else if (kind === 8) {
        book(id, i + m, c, p, slot, 'rejected', { rejectReason: 'Je suis déjà pris sur ce créneau.', rejectedAt: Timestamp.fromMillis(slot - 2 * DAY) });
      } else {
        book(id, i + m, c, p, slot, 'cancelled', { cancelledBy: 'provider', cancelReason: 'Empêchement de dernière minute, désolé.', cancelledAt: Timestamp.fromMillis(slot - DAY) });
      }
    }

    // What is going on now, so each account has something to do in both modes.
    const p1 = seeds[(i + 1) % n];
    const p2 = seeds[(i + 2) % n];
    const day = (d, h) => { const x = new Date(now + d * DAY); x.setUTCHours(h, 0, 0, 0); return x.getTime(); };
    const recent = `h26_${c.uid}_recent`;
    if (book(recent, i, c, p2, now - 3 * DAY - 4 * HOUR, 'done', { startedAt: Timestamp.fromMillis(now - 3 * DAY - 4 * HOUR), doneAt: Timestamp.fromMillis(now - 3 * DAY) })) {
      note(c.uid, 'client', 'booking_done', 'Prestation terminée', `Laissez un avis à ${first(p2)}.`, recent, false, now - 3 * DAY);
    }
    const req = `h26_${c.uid}_req`;
    if (book(req, i, c, p1, day(1 + (i % 5), 9 + (i % 8)), 'requested')) {
      note(p1.uid, 'provider', 'booking_requested', 'Nouvelle demande', `${first(c)} vous a envoyé une demande.`, req, false, now - (i + 1) * 20 * 60 * 1000);
    }
    const acc = `h26_${c.uid}_acc`;
    if (book(acc, i, c, p2, day(2 + (i % 4), 14), 'accepted')) {
      note(c.uid, 'client', 'booking_accepted', 'Demande acceptée', `${first(p2)} a accepté votre demande.`, acc, i % 2 === 0, now - (i + 2) * 30 * 60 * 1000);
    }
    if (i % 3 === 0) {
      const prog = `h26_${c.uid}_prog`;
      book(prog, i, c, p1, now - 2 * HOUR, 'in_progress', { startedAt: Timestamp.fromMillis(now - 90 * 60 * 1000) });
    }
  }
  if (!DRY) await writer.close();
}

// Older seeds predate the MVP catalogue and the booking contract: listings in hidden categories,
// bookings on another provider's listing, accepted ones without a chat, reviews filed under the wrong category.
async function alignToMvp() {
  const MVP = Object.keys(CATALOGUE);
  const services = (await db.collection('services').get()).docs;
  const catOf = new Map(services.map((d) => [d.id, d.get('categoryId')]));
  const byProvider = {};
  for (const d of services) (byProvider[d.get('providerId')] ??= []).push(d);
  let k = 0;
  for (const docs of Object.values(byProvider)) {
    const used = new Set(docs.map((d) => d.get('categoryId')).filter((c) => MVP.includes(c)));
    for (const d of docs) {
      if (MVP.includes(d.get('categoryId'))) continue;
      const cat = MVP.find((c) => !used.has(c)) ?? pick(MVP, k);
      const c = pick(CATALOGUE[cat], k++);
      used.add(cat);
      catOf.set(d.id, cat);
      bump('services moved to MVP');
      if (!DRY) await d.ref.update({ categoryId: cat, title: c.title, description: c.desc, priceType: c.type, price: c.price, photos: [c.photo], updatedAt: FieldValue.serverTimestamp() });
    }
  }
  const mine = {};
  for (const d of services) if (MVP.includes(catOf.get(d.id)) && d.get('published') !== false) (mine[d.get('providerId')] ??= []).push(d.id);

  const chats = new Set((await db.collection('chats').select().get()).docs.map((d) => d.id));
  const writer = db.bulkWriter();
  const serviceOfBooking = new Map();
  const bookings = new Map();
  let i = 0;
  for (const b of (await db.collection('bookings').get()).docs) {
    const x = b.data();
    const patch = {};
    const own = mine[x.providerId] || [];
    i++;
    if (own.length && !own.includes(x.serviceId)) patch.serviceId = pick(own, i);
    const created = x.createdAt.toMillis();
    const slot = x.scheduledAt ? x.scheduledAt.toMillis() : created + 2 * DAY;
    const answered = Timestamp.fromMillis(created + Math.max(0, Math.min(2 * HOUR, (slot - created) / 2)));
    const place = pick(PLACES, i);
    if (!x.addressSnapshot) patch.addressSnapshot = { address: `Villa ${10 + (i % 90)}, ${place[0]}`, lat: place[1], lng: place[2] };
    if (!x.requestMessage) patch.requestMessage = pick(REQUESTS, i);
    if (x.schedule === undefined) patch.schedule = null;
    if (x.reminded24h === undefined) patch.reminded24h = slot < now + DAY;
    if (x.reminded1h === undefined) patch.reminded1h = slot < now + HOUR;
    const live = ['accepted', 'in_progress', 'done'].includes(x.status);
    if (live && !x.acceptedAt) patch.acceptedAt = answered;
    if (['in_progress', 'done'].includes(x.status) && !x.startedAt) patch.startedAt = Timestamp.fromMillis(slot);
    if (x.status === 'done' && !x.doneAt) patch.doneAt = Timestamp.fromMillis(slot + 3 * HOUR);
    if (x.status === 'rejected' && !x.rejectedAt) patch.rejectedAt = answered;
    if (x.status === 'cancelled' && !x.cancelledBy) Object.assign(patch, { cancelledBy: 'client', cancelReason: 'Je ne suis plus disponible ce jour-là.' });
    if (x.status === 'cancelled' && !x.cancelledAt) patch.cancelledAt = answered;
    if (live && !(x.chatId && chats.has(x.chatId))) {
      const chat = db.collection('chats').doc('chat_' + b.id);
      const accepted = (patch.acceptedAt || x.acceptedAt).toMillis();
      const t0 = accepted + 15 * 60 * 1000;
      patch.chatId = chat.id;
      bump('chats added');
      if (!DRY) {
        writer.set(chat, { bookingId: b.id, participantIds: [x.customerId, x.providerId], customerId: x.customerId, providerId: x.providerId,
          createdAt: Timestamp.fromMillis(accepted), lastMessageAt: Timestamp.fromMillis(t0 + (CHAT.length - 1) * 7 * 60 * 1000) });
        CHAT.forEach(([who, text], m) => writer.set(chat.collection('messages').doc('m' + m), {
          chatId: chat.id, senderId: who === 'c' ? x.customerId : x.providerId, type: 'text', text, mediaUrl: null,
          readBy: [x.customerId, x.providerId], createdAt: Timestamp.fromMillis(t0 + m * 7 * 60 * 1000) }));
      }
    }
    serviceOfBooking.set(b.id, patch.serviceId || x.serviceId);
    bookings.set(b.id, x);
    if (Object.keys(patch).length) { bump('bookings repaired'); if (!DRY) writer.update(b.ref, patch); }
  }

  for (const r of (await db.collection('reviews').get()).docs) {
    const x = r.data();
    const b = bookings.get(x.bookingId);
    if (!b) continue;
    const patch = {};
    const cat = catOf.get(serviceOfBooking.get(x.bookingId));
    if (cat && x.categoryId !== cat) patch.categoryId = cat;
    if (!x.reviewerRole) patch.reviewerRole = x.reviewerId === b.customerId ? 'client' : 'provider';
    if (Object.keys(patch).length) { bump('reviews repaired'); if (!DRY) writer.update(r.ref, patch); }
  }
  if (!DRY) await writer.close();
}

// Provider aggregates rebuilt from the reviews, with the server's own rule.
async function recomputeRatings() {
  const bookings = new Map((await db.collection('bookings').get()).docs.map((d) => [d.id, d.data()]));
  const sums = {};
  const writer = db.bulkWriter();
  for (const r of (await db.collection('reviews').get()).docs) {
    const x = r.data();
    const b = bookings.get(x.bookingId);
    const counted = !!b && !!x.reviewerId && b.customerId !== b.providerId && x.hidden !== true
      && x.reviewerId === b.customerId && Number.isInteger(x.rating) && x.rating >= 1 && x.rating <= 5;
    if (counted) {
      const s = (sums[b.providerId] ??= { ratingSum: 0, ratingCount: 0 });
      s.ratingSum += x.rating; s.ratingCount += 1;
    }
    if (!DRY) writer.set(db.collection('rating_events').doc(r.id), { counted, updatedAt: FieldValue.serverTimestamp() });
  }
  for (const [uid, s] of Object.entries(sums)) {
    bump('ratings');
    if (!DRY) writer.set(db.collection('provider_ratings').doc(uid), { ...s, updatedAt: FieldValue.serverTimestamp() });
  }
  if (!DRY) await writer.close();
}

async function main() {
  console.log(DRY ? 'Dry run, nothing is written.' : 'Writing to ' + projectId + '.');
  await renameSeeds();
  await setPasswords();

  const sophie = await uidOf('sophie.martin@outalma.test');
  const mamadou = await uidOf('mamadou.diallo@outalma.test');
  const marie = await uidOf('marie.leclerc@outalma.test');
  const ahmed = await uidOf('ahmed.sow@outalma.test');
  const pierre = await uidOf('pierre.dubois@outalma.test');
  const fatou = await uidOf('fatou.ndiaye@outalma.test');
  const names = { [sophie]: 'Sophie', [mamadou]: 'Mamadou', [marie]: 'Marie', [ahmed]: 'Ahmed', [pierre]: 'Pierre', [fatou]: 'Fatou' };

  if (!DRY) {
    await db.collection('users').doc(sophie).set({ activeMode: 'client' }, { merge: true });
    await db.collection('users').doc(mamadou).set({ activeMode: 'client' }, { merge: true });
    for (const uid of [marie, ahmed, pierre, fatou]) {
      await db.collection('users').doc(uid).set({ activeMode: 'provider' }, { merge: true });
    }
  }
  const profiles = {
    [ahmed]: { bio: 'Cuisinier à domicile à Dakar depuis 10 ans, je repasse aussi le linge de la maison.', serviceArea: 'Dakar' },
    [pierre]: { bio: 'Ménage et garde d\'enfants à Dakar, 12 ans d\'expérience, disponible tôt le matin.', serviceArea: 'Dakar' },
  };
  for (const [uid, p] of Object.entries(profiles)) {
    const ref = db.collection('providers').doc(uid);
    const snap = await ref.get();
    if (snap.exists && snap.get('bio') && snap.get('bio') !== p.bio && /jardin|plomb|peint|lectri/i.test(snap.get('bio'))) {
      bump('provider bios');
      if (!DRY) await ref.update({ bio: p.bio });
    }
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
    const ref = db.collection('services').doc(id);
    if (!(await createOnce(ref, {
      ...data, published: true, extraTasks: [], pricingSchema: 2,
      createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
    }, 'services'))) await syncFields(ref, data, ['categoryId', 'title', 'description', 'priceType', 'price', 'photos'], 'scenario texts');
  }

  const serviceOf = async (uid, fallback) => {
    const s = await db.collection('services').where('providerId', '==', uid).limit(1).get();
    if (!s.empty) return { id: s.docs[0].id, categoryId: s.docs[0].get('categoryId') };
    return fallback;
  };
  const svc = {
    [marie]: await serviceOf(marie),
    [fatou]: await serviceOf(fatou),
    [ahmed]: { id: 't26_svc_ahmed_jardin', categoryId: 'cuisine' },
    [pierre]: { id: 't26_svc_pierre_plomberie', categoryId: 'menage' },
  };
  for (const uid of [marie, fatou]) if (!svc[uid]) throw new Error('No service for ' + names[uid]);

  // One booking in every state for the six test accounts, around today.
  const bookings = [
    { id: 't26_req_1', c: sophie, p: marie, status: 'requested', when: at(2, 10), addr: 'sacreCoeur', msg: 'Bonjour, ménage complet d\'un F3 avant l\'arrivée de ma famille.' },
    { id: 't26_req_2', c: mamadou, p: marie, status: 'requested', when: at(3, 15), addr: 'mermoz', msg: 'Pouvez-vous garder mes deux enfants de 15h à 19h ?' },
    { id: 't26_req_3', c: sophie, p: ahmed, status: 'requested', when: at(1, 9), addr: 'almadies', msg: 'Repas pour douze personnes samedi midi, thiéboudienne et bissap.' },
    { id: 't26_req_4', c: mamadou, p: fatou, status: 'requested', when: at(4, 11), addr: 'ouakam', msg: 'Repassage d\'une semaine de linge pour quatre personnes.' },
    { id: 't26_acc_now', c: sophie, p: marie, status: 'accepted', when: Timestamp.fromMillis(Math.ceil((now + HOUR / 2) / HOUR) * HOUR), addr: 'sacreCoeur', msg: 'Ménage de la cuisine et des sanitaires.', chat: true },
    { id: 't26_acc_later', c: mamadou, p: pierre, status: 'accepted', when: at(2, 9), addr: 'plateau', msg: 'Ménage complet avant un déménagement, trois pièces.', chat: true },
    { id: 't26_prog_1', c: sophie, p: fatou, status: 'in_progress', when: ago(2 * HOUR), startedAt: ago(90 * 60 * 1000), addr: 'sacreCoeur', msg: 'Repassage et rangement du linge.', chat: true },
    { id: 't26_prog_2', c: mamadou, p: marie, status: 'in_progress', when: ago(3 * HOUR), startedAt: ago(3 * HOUR), addr: 'mermoz', msg: 'Garde des enfants pour l\'après-midi.', chat: true },
    { id: 't26_done_fresh_1', c: sophie, p: marie, status: 'done', when: ago(DAY + 4 * HOUR), doneAt: ago(DAY), addr: 'sacreCoeur', msg: 'Grand ménage du salon.', chat: true },
    { id: 't26_done_fresh_2', c: mamadou, p: ahmed, status: 'done', when: ago(2 * DAY + 5 * HOUR), doneAt: ago(2 * DAY), addr: 'almadies', msg: 'Cuisine de la semaine pour quatre personnes.', chat: true },
    { id: 't26_done_1', c: sophie, p: pierre, status: 'done', when: fixed('2026-11-20T10:00:00Z'), doneAt: fixed('2026-11-20T13:00:00Z'), addr: 'sacreCoeur', msg: 'Grand ménage de fin d\'année, vitres comprises.', chat: true,
      reviews: [[5, 'Pierre a été rapide et méticuleux, l\'appartement brille. Je recommande.'], [5, 'Cliente très accueillante, accès facile, paiement sans souci.']] },
    { id: 't26_done_2', c: mamadou, p: fatou, status: 'done', when: fixed('2026-11-10T09:00:00Z'), doneAt: fixed('2026-11-10T12:00:00Z'), addr: 'ouakam', msg: 'Ménage et repassage.', chat: true,
      reviews: [[4, 'Travail soigné, un peu de retard à l\'arrivée.'], [5, 'Très bon contact, consignes claires.']] },
    { id: 't26_done_3', c: sophie, p: ahmed, status: 'done', when: fixed('2026-10-15T08:00:00Z'), doneAt: fixed('2026-10-15T12:00:00Z'), addr: 'almadies', msg: 'Repas du baptême de ma nièce, trente personnes.', chat: true,
      reviews: [[5, 'Repas délicieux, tous les invités ont adoré. Ahmed est très organisé.']] },
    { id: 't26_rej_1', c: mamadou, p: pierre, status: 'rejected', when: at(5, 16), addr: 'plateau', msg: 'Garde de nuit de mon fils pendant une semaine.', rejectReason: 'Je ne fais pas de garde de nuit, désolé.' },
    { id: 't26_can_1', c: sophie, p: fatou, status: 'cancelled', when: at(6, 10), addr: 'sacreCoeur', msg: 'Ménage hebdomadaire.', chat: true, cancelledBy: 'client', cancelReason: 'Je serai en déplacement cette semaine.' },
    { id: 't26_exp_1', c: mamadou, p: ahmed, status: 'cancelled', when: ago(3 * DAY), addr: 'mermoz', msg: 'Repassage du linge en rentrant de vacances.', cancelledBy: 'system', cancelReason: 'expired' },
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
    if (!(await createOnce(ref, doc, 'bookings'))) await syncFields(ref, doc, ['serviceId', 'requestMessage', 'rejectReason'], 'scenario texts');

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
      if ((await reviewRef.get()).exists) { await syncFields(reviewRef, review, ['comment', 'categoryId'], 'scenario texts'); continue; }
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
    [ahmed, 'provider', 'booking_requested', 'Nouvelle demande', 'Sophie demande un repas pour samedi.', 't26_req_3', false],
    [fatou, 'provider', 'booking_requested', 'Nouvelle demande', 'Mamadou demande du repassage.', 't26_req_4', false],
    [sophie, 'client', 'booking_accepted', 'Demande acceptée', 'Marie a accepté votre demande de ménage.', 't26_acc_now', false],
    [mamadou, 'client', 'booking_accepted', 'Demande acceptée', 'Pierre a accepté votre demande.', 't26_acc_later', true],
    [sophie, 'client', 'booking_in_progress', 'Prestation commencée', 'Fatou a commencé la prestation.', 't26_prog_1', false],
    [sophie, 'client', 'booking_done', 'Prestation terminée', 'Laissez un avis à Marie.', 't26_done_fresh_1', false],
    [mamadou, 'client', 'booking_rejected', 'Demande refusée', 'Pierre ne peut pas assurer cette prestation.', 't26_rej_1', true],
    [pierre, 'provider', 'review_received', 'Nouvel avis', 'Sophie vous a laissé 5 étoiles.', 't26_done_1', true],
  ];
  for (const [i, [uid, audience, type, title, body, bookingId, read]] of notes.entries()) {
    const nref = db.collection('notifications').doc(uid).collection('items').doc('t26_n' + i);
    const ndoc = {
      type, title, body, bookingId, chatId: null, audience, senderId: null, senderName: null, read,
      createdAt: Timestamp.fromMillis(now - (notes.length - i) * 20 * 60 * 1000),
    };
    if (!(await createOnce(nref, ndoc, 'notifications'))) await syncFields(nref, ndoc, ['body'], 'scenario texts');
  }

  await history();
  await alignToMvp();
  await recomputeRatings();

  console.log(counts);
  console.log('Seed accounts: ' + DEFAULT_PASSWORD + ' (admin@ and moderateur@ have their own, see TEST_PASSWORDS).');
}

main().then(() => process.exit(0)).catch((e) => { console.error(e); process.exit(1); });

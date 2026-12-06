/**
 * Fills the local Firebase emulators with a large, varied, reproducible data set.
 * Emulators only: refuses to run unless the emulator hosts are set and the
 * project is demo-outalma. See docs/local-emulators.md for the accounts.
 *
 * Usage, emulators running: node scripts/emulators/seed.js
 */
const path = require('path');

const PROJECT = 'demo-outalma';
const HOST = process.env.OUTALMA_EMULATOR_HOST || '127.0.0.1';
process.env.FIRESTORE_EMULATOR_HOST = `${HOST}:8080`;
process.env.FIREBASE_AUTH_EMULATOR_HOST = `${HOST}:9099`;
process.env.GCLOUD_PROJECT = PROJECT;

const admin = require(path.join(__dirname, '../../functions/node_modules/firebase-admin'));

admin.initializeApp({ projectId: PROJECT });
const db = admin.firestore();
const auth = admin.auth();
const { Timestamp } = admin.firestore;

const PASSWORD = 'Outalma2026!';
const NOW = Date.now();
const DAY = 24 * 3600 * 1000;
const HOUR = 3600 * 1000;

// Deterministic generator so every reseed gives the same data.
let seed = 20261206;
function rand() {
  seed |= 0;
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const pick = (arr) => arr[Math.floor(rand() * arr.length)];
const int = (min, max) => min + Math.floor(rand() * (max - min + 1));
const chance = (p) => rand() < p;
const ts = (ms) => Timestamp.fromMillis(Math.round(ms));
const roundHour = (ms) => Math.floor(ms / HOUR) * HOUR;

// ---------------------------------------------------------------------------
// Reference data
// ---------------------------------------------------------------------------

const CITIES = {
  SN: [
    { label: 'Dakar Plateau', lat: 14.6708, lng: -17.4381 },
    { label: 'Almadies', lat: 14.7453, lng: -17.5136 },
    { label: 'Médina', lat: 14.6822, lng: -17.4467 },
    { label: 'Parcelles Assainies', lat: 14.7636, lng: -17.4378 },
    { label: 'Pikine', lat: 14.7547, lng: -17.3964 },
    { label: 'Rufisque', lat: 14.7167, lng: -17.2667 },
    { label: 'Thiès', lat: 14.791, lng: -16.9256 },
    { label: 'Saint-Louis', lat: 16.0179, lng: -16.4896 },
    { label: 'Mbour', lat: 14.4167, lng: -16.9667 },
    { label: 'Saly', lat: 14.4486, lng: -17.0172 },
  ],
  FR: [
    { label: 'Paris 11e', lat: 48.8584, lng: 2.3808 },
    { label: 'Paris 15e', lat: 48.8412, lng: 2.3003 },
    { label: 'Boulogne-Billancourt', lat: 48.8397, lng: 2.2399 },
    { label: 'Saint-Denis', lat: 48.9362, lng: 2.3574 },
    { label: 'Créteil', lat: 48.7904, lng: 2.4556 },
    { label: 'Évry-Courcouronnes', lat: 48.6244, lng: 2.4263 },
    { label: 'Lyon 3e', lat: 45.764, lng: 4.8357 },
    { label: 'Marseille 8e', lat: 43.2965, lng: 5.3698 },
  ],
};

const STREETS = {
  SN: ['Rue 10 x Avenue Bourguiba', 'Cité Keur Gorgui, villa 24', 'Route de Ngor, immeuble Fall', 'Sacré-Coeur 3, villa 9211', 'HLM Grand Yoff, villa 45', 'Avenue Lamine Guèye, 3e étage', 'Quartier Escale, rue Blaise Diagne'],
  FR: ['12 rue Oberkampf', '48 avenue Émile Zola', '7 rue de Paris', '3 allée des Tilleuls', '21 boulevard Voltaire', '5 place de la République', '102 rue de la Convention'],
};

const PHOTOS = {
  menage: ['https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=900&q=80', 'https://images.unsplash.com/photo-1527515545081-5db817172677?w=900&q=80', 'https://images.unsplash.com/photo-1563453392212-326f5e854473?w=900&q=80'],
  plomberie: ['https://images.unsplash.com/photo-1585771724684-38269d6639fd?w=900&q=80', 'https://images.unsplash.com/photo-1504328345606-18bbc8c9d7d1?w=900&q=80', 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=900&q=80'],
  jardinage: ['https://images.unsplash.com/photo-1416879595882-3373a0480b5b?w=900&q=80', 'https://images.unsplash.com/photo-1523348837708-15d4a09cfac2?w=900&q=80'],
  electricite: ['https://images.unsplash.com/photo-1621905251918-48416bd8575a?w=900&q=80', 'https://images.unsplash.com/photo-1581244277943-fe4a9c777189?w=900&q=80', 'https://images.unsplash.com/photo-1572981779307-38b8cabb2407?w=900&q=80'],
  peinture: ['https://images.unsplash.com/photo-1562259929-b4e1fd3aef09?w=900&q=80', 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?w=900&q=80'],
  bricolage: ['https://images.unsplash.com/photo-1504148455328-c376907d081c?w=900&q=80', 'https://images.unsplash.com/photo-1581783898377-1c85bf937427?w=900&q=80'],
  gardeEnfants: ['https://images.unsplash.com/photo-1503454537195-1dcabb73ffb9?w=900&q=80', 'https://images.unsplash.com/photo-1516627145497-ae6968895b74?w=900&q=80'],
  cuisine: ['https://images.unsplash.com/photo-1556910103-1c02745aae4d?w=900&q=80', 'https://images.unsplash.com/photo-1495521821757-a1efb6729352?w=900&q=80'],
  repassage: ['https://images.unsplash.com/photo-1489274495757-95c7c837b101?w=900&q=80'],
};

const PERSON_PHOTOS = {
  male: ['https://randomuser.me/api/portraits/men/32.jpg', 'https://randomuser.me/api/portraits/men/65.jpg', 'https://randomuser.me/api/portraits/men/12.jpg', 'https://randomuser.me/api/portraits/men/78.jpg', 'https://randomuser.me/api/portraits/men/41.jpg'],
  female: ['https://randomuser.me/api/portraits/women/44.jpg', 'https://randomuser.me/api/portraits/women/28.jpg', 'https://randomuser.me/api/portraits/women/55.jpg', 'https://randomuser.me/api/portraits/women/17.jpg', 'https://randomuser.me/api/portraits/women/62.jpg'],
};

const AVATARS = ['human_afro1', 'human_bantu1', 'human_bun1', 'human_buns1', 'human_cornrows1', 'human_curly1', 'human_dreads1', 'human_hijab1', 'human_long1', 'human_longafro', 'human_medium1', 'human_short1', 'human_turban1', 'human_twists1', 'human_shaved1', 'human_graybun', 'animal_round1', 'animal_peak1'];

// Bounded categories follow config/pricing; the others keep a free price.
const PRICING = {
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

const CATALOGUE = {
  menage: [
    ['Ménage complet appartement', 'Sols, sanitaires, cuisine et poussières. Je viens avec mes produits si besoin.'],
    ['Grand nettoyage de fin de bail', 'Remise en état complète avant état des lieux : vitres, placards, électroménager.'],
    ['Aide ménagère hebdomadaire', 'Passage chaque semaine, même jour, même personne. Repassage possible en option.'],
    ['Nettoyage de bureaux', 'Entretien de petits bureaux et commerces, tôt le matin ou après la fermeture.'],
  ],
  cuisine: [
    ['Cuisinière à domicile, plats sénégalais', 'Thiéboudienne, yassa, mafé, soupou kandja. Courses possibles sur demande.'],
    ['Préparation de repas de la semaine', 'Je cuisine pour toute la semaine en une demi-journée, en barquettes étiquetées.'],
    ['Chef pour événements familiaux', 'Baptêmes, anniversaires, Tabaski : menus pour 10 à 80 personnes.'],
  ],
  gardeEnfants: [
    ["Garde d'enfants après l'école", 'Sortie d’école, goûter, devoirs et bain. Expérience de 6 ans.'],
    ['Nounou à temps plein', 'Garde de bébés et jeunes enfants, du lundi au vendredi.'],
    ['Baby-sitting en soirée', 'Disponible le soir et le week-end, à partir de 18 h.'],
  ],
  repassage: [
    ['Repassage et pliage du linge', 'Chemises, draps, boubous : je récupère et je rapporte sous 48 h.'],
    ['Repassage à domicile', 'Je viens chez vous avec ma table et mon fer vapeur.'],
  ],
  plomberie: [
    ['Réparation de fuites et robinetterie', 'Fuites, joints, mitigeurs, chasses d’eau. Devis gratuit, intervention rapide.'],
    ['Installation de chauffe-eau', 'Pose et raccordement de chauffe-eau électrique ou solaire, mise en service.'],
    ['Débouchage canalisations', 'Évier, douche, WC : débouchage mécanique sans produit agressif.'],
  ],
  jardinage: [
    ['Tonte de pelouse et entretien', 'Tonte, bordures, ramassage. Matériel professionnel fourni.'],
    ['Taille de haies et arbustes', 'Taille soignée et évacuation des déchets verts incluse.'],
    ['Création de potager', 'Aménagement d’un potager en carrés, conseils de plantation selon la saison.'],
  ],
  electricite: [
    ['Dépannage électrique', 'Panne, disjoncteur, prises et interrupteurs. Intervention le jour même.'],
    ['Installation de climatisation', 'Pose de split, raccordement et mise en service. Entretien annuel possible.'],
    ['Mise aux normes du tableau électrique', 'Diagnostic, remplacement du tableau et attestation.'],
  ],
  peinture: [
    ['Peinture intérieure', 'Murs et plafonds, préparation des supports, finitions soignées.'],
    ['Ravalement de façade', 'Nettoyage haute pression, rebouchage et peinture extérieure.'],
  ],
  bricolage: [
    ['Montage de meubles', 'Montage de meubles en kit, fixation murale, étagères.'],
    ['Petits travaux de bricolage', 'Fixations, tringles, joints silicone, petites réparations.'],
    ['Pose de carrelage', 'Sol et faïence murale, découpes précises, joints.'],
  ],
};

const EXTRA_TASKS = ['menage', 'cuisine', 'gardeEnfants', 'repassage'];

const FIRST = {
  SN: { male: ['Moussa', 'Ibrahima', 'Cheikh', 'Mamadou', 'Ousmane', 'Abdoulaye', 'Pape', 'Babacar', 'Modou', 'Serigne'], female: ['Awa', 'Fatou', 'Aminata', 'Mariama', 'Khady', 'Ndeye', 'Coumba', 'Astou', 'Bineta', 'Seynabou'] },
  FR: { male: ['Julien', 'Thomas', 'Karim', 'Nicolas', 'Antoine', 'Yanis', 'Hugo', 'Mehdi'], female: ['Camille', 'Léa', 'Sarah', 'Inès', 'Chloé', 'Manon', 'Nadia', 'Émilie'] },
};
const LAST = {
  SN: ['Diop', 'Ndiaye', 'Fall', 'Sow', 'Ba', 'Gueye', 'Faye', 'Sarr', 'Mbaye', 'Cissé', 'Diallo', 'Kane', 'Thiam', 'Seck'],
  FR: ['Bernard', 'Moreau', 'Petit', 'Lefebvre', 'Garcia', 'Benali', 'Roux', 'Fontaine', 'Mercier', 'Traoré'],
};

const REQUEST_MESSAGES = [
  'Bonjour, êtes-vous disponible à cette date ? Merci.',
  "Bonjour, j'aurais besoin de vous pour environ 3 heures. Le portail est vert, sonnez au 2e.",
  'Bonsoir, c’est urgent, pouvez-vous passer rapidement ?',
  'Bonjour ! Un ami m’a recommandé vos services. Est-ce possible ce créneau ?',
  'Salut, c’est pour un appartement de 70 m² avec deux salles de bain.',
  'Bonjour, il y a un chien à la maison mais il est gentil.',
  'Bonjour, pouvez-vous apporter votre matériel ? Je n’ai rien sur place.',
  'Bonjour, je préfère être appelée avant votre arrivée.',
  'Bonjour, est-ce que le tarif inclut le déplacement jusqu’à chez moi ?',
  "Bonjour, voici ma demande. Je reste flexible sur l'heure si besoin, dites-moi ce qui vous arrange le mieux dans la journée, je peux aussi décaler au lendemain matin.",
];

const CHAT_LINES = {
  client: ['Bonjour, merci d’avoir accepté !', 'Vous arrivez vers quelle heure ?', 'Parfait, je serai là.', 'Le code du portail est 4521.', 'Pouvez-vous apporter une échelle ?', 'Super, merci beaucoup 🙏', 'Je suis un peu en retard, 10 minutes.', 'C’est au 3e étage, porte de gauche.', 'Très bon travail, merci encore !', 'Est-ce que vous pouvez revenir la semaine prochaine ?', 'D’accord, à demain alors.', 'Je vous envoie la localisation.'],
  provider: ['Bonjour, avec plaisir !', 'Je serai là vers 9 h.', 'Bien noté.', 'Je suis en route.', 'Je suis devant chez vous.', 'C’est terminé, tout est propre.', 'Oui pas de souci, j’apporte tout.', 'Merci à vous, bonne journée !', 'Il faudra peut-être changer la pièce, je vous dirai sur place.', 'Je vous confirme pour demain matin.', 'Le travail prendra environ 2 heures.', 'Avec plaisir, n’hésitez pas à laisser un avis.'],
};

const REVIEW_COMMENTS = {
  5: ['Excellent travail, très professionnel. Je recommande !', 'Ponctuelle, efficace et très agréable.', 'Parfait du début à la fin.', 'Rien à redire, je referai appel à lui.', 'Travail impeccable et prix honnête.'],
  4: ['Très bien, juste un peu de retard.', 'Bon travail dans l’ensemble.', 'Sérieux et soigné, communication à améliorer.', 'Bien, je recommande.'],
  3: ['Correct sans plus.', 'Le travail est fait mais il a fallu repasser derrière.', 'Moyen, retard de 45 minutes.'],
  2: ['Déçue, le résultat n’est pas à la hauteur.', 'Travail bâclé sur certains points.'],
  1: ['Ne s’est jamais présenté à l’heure, très mauvaise expérience.', 'À éviter.'],
};
const CLIENT_REVIEW_COMMENTS = ['Client très accueillant, je recommande.', 'Instructions claires, paiement rapide.', 'Personne agréable et ponctuelle.', 'Adresse difficile à trouver mais client sympathique.', 'Parfait, merci pour la confiance.'];

const CANCEL_REASONS = ['Je ne suis plus disponible à cette date.', 'J’ai trouvé une autre solution.', 'Imprévu familial, désolé.', 'Le client ne répond plus.', 'Le prix ne correspond pas finalement.'];

// ---------------------------------------------------------------------------
// Emulator helpers
// ---------------------------------------------------------------------------

async function emulatorCall(method, url) {
  const res = await fetch(url, { method, headers: { Authorization: 'Bearer owner' } });
  if (!res.ok) throw new Error(`${method} ${url} -> HTTP ${res.status}`);
}

async function wipe() {
  await emulatorCall('DELETE', `http://${HOST}:8080/emulator/v1/projects/${PROJECT}/databases/(default)/documents`);
  await emulatorCall('DELETE', `http://${HOST}:9099/emulator/v1/projects/${PROJECT}/accounts`);
}

async function setTriggers(enabled) {
  const action = enabled ? 'enableBackgroundTriggers' : 'disableBackgroundTriggers';
  try {
    await emulatorCall('PUT', `http://${HOST}:4400/functions/${action}`);
  } catch (e) {
    console.warn(`  ! could not ${action} (${e.message}); is the functions emulator running?`);
  }
}

class Writer {
  constructor() {
    this.batch = db.batch();
    this.count = 0;
    this.total = 0;
  }
  async set(ref, data) {
    this.batch.set(ref, data);
    this.count++;
    this.total++;
    if (this.count >= 400) await this.flush();
  }
  async flush() {
    if (this.count === 0) return;
    await this.batch.commit();
    this.batch = db.batch();
    this.count = 0;
  }
}

// ---------------------------------------------------------------------------
// People
// ---------------------------------------------------------------------------

const KEY_ACCOUNTS = [
  { key: 'client', email: 'client@outalma.test', name: 'Awa Diop', country: 'SN', gender: 'female', phone: '+221770000001', mode: 'client', image: 'avatar' },
  { key: 'prestataire', email: 'prestataire@outalma.test', name: 'Moussa Ndiaye', country: 'SN', gender: 'male', phone: '+221770000002', mode: 'provider', image: 'photo', provider: { verified: 'verified' } },
  { key: 'clientFr', email: 'client.fr@outalma.test', name: 'Camille Bernard', country: 'FR', gender: 'female', phone: '+33600000003', mode: 'client', image: 'photo' },
  { key: 'prestataireFr', email: 'prestataire.fr@outalma.test', name: 'Julien Moreau', country: 'FR', gender: 'male', phone: '+33600000004', mode: 'provider', image: 'avatar', provider: { verified: 'pending' } },
  { key: 'nouveau', email: 'nouveau@outalma.test', name: 'Nouvel Utilisateur', country: 'SN', gender: null, phone: null, mode: 'client', image: 'none', legacy: true },
  { key: 'suspendu', email: 'suspendu@outalma.test', name: 'Ousmane Sarr', country: 'SN', gender: 'male', phone: '+221770000006', mode: 'provider', image: 'none', provider: { suspended: true } },
  { key: 'pause', email: 'pause@outalma.test', name: 'Khady Faye', country: 'SN', gender: 'female', phone: '+221770000007', mode: 'provider', image: 'avatar', provider: { active: false, verified: 'verified' } },
  { key: 'sansService', email: 'sans.service@outalma.test', name: 'Bineta Kane', country: 'SN', gender: 'female', phone: '+221770000008', mode: 'provider', image: 'avatar', provider: { noServices: true } },
  { key: 'admin', email: 'admin@outalma.test', name: 'Admin Outalma', country: 'SN', gender: 'male', phone: null, mode: 'client', image: 'none', claims: { admin: true } },
];

function buildPeople() {
  const people = KEY_ACCOUNTS.map((a) => ({ ...a }));
  let n = 0;
  const gen = (count, role, country) => {
    for (let i = 0; i < count; i++) {
      n++;
      const gender = chance(0.5) ? 'male' : 'female';
      const first = pick(FIRST[country][gender]);
      const last = pick(LAST[country]);
      const long = n === 7;
      people.push({
        key: `${role}${n}`,
        email: `${role}${n}@outalma.test`,
        name: long ? `${first}-Marie ${last} ${pick(LAST[country])} de la Fontaine` : `${first} ${last}`,
        country,
        gender: chance(0.9) ? gender : null,
        phone: chance(0.85) ? (country === 'SN' ? `+22177${String(1000000 + n * 7919).slice(-7)}` : `+336${String(10000000 + n * 7919).slice(-8)}`) : null,
        mode: role === 'pro' ? 'provider' : 'client',
        image: pick(['photo', 'photo', 'avatar']),
        provider: role === 'pro' ? { verified: pick(['verified', 'verified', 'pending', null, null]) } : undefined,
      });
    }
  };
  gen(12, 'pro', 'SN');
  gen(6, 'pro', 'FR');
  gen(14, 'client', 'SN');
  gen(8, 'client', 'FR');
  return people;
}

async function createAuthUsers(people) {
  for (const p of people) {
    const rec = await auth.createUser({
      email: p.email,
      password: PASSWORD,
      displayName: p.name,
      emailVerified: true,
      ...(p.phone ? { phoneNumber: p.phone } : {}),
    });
    p.uid = rec.uid;
    if (p.claims) await auth.setCustomUserClaims(rec.uid, p.claims);
  }
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

async function main() {
  if (!process.env.FIRESTORE_EMULATOR_HOST || admin.app().options.projectId !== PROJECT) {
    throw new Error('Refusing to run outside the demo-outalma emulators.');
  }
  console.log('Wiping emulators...');
  await wipe();
  await setTriggers(false);

  const w = new Writer();
  const people = buildPeople();
  await createAuthUsers(people);
  const byKey = Object.fromEntries(people.map((p) => [p.key, p]));
  const providers = people.filter((p) => p.provider);
  const clients = people.filter((p) => !p.provider && !p.claims && !p.legacy);

  // Users, public profiles, provider profiles
  for (const p of people) {
    const createdAt = p.legacy ? NOW - 2 * HOUR : NOW - int(30, 240) * DAY;
    p.createdAt = createdAt;
    p.city = pick(CITIES[p.country]);
    let photoPath = null;
    let avatarId = null;
    if (p.image === 'photo') photoPath = pick(PERSON_PHOTOS[p.gender || 'female']);
    if (p.image === 'avatar') avatarId = `${pick(AVATARS)}${chance(0.6) ? `_t${int(1, 6)}` : ''}`;
    const user = {
      displayName: p.name,
      email: p.email,
      country: p.country,
      activeMode: p.mode,
      createdAt: ts(createdAt),
      ...(p.legacy ? {} : { termsAcceptedAt: ts(createdAt) }),
      ...(p.phone ? { phoneE164: p.phone } : {}),
      ...(p.gender ? { gender: p.gender } : {}),
      ...(photoPath ? { photoPath } : {}),
      ...(avatarId ? { avatarId } : {}),
    };
    await w.set(db.collection('users').doc(p.uid), user);
    await w.set(db.collection('public_profiles').doc(p.uid), {
      displayName: p.name,
      phoneVerified: Boolean(p.phone),
      country: p.country,
      ...(photoPath ? { photoPath } : {}),
      ...(avatarId ? { avatarId } : {}),
      ...(p.gender ? { gender: p.gender } : {}),
    });
    if (p.provider) {
      const start = pick([7, 8, 8, 9]);
      await w.set(db.collection('providers').doc(p.uid), {
        uid: p.uid,
        bio: pick([
          `Professionnel${p.gender === 'female' ? 'le' : ''} depuis ${int(2, 15)} ans, sérieux et ponctuel. J'interviens à ${p.city.label} et alentours.`,
          'Travail soigné, matériel fourni. Disponible en semaine et le samedi matin.',
          `Je m'appelle ${p.name.split(' ')[0]}, j'aime le travail bien fait. Devis gratuit sur simple message.`,
          null,
        ]),
        serviceArea: p.city.label,
        workingHourStart: start,
        workingHourEnd: start + pick([8, 9, 10]),
        active: p.provider.active !== false,
        suspended: Boolean(p.provider.suspended),
        createdAt: ts(p.createdAt + DAY),
      });
      if (p.provider.verified) {
        await w.set(db.collection('provider_trust').doc(p.uid), {
          identityStatus: p.provider.verified,
          updatedAt: ts(p.createdAt + 3 * DAY),
        });
      }
    }
  }

  await w.set(db.collection('config').doc('pricing'), PRICING);

  // Services
  const services = [];
  for (const p of providers) {
    if (p.provider.noServices) continue;
    const count = p.key === 'prestataire' || p.key === 'prestataireFr' ? 6 : int(2, 5);
    const cats = Object.keys(CATALOGUE);
    for (let i = 0; i < count; i++) {
      const categoryId = pick(cats);
      const [title, description] = pick(CATALOGUE[categoryId]);
      const bounded = PRICING.boundedCategories.includes(categoryId);
      let priceType;
      let price;
      let priceMax;
      let extraTasks = [];
      if (bounded) {
        priceType = pick(['hourly', 'hourly', 'daily', 'monthly']);
        const b = PRICING.modes[priceType];
        if (chance(0.4)) extraTasks = EXTRA_TASKS.filter((c) => c !== categoryId && chance(0.4)).slice(0, 3);
        const cap = Math.floor((b.max * (100 + b.extraBonusPercent * extraTasks.length)) / 100);
        const step = priceType === 'monthly' ? 5000 : 500;
        price = Math.min(cap, b.min + step * int(0, Math.floor((b.max - b.min) / step)));
        if (priceType === 'monthly') priceMax = Math.min(cap, price + step * int(1, 8));
      } else {
        priceType = pick(['fixed', 'fixed', 'hourly', 'daily']);
        price = priceType === 'fixed' ? 5000 * int(2, 40) : priceType === 'hourly' ? 500 * int(4, 20) : 1000 * int(10, 40);
      }
      const zoneCity = i === 0 ? p.city : pick(CITIES[p.country]);
      const zones = [{ label: zoneCity.label, lat: zoneCity.lat, lng: zoneCity.lng, radiusKm: pick([5, 10, 15, 25]) }];
      if (chance(0.3)) {
        const c2 = pick(CITIES[p.country]);
        zones.push({ label: c2.label, lat: c2.lat, lng: c2.lng, radiusKm: pick([5, 10]) });
      }
      // Every service has photos, rotated so cards differ; one is left bare for the empty state.
      const pool = PHOTOS[categoryId];
      const start = int(0, pool.length - 1);
      const rotated = pool.slice(start).concat(pool.slice(0, start));
      const photos = p.key === 'pro5' && i === 0 ? [] : rotated.slice(0, int(1, Math.min(3, pool.length)));
      let published = true;
      let status = 'approved';
      if (p.provider.suspended) published = false;
      else if (i === count - 1 && chance(0.35)) {
        published = false;
        status = pick(['pending', 'rejected', null]);
      }
      const createdAt = p.createdAt + int(2, 20) * DAY;
      const ref = db.collection('services').doc();
      const doc = {
        providerId: p.uid,
        categoryId,
        title: i === 2 && p.key === 'prestataire' ? `${title} : intervention complète, rapide et soignée partout à Dakar et sa banlieue` : title,
        description: chance(0.1) ? null : description,
        photos,
        priceType,
        price,
        ...(priceMax ? { priceMax } : {}),
        extraTasks,
        published,
        serviceZones: zones,
        ...(status ? { status } : {}),
        createdAt: ts(createdAt),
        updatedAt: ts(createdAt + int(0, 10) * DAY),
      };
      await w.set(ref, doc);
      services.push({ id: ref.id, ...doc, provider: p });
    }
  }

  // Bookings, chats, messages, phone shares, reviews, notifications
  const reviews = [];
  const notifications = [];
  const notify = (uid, n) => notifications.push({ uid, ...n });
  let bookingCount = 0;
  let messageCount = 0;

  async function makeBooking(client, service, status, opts = {}) {
    const provider = service.provider;
    if (client.uid === provider.uid) return null;
    bookingCount++;
    const ref = db.collection('bookings').doc();
    const id = ref.id;
    let scheduledAt;
    if (opts.scheduledAt) scheduledAt = opts.scheduledAt;
    else if (status === 'requested' || status === 'accepted') scheduledAt = roundHour(NOW + int(1, 21) * DAY) + int(8, 17) * HOUR - roundHour(NOW) % DAY;
    else if (status === 'in_progress') scheduledAt = roundHour(NOW - int(1, 4) * HOUR);
    else scheduledAt = roundHour(NOW - int(2, 110) * DAY);
    const createdAt = Math.min(NOW - HOUR, scheduledAt - int(1, 7) * DAY);
    const zone = service.serviceZones[0];
    const withCoords = !opts.noCoords;
    const address = {
      address: `${pick(STREETS[client.country])}, ${zone.label}`,
      ...(withCoords ? { lat: zone.lat + (rand() - 0.5) * 0.02, lng: zone.lng + (rand() - 0.5) * 0.02 } : {}),
    };
    const doc = {
      customerId: client.uid,
      providerId: provider.uid,
      serviceId: service.id,
      status,
      requestMessage: opts.message ?? pick(REQUEST_MESSAGES),
      scheduledAt: opts.legacySchedule ? null : ts(scheduledAt),
      schedule: opts.legacySchedule ? { date: 'Samedi matin', slot: '9h - 12h' } : null,
      addressSnapshot: address,
      chatId: null,
      reminded24h: status !== 'requested' && scheduledAt < NOW,
      reminded1h: status !== 'requested' && scheduledAt < NOW,
      createdAt: ts(createdAt),
      acceptedAt: null,
      rejectedAt: null,
      cancelledAt: null,
      startedAt: null,
      doneAt: null,
    };
    const acceptedAt = createdAt + int(1, 20) * HOUR;
    const accepted = ['accepted', 'in_progress', 'done'].includes(status) || (status === 'cancelled' && opts.afterAccept);
    if (accepted) {
      doc.acceptedAt = ts(Math.min(acceptedAt, NOW - 30 * 60 * 1000));
      doc.chatId = `chat_${id}`;
    }
    if (status === 'rejected') doc.rejectedAt = ts(Math.min(acceptedAt, NOW - HOUR));
    if (status === 'in_progress' || status === 'done') doc.startedAt = ts(Math.min(scheduledAt + 10 * 60 * 1000, NOW - 20 * 60 * 1000));
    if (status === 'done') doc.doneAt = ts(scheduledAt + int(2, 5) * HOUR);
    if (status === 'cancelled') {
      doc.cancelledAt = ts(Math.min(opts.afterAccept ? acceptedAt + 2 * DAY : createdAt + 5 * HOUR, NOW - HOUR));
      const byProvider = chance(0.4);
      doc.cancelledBy = byProvider ? provider.uid : client.uid;
      if (opts.afterAccept || chance(0.5)) doc.cancelReason = pick(CANCEL_REASONS);
    }
    await w.set(ref, doc);

    // Notifications the server would have sent
    const title = service.title;
    notify(provider.uid, { type: 'booking_requested', title: `Nouvelle demande · ${client.name}`, body: 'Vous avez reçu une demande de réservation. Répondez vite pour ne pas la perdre.', senderId: client.uid, senderName: client.name, bookingId: id, audience: 'provider', createdAt: createdAt + 60000 });
    if (accepted) notify(client.uid, { type: 'booking_accepted', title: `Demande acceptée · ${provider.name}`, body: 'Votre demande est acceptée. Vous pouvez maintenant échanger dans le chat.', senderId: provider.uid, senderName: provider.name, bookingId: id, chatId: doc.chatId, audience: 'client', createdAt: acceptedAt });
    if (status === 'rejected') notify(client.uid, { type: 'booking_rejected', title: `Demande refusée · ${provider.name}`, body: 'Le prestataire ne peut pas donner suite. Vous pouvez choisir un autre créneau ou un autre prestataire.', senderId: provider.uid, senderName: provider.name, bookingId: id, audience: 'client', createdAt: acceptedAt });
    if (status === 'in_progress' || status === 'done') notify(client.uid, { type: 'booking_in_progress', title: `Prestation commencée · ${provider.name}`, body: 'Votre prestataire a commencé la prestation.', senderId: provider.uid, senderName: provider.name, bookingId: id, audience: 'client', createdAt: doc.startedAt.toMillis() });
    if (status === 'done') notify(provider.uid, { type: 'booking_done', title: `Prestation terminée · ${client.name}`, body: 'Le client a confirmé la fin de la prestation. Laissez-lui un avis.', senderId: client.uid, senderName: client.name, bookingId: id, audience: 'provider', createdAt: doc.doneAt.toMillis() });
    if (status === 'cancelled') {
      const other = doc.cancelledBy === client.uid ? provider : client;
      notify(other.uid, { type: 'booking_cancelled', title: 'Réservation annulée', body: 'Cette réservation est annulée. Le créneau est de nouveau libre.', bookingId: id, audience: other === provider ? 'provider' : 'client', createdAt: doc.cancelledAt.toMillis() });
    }

    if (accepted) {
      for (const person of [client, provider]) {
        if (person.phone) await w.set(ref.collection('phoneShares').doc(person.uid), { phone: person.phone, createdAt: doc.acceptedAt });
      }
      await makeChat(id, doc, client, provider, opts);
    }

    if (status === 'done') {
      const doneMs = doc.doneAt.toMillis();
      if (opts.clientReview !== false && (opts.clientReview || chance(0.85))) {
        const rating = opts.rating ?? pick([5, 5, 5, 5, 4, 4, 4, 3, 2, 1]);
        reviews.push({ bookingId: id, reviewerId: client.uid, revieweeId: provider.uid, reviewerRole: 'client', rating, comment: chance(0.85) ? pick(REVIEW_COMMENTS[rating]) : null, categoryId: service.categoryId, hidden: Boolean(opts.hiddenReview), createdAt: doneMs + int(1, 48) * HOUR, provider, client });
      }
      if (opts.providerReview !== false && (opts.providerReview || chance(0.6))) {
        reviews.push({ bookingId: id, reviewerId: provider.uid, revieweeId: client.uid, reviewerRole: 'provider', rating: pick([5, 5, 4, 4, 3]), comment: chance(0.7) ? pick(CLIENT_REVIEW_COMMENTS) : null, categoryId: service.categoryId, hidden: false, createdAt: doneMs + int(1, 72) * HOUR, provider, client });
      }
    }
    return id;
  }

  async function makeChat(bookingId, booking, client, provider, opts) {
    const chatId = booking.chatId;
    const chatRef = db.collection('chats').doc(chatId);
    const start = booking.acceptedAt.toMillis();
    const end = Math.min(NOW - 5 * 60 * 1000, booking.doneAt ? booking.doneAt.toMillis() + DAY : NOW);
    const n = opts.messages ?? int(2, 14);
    let t = start + 5 * 60 * 1000;
    const span = Math.max(end - t, n * 60000);
    const msgs = [];
    for (let i = 0; i < n; i++) {
      const fromClient = i % 2 === 0 ? chance(0.75) : chance(0.3);
      const sender = fromClient ? client : provider;
      t += Math.max(30000, (span / n) * (0.4 + rand()));
      if (t > NOW - 60000) t = NOW - (n - i) * 60000;
      msgs.push({ sender, at: t, text: pick(CHAT_LINES[fromClient ? 'client' : 'provider']) });
    }
    if (opts.longMessage) msgs.push({ sender: client, at: NOW - 3 * 60000, text: 'Bonjour, petite précision pour demain : il faudra passer par l’entrée de service à l’arrière du bâtiment, le gardien est prévenu. Il y a aussi un parking visiteurs au sous-sol si vous venez en voiture, place 12. Si jamais vous ne trouvez pas, appelez-moi directement, je descendrai vous chercher. Merci encore !' });
    const unreadTail = opts.unread ?? (chance(0.35) ? int(1, 3) : 0);
    let previous = null;
    for (let i = 0; i < msgs.length; i++) {
      const m = msgs[i];
      const other = m.sender === client ? provider : client;
      const isUnread = i >= msgs.length - unreadTail;
      const mref = chatRef.collection('messages').doc();
      const data = {
        chatId,
        senderId: m.sender.uid,
        type: 'text',
        text: m.text,
        mediaUrl: null,
        readBy: isUnread ? [m.sender.uid] : [m.sender.uid, other.uid],
        deleted: false,
        edited: false,
        createdAt: ts(m.at),
      };
      if (i === 3 && chance(0.5)) {
        data.type = 'image';
        data.mediaUrl = pick(PHOTOS.plomberie.concat(PHOTOS.menage));
        data.text = chance(0.5) ? 'Voilà la photo' : null;
      }
      if (i === 4 && chance(0.2)) {
        data.deleted = true;
        data.text = null;
      }
      if (i === 2 && chance(0.25)) data.edited = true;
      if (previous && i === 5 && chance(0.5)) {
        data.replyToId = previous.id;
        data.replyToText = previous.text;
        data.replyToSenderId = previous.senderId;
      }
      if (chance(0.12)) data.reactions = { [other.uid]: pick(['👍', '❤️', '🙏', '😂']) };
      await w.set(mref, data);
      messageCount++;
      previous = { id: mref.id, text: data.text || '', senderId: data.senderId };
      if (isUnread) notify(other.uid, { type: 'new_message', title: `Nouveau message · ${m.sender.name}`, body: data.type === 'image' ? 'A envoyé une image 📷' : 'Vous avez reçu un nouveau message.', bookingId, chatId, audience: other === client ? 'client' : 'provider', senderId: m.sender.uid, senderName: m.sender.name, createdAt: m.at, read: false });
    }
    await w.set(chatRef, {
      bookingId,
      participantIds: [client.uid, provider.uid],
      customerId: client.uid,
      providerId: provider.uid,
      createdAt: booking.acceptedAt,
      lastMessageAt: msgs.length ? ts(msgs[msgs.length - 1].at) : null,
    });
  }

  const servicesOf = (p) => services.filter((s) => s.provider === p && s.published);
  const sameCountry = (c) => services.filter((s) => s.published && s.provider.country === c && !s.provider.provider.suspended);

  // Key client: every status at least once, as a client
  const awa = byKey.client;
  const snServices = sameCountry('SN');
  const scenarioClient = [
    ['requested', {}], ['requested', { message: '' }], ['requested', { noCoords: true }],
    ['accepted', { unread: 2, longMessage: true }], ['accepted', { messages: 0 }],
    ['in_progress', { unread: 1 }],
    ['done', { clientReview: false, providerReview: true }], ['done', { clientReview: true, providerReview: true, rating: 5 }], ['done', { clientReview: true, rating: 2, providerReview: false }], ['done', {}], ['done', { legacySchedule: true }],
    ['rejected', {}], ['cancelled', {}], ['cancelled', { afterAccept: true }],
  ];
  for (const [status, opts] of scenarioClient) await makeBooking(awa, pick(snServices.filter((s) => s.provider !== byKey.prestataire)), status, opts);

  // Key provider: every status as a provider, plus a few as a client
  const moussa = byKey.prestataire;
  const moussaServices = servicesOf(moussa);
  const scenarioProvider = [
    ['requested', {}], ['requested', {}], ['requested', { scheduledAt: roundHour(NOW + 2 * HOUR) }], ['requested', { scheduledAt: roundHour(NOW - 2 * DAY) }],
    ['accepted', { unread: 3 }], ['accepted', { scheduledAt: roundHour(NOW + 26 * HOUR) }],
    ['in_progress', {}],
    ['done', { clientReview: true, providerReview: false, rating: 5 }], ['done', { clientReview: true, rating: 4 }], ['done', { clientReview: true, rating: 1, hiddenReview: true }], ['done', {}], ['done', {}], ['done', {}],
    ['rejected', {}], ['cancelled', {}], ['cancelled', { afterAccept: true }],
  ];
  for (const [status, opts] of scenarioProvider) await makeBooking(pick(clients.filter((c) => c.country === 'SN')), pick(moussaServices), status, opts);
  await makeBooking(awa, pick(moussaServices), 'done', { clientReview: true, providerReview: true, rating: 5 });
  await makeBooking(awa, pick(moussaServices), 'accepted', { unread: 1 });
  await makeBooking(moussa, pick(snServices.filter((s) => s.provider !== moussa)), 'done', {});
  await makeBooking(moussa, pick(snServices.filter((s) => s.provider !== moussa)), 'requested', {});

  // French pair
  const camille = byKey.clientFr;
  const julien = byKey.prestataireFr;
  const frServices = sameCountry('FR');
  for (const status of ['requested', 'accepted', 'in_progress', 'done', 'done', 'rejected', 'cancelled']) await makeBooking(camille, pick(frServices.filter((s) => s.provider !== julien)), status, {});
  for (const status of ['requested', 'requested', 'accepted', 'done', 'done', 'done', 'cancelled']) await makeBooking(pick(clients.filter((c) => c.country === 'FR')), pick(servicesOf(julien)), status, {});
  await makeBooking(camille, pick(servicesOf(julien)), 'done', { clientReview: true, providerReview: true });

  // Background activity across the whole catalogue
  const STATUS_MIX = ['done', 'done', 'done', 'done', 'done', 'accepted', 'requested', 'requested', 'in_progress', 'rejected', 'cancelled', 'cancelled'];
  for (let i = 0; i < 140; i++) {
    const client = pick(clients);
    const pool = sameCountry(client.country);
    const status = pick(STATUS_MIX);
    await makeBooking(client, pick(pool), status, status === 'cancelled' && chance(0.4) ? { afterAccept: true } : {});
  }

  // Reviews and the rating aggregate the server would hold
  const ratings = {};
  for (const r of reviews) {
    const ref = db.collection('reviews').doc();
    const { provider, client, createdAt, ...data } = r;
    await w.set(ref, { ...data, comment: data.comment, createdAt: ts(Math.min(createdAt, NOW - 60000)) });
    const counted = r.reviewerRole === 'client' && !r.hidden;
    await w.set(db.collection('rating_events').doc(ref.id), { counted });
    if (counted) {
      ratings[r.revieweeId] = ratings[r.revieweeId] || { ratingSum: 0, ratingCount: 0 };
      ratings[r.revieweeId].ratingSum += r.rating;
      ratings[r.revieweeId].ratingCount += 1;
    }
    const reviewee = r.reviewerRole === 'client' ? provider : client;
    notify(reviewee.uid, { type: 'review_received', title: 'Nouvel avis', body: 'Vous avez reçu un nouvel avis.', bookingId: r.bookingId, createdAt: Math.min(createdAt, NOW - 60000) });
  }
  for (const [uid, agg] of Object.entries(ratings)) {
    await w.set(db.collection('provider_ratings').doc(uid), { ...agg, updatedAt: ts(NOW - HOUR) });
  }

  // Notifications, a few moderation ones, most older ones read
  notify(moussa.uid, { type: 'service_approved', title: 'Annonce publiée', body: 'Votre annonce est maintenant en ligne.', audience: 'provider', createdAt: NOW - 20 * DAY });
  notify(byKey.prestataireFr.uid, { type: 'service_rejected', title: 'Annonce refusée', body: 'Votre annonce n\'a pas été validée\u00a0: photos floues. Corrigez-la puis renvoyez-la.', audience: 'provider', createdAt: NOW - 3 * DAY });
  notify(byKey.suspendu.uid, { type: 'provider_suspended', title: 'Profil suspendu', body: 'Votre profil prestataire a été suspendu. Vos annonces ne sont plus visibles.', audience: 'provider', createdAt: NOW - 5 * DAY });
  notify(awa.uid, { type: 'booking_reminder', title: 'Rappel\u00a0: prestation demain', body: 'Votre prestation est prévue demain à 10:00.', audience: 'client', createdAt: NOW - 2 * HOUR });
  for (const n of notifications) {
    const { uid, createdAt, read, ...data } = n;
    const isRead = read ?? createdAt < NOW - 2 * DAY;
    await w.set(db.collection('notifications').doc(uid).collection('items').doc(), {
      bookingId: null,
      chatId: null,
      ...data,
      read: isRead,
      createdAt: ts(Math.min(createdAt, NOW - 30000)),
    });
  }

  // Provider agenda, blocks, reports
  for (const [offset, reason, endOffset] of [[3, 'Congé', null], [8, 'RDV perso', null], [12, 'Tabaski', 14], [-5, null, null]]) {
    const date = new Date(NOW + offset * DAY);
    date.setUTCHours(12, 0, 0, 0);
    const end = endOffset ? new Date(NOW + endOffset * DAY) : null;
    if (end) end.setUTCHours(12, 0, 0, 0);
    await w.set(db.collection('providers').doc(moussa.uid).collection('blocked_slots').doc(), { date: ts(date.getTime()), endDate: end ? ts(end.getTime()) : null, reason, createdAt: ts(NOW - 10 * DAY) });
  }
  const blockedProvider = providers.find((p) => p.country === 'SN' && !p.key.startsWith('pres') && !p.provider.noServices && !p.provider.suspended);
  await w.set(db.collection('users').doc(awa.uid).collection('blockedUsers').doc(blockedProvider.uid), { createdAt: ts(NOW - 7 * DAY) });
  const reportSamples = [
    { reporterId: awa.uid, targetType: 'user', targetId: blockedProvider.uid, reason: 'Comportement inapproprié', details: 'Messages insistants après refus.', status: 'open' },
    { reporterId: camille.uid, targetType: 'service', targetId: frServices[0].id, reason: 'Annonce trompeuse', status: 'resolved' },
    { reporterId: moussa.uid, targetType: 'user', targetId: clients[2].uid, reason: 'Absent au rendez-vous', status: 'dismissed' },
    { reporterId: clients[0].uid, targetType: 'service', targetId: snServices[3].id, reason: 'Prix abusif', status: 'open' },
  ];
  for (const r of reportSamples) await w.set(db.collection('reports').doc(), { ...r, createdAt: ts(NOW - int(1, 20) * DAY) });

  await w.flush();
  await setTriggers(true);

  const published = services.filter((s) => s.published).length;
  console.log(`\nSeed done: ${people.length} accounts, ${providers.length} providers, ${services.length} services (${published} published), ${bookingCount} bookings, ${messageCount} messages, ${reviews.length} reviews, ${notifications.length} notifications, ${w.total} documents.`);
  console.log('Accounts and password: docs/local-emulators.md');
}

main().then(
  () => process.exit(0),
  (e) => {
    console.error(e);
    process.exit(1);
  },
);

// Removes the notifications that no longer help anyone, with the rules the app now follows itself.
// Usage from the app folder: node scripts/clean-notifications.js [--apply] [--backup=<file.json>]. Dry run without --apply.
// Credentials: GOOGLE_APPLICATION_CREDENTIALS, scripts/service-account.json or gcloud. Prints counts and ids only, never a title or a body.

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const NM = path.join(__dirname, '../functions/node_modules/');
const { Firestore } = require(NM + '@google-cloud/firestore');
const { OAuth2Client } = require(NM + 'google-auth-library');

// The emulators when FIRESTORE_EMULATOR_HOST is set, production otherwise.
const projectId = process.env.FIRESTORE_EMULATOR_HOST ? 'demo-outalma' : 'outalmaservice-d1e59';
const APPLY = process.argv.includes('--apply');
const backupArg = process.argv.find((a) => a.startsWith('--backup='));
const DAY = 24 * 60 * 60 * 1000;
const READ_DAYS = 30;
const MAX_DAYS = 90;

function connect() {
  if (process.env.FIRESTORE_EMULATOR_HOST) return new Firestore({ projectId });
  const key = process.env.GOOGLE_APPLICATION_CREDENTIALS || path.join(__dirname, 'service-account.json');
  if (fs.existsSync(key)) return new Firestore({ projectId, keyFilename: key });
  const token = execFileSync('gcloud', ['auth', 'print-access-token']).toString().trim();
  const authClient = new OAuth2Client();
  authClient.setCredentials({ access_token: token });
  return new Firestore({ projectId, authClient });
}

const millis = (v) => (v && typeof v.toMillis === 'function' ? v.toMillis() : 0);

/// Why a notification goes, or null to keep it. newestUnread maps uid|chatId to the id kept for that chat.
function reasonToDrop(n, ctx) {
  if (n.chatId && !ctx.chats.has(n.chatId)) return 'chat_gone';
  if (n.bookingId && !ctx.bookings.has(n.bookingId)) return 'booking_gone';
  const age = ctx.now - millis(n.createdAt);
  if (age > MAX_DAYS * DAY) return 'older_than_90_days';
  if (n.type === 'new_message') {
    if (n.read) return 'message_already_read';
    if (ctx.newestUnread.get(`${n.uid}|${n.chatId}`) !== n.id) return 'message_duplicate';
    return null;
  }
  if (n.read && age > READ_DAYS * DAY) return 'read_older_than_30_days';
  return null;
}

async function main() {
  const db = connect();
  const snap = await db.collectionGroup('items').get();
  const all = snap.docs
    .filter((d) => d.ref.parent.parent && d.ref.parent.parent.parent.id === 'notifications')
    .map((d) => ({ ref: d.ref, id: d.id, uid: d.ref.parent.parent.id, ...d.data() }));

  const ids = (field) => [...new Set(all.map((n) => n[field]).filter(Boolean))];
  const existing = async (col, list) => {
    const found = new Set();
    for (let i = 0; i < list.length; i += 300) {
      const refs = list.slice(i, i + 300).map((id) => db.collection(col).doc(id));
      const docs = await db.getAll(...refs);
      for (const d of docs) if (d.exists) found.add(d.id);
    }
    return found;
  };
  const chats = await existing('chats', ids('chatId'));
  const bookings = await existing('bookings', ids('bookingId'));

  const newestUnread = new Map();
  for (const n of all) {
    if (n.type !== 'new_message' || n.read || !n.chatId) continue;
    const key = `${n.uid}|${n.chatId}`;
    const kept = all.find((m) => m.id === newestUnread.get(key) && m.uid === n.uid);
    if (!kept || millis(n.createdAt) > millis(kept.createdAt)) newestUnread.set(key, n.id);
  }

  const ctx = { chats, bookings, newestUnread, now: Date.now() };
  const drop = [];
  const byReason = {};
  for (const n of all) {
    const reason = reasonToDrop(n, ctx);
    if (!reason) continue;
    drop.push({ n, reason });
    byReason[reason] = (byReason[reason] || 0) + 1;
  }

  console.log(`notifications: ${all.length}, to delete: ${drop.length}, kept: ${all.length - drop.length}`);
  for (const [reason, count] of Object.entries(byReason).sort()) console.log(`  ${reason}: ${count}`);

  if (backupArg) {
    // Structure only: enough to know what went, without the text of anyone's messages.
    const rows = drop.map(({ n, reason }) => ({
      path: n.ref.path,
      reason,
      type: n.type,
      chatId: n.chatId || null,
      bookingId: n.bookingId || null,
      audience: n.audience || null,
      read: !!n.read,
      createdAt: millis(n.createdAt),
    }));
    fs.writeFileSync(backupArg.slice('--backup='.length), JSON.stringify(rows, null, 1));
    console.log(`backup written: ${rows.length} rows`);
  }

  if (!APPLY) {
    console.log('dry run, nothing deleted (add --apply)');
    return;
  }
  const writer = db.bulkWriter();
  for (const { n } of drop) writer.delete(n.ref);
  await writer.close();
  console.log(`deleted: ${drop.length}`);
}

main().catch((e) => {
  console.error('ERR ' + e.message);
  process.exit(1);
});

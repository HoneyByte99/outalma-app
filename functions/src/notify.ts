// ---------------------------------------------------------------------------
// Notification helpers (push + in-app)
// ---------------------------------------------------------------------------
//
// Moved out of index.ts unchanged so that new callables can reuse them without
// importing the entrypoint (which would create a cycle with a module that has
// side effects: initializeApp() and the callable registrations).
//
// Firestore is obtained LAZILY here. An eager `admin.firestore()` at module
// scope would run when index.ts requires this file, that is, BEFORE index.ts
// reaches admin.initializeApp(), and would throw "The default Firebase app does
// not exist". auth_phone.ts already does it this way for the same reason.

import * as admin from 'firebase-admin';
// The namespace forms are undefined in the Functions emulator runtime.
import { FieldValue } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';

const db = () => admin.firestore();

/// A free-text reason as the end of a sentence, without its own final stop.
export function reasonClause(reason: string): string {
  return reason.trim().replace(/[\s.]+$/, '');
}

/// French spacing: a no-break space before a colon and inside guillemets, a
/// narrow one before ! ? ;, so a lock screen never wraps the mark alone.
export function frenchSpacing(text: string): string {
  return text
    .replace(/[ \u00a0\u202f]+:/g, '\u00a0:')
    .replace(/[ \u00a0\u202f]+([!?;])/g, '\u202f$1')
    .replace(/«[ \u00a0\u202f]*/g, '«\u00a0')
    .replace(/[ \u00a0\u202f]*»/g, '\u00a0»');
}

/// Longest message excerpt shown in a notification body.
export const MESSAGE_PREVIEW_MAX = 140;

/// The body of a chat notification: the message itself, as a messaging app
/// shows it. The phone's own preview setting decides what a locked screen
/// reveals, so the server never hides the text.
export function messagePreview(message: { type?: string; text?: string; deleted?: boolean }): string {
  if (message.type === 'image') return '📷 Photo';
  if (message.type === 'voice') return '🎤 Message vocal';
  const text = (message.deleted ? '' : message.text ?? '').replace(/\s+/g, ' ').trim();
  if (!text) return 'Nouveau message';
  // Code points, so an emoji is never cut in half.
  const chars = Array.from(text);
  if (chars.length <= MESSAGE_PREVIEW_MAX) return text;
  const cut = chars.slice(0, MESSAGE_PREVIEW_MAX).join('');
  const space = cut.lastIndexOf(' ');
  return (space > MESSAGE_PREVIEW_MAX * 0.6 ? cut.slice(0, space) : cut).replace(/[\s.,;:!?]+$/, '') + '…';
}

/// Title and body of a chat notification: who wrote, then what they wrote.
export function messageNotification(
  message: { type?: string; text?: string; deleted?: boolean },
  senderName: string | null
): { title: string; body: string } {
  return { title: senderName ?? 'Nouveau message', body: messagePreview(message) };
}

export async function sendPushToUsers(
  uids: string[],
  notification: { title: string; body: string },
  // Optional deep-link payload so the app can route on tap. All values must be
  // strings (FCM data payload constraint).
  data?: { [key: string]: string },
  // Groups the notifications of one conversation together on iOS.
  threadId?: string
): Promise<void> {
  if (uids.length === 0) return;

  // Fetch push tokens from user documents, keeping the uid/token mapping so we
  // can purge a token that FCM reports as permanently invalid (below).
  const snapshots = await Promise.all(
    uids.map(uid => db().collection('users').doc(uid).get())
  );

  const entries: { uid: string; token: string }[] = [];
  for (const snap of snapshots) {
    const token = snap.data()?.pushToken as string | undefined;
    if (token) entries.push({ uid: snap.id, token });
  }

  if (entries.length === 0) return;

  // Send multicast. No Android `clickAction`: modern firebase_messaging routes
  // notification taps natively via onMessageOpenedApp/getInitialMessage, so the
  // legacy FLUTTER_NOTIFICATION_CLICK intent is unnecessary (and was a no-op
  // without a matching intent-filter).
  const result = await admin.messaging().sendEachForMulticast({
    tokens: entries.map(e => e.token),
    notification: {
      title: frenchSpacing(notification.title),
      body: frenchSpacing(notification.body),
    },
    ...(data ? { data } : {}),
    android: { priority: 'high' },
    apns: { payload: { aps: { sound: 'default', ...(threadId ? { threadId } : {}) } } },
  });

  logger.info('Push sent', {
    successCount: result.successCount,
    failureCount: result.failureCount,
  });

  // Purge tokens FCM reports as permanently invalid (uninstalled / reinstalled
  // app, expired token). Otherwise they linger forever and every send silently
  // fails. Delete only if the stored token still matches, never clobber a fresh
  // token registered in the meantime.
  const stale: { uid: string; token: string }[] = [];
  result.responses.forEach((resp, i) => {
    if (resp.success) return;
    const entry = entries[i];
    if (!entry) return;
    const code = resp.error?.code;
    if (
      code === 'messaging/registration-token-not-registered' ||
      code === 'messaging/invalid-registration-token' ||
      code === 'messaging/invalid-argument'
    ) {
      stale.push(entry);
    }
  });
  await Promise.all(
    stale.map(async ({ uid, token }) => {
      try {
        const ref = db().collection('users').doc(uid);
        await db().runTransaction(async (tx) => {
          const cur = await tx.get(ref);
          if (cur.data()?.pushToken === token) {
            tx.update(ref, {
              pushToken: FieldValue.delete(),
            });
          }
        });
      } catch {
        logger.warn('Failed to purge stale token', { uid });
      }
    })
  );
}

export async function createNotification(
  uid: string,
  data: {
    type: string;
    title: string;
    body: string;
    bookingId?: string;
    chatId?: string;
    // Which role this notification targets, drives the Client/Provider tabs in
    // the app. Required: every call site knows the recipient's role, and a
    // notification written without it silently falls back to `both` on the
    // client (see notificationAudienceFor in app_notification.dart), which is
    // exactly how the pre-audience stock (344/391 notifications, 2026-09
    // audit) leaked a provider's chats into the client tab and vice versa.
    // Runtime check below, not just the type: a caller compiled against a
    // stale .d.ts, or one reached from plain JS, would otherwise bypass this
    // at the type layer alone.
    audience: 'client' | 'provider';
    // Denormalised identity of the other party (2026-09, notification-sender
    // identity). Resolved and baked in AT CREATION TIME, never at render time:
    // a notification is a record of a past fact, and re-resolving N senders
    // when the list renders would cost N reads and break offline. The
    // trade-off is accepted deliberately: a later rename does not retro-update
    // old notifications, which is correct for a journal. Both optional and
    // independently nullable so a caller with no resolvable name still writes
    // a valid notification that degrades to the bare title, never a "null".
    senderId?: string;
    senderName?: string | null;
  }
): Promise<void> {
  if (data.audience !== 'client' && data.audience !== 'provider') {
    throw new Error(
      `createNotification: missing/invalid audience for type "${data.type}" ` +
        `(uid=${uid}). Every caller must resolve the recipient's role; see ` +
        'scripts/backfill-notification-audience.py for what happens when it does not.'
    );
  }
  await db()
    .collection('notifications')
    .doc(uid)
    .collection('items')
    .add({
      type: data.type,
      title: frenchSpacing(data.title),
      body: frenchSpacing(data.body),
      bookingId: data.bookingId ?? null,
      chatId: data.chatId ?? null,
      audience: data.audience,
      senderId: data.senderId ?? null,
      senderName: data.senderName ?? null,
      read: false,
      createdAt: FieldValue.serverTimestamp(),
    });
}

/// One unread notification per conversation: a new message refreshes it instead of stacking another.
export async function upsertMessageNotification(
  uid: string,
  data: {
    title: string;
    body: string;
    chatId: string;
    bookingId?: string;
    audience: 'client' | 'provider';
    senderId?: string;
    senderName?: string | null;
  }
): Promise<void> {
  const items = db().collection('notifications').doc(uid).collection('items');
  const open = await items
    .where('chatId', '==', data.chatId)
    .where('type', '==', 'new_message')
    .where('read', '==', false)
    .get();
  const [keep, ...extra] = open.docs;
  if (!keep) {
    await createNotification(uid, { type: 'new_message', ...data });
    return;
  }
  const batch = db().batch();
  batch.update(keep.ref, {
    title: frenchSpacing(data.title),
    body: frenchSpacing(data.body),
    audience: data.audience,
    senderId: data.senderId ?? null,
    senderName: data.senderName ?? null,
    createdAt: FieldValue.serverTimestamp(),
  });
  for (const doc of extra) batch.delete(doc.ref);
  await batch.commit();
}

/// Read notifications are kept this long, unread ones [NOTIFICATION_MAX_DAYS].
export const NOTIFICATION_READ_DAYS = 30;
export const NOTIFICATION_MAX_DAYS = 90;

/// Deletes the notifications nobody needs any more: read for a month, or three months old. Returns how many went.
export async function purgeStaleNotifications(now = Date.now()): Promise<number> {
  const day = 24 * 60 * 60 * 1000;
  const items = db().collectionGroup('items');
  const queries = [
    items.where('read', '==', true).where('createdAt', '<', new Date(now - NOTIFICATION_READ_DAYS * day)),
    items.where('createdAt', '<', new Date(now - NOTIFICATION_MAX_DAYS * day)),
  ];
  let deleted = 0;
  for (const query of queries) {
    for (;;) {
      const snap = await query.limit(400).get();
      // Only notifications live in an items subcollection under notifications/{uid}.
      const docs = snap.docs.filter((d) => d.ref.parent.parent?.parent.id === 'notifications');
      if (docs.length === 0) break;
      const batch = db().batch();
      for (const doc of docs) batch.delete(doc.ref);
      await batch.commit();
      deleted += docs.length;
      if (snap.size < 400) break;
    }
  }
  return deleted;
}

/// Reads the current display name of `uid` straight off `users/{uid}`, the
/// account record every sign-up path writes and the only one guaranteed fresh:
/// `public_profiles/{uid}` is a projection of it (see public_profiles.ts) that
/// only stays in sync once `mirrorPublicProfile` is deployed, which as of this
/// writing it is not, so it may be stale or entirely absent. Never throws: an
/// unresolvable name means the caller falls back to the bare title, not a
/// broken notification.
export async function resolveDisplayName(
  uid: string | undefined | null
): Promise<string | null> {
  if (!uid) return null;
  const snap = await db().collection('users').doc(uid).get();
  const name = snap.data()?.displayName;
  return typeof name === 'string' && name.trim().length > 0 ? name : null;
}

/// Appends the sender's name to a base title when known, otherwise returns the
/// base title unchanged. The "unchanged" branch is what keeps the 391
/// pre-existing notifications (and any future caller that cannot resolve a
/// name) from ever showing a literal "null" or a dangling separator.
export function titleWithSender(base: string, senderName: string | null): string {
  return senderName ? `${base} · ${senderName}` : base;
}

# Canonical Domain Model

This file is the single source of truth for all Dart models, Firestore field names,
TypeScript types, and Firestore rule assumptions. Any divergence between layers must
be resolved by aligning to this document.

Last updated: 2026-04-04

---

## BookingStatus

Canonical string values (stored as-is in Firestore):

```
requested   → client created, awaiting provider response
accepted    → provider accepted, chat unlocked
in_progress → service underway
done        → service completed, review unlocked
rejected    → provider rejected
cancelled   → cancelled by client or provider
```

State machine:
```
requested → accepted → in_progress → done
requested → rejected
requested → cancelled
accepted → cancelled
in_progress → cancelled
```

Either party can cancel while the booking is active (`requested`, `accepted`,
`in_progress`); `cancelBooking()` records `cancelledBy` and an optional
`cancelReason`. `done`, `rejected` and `cancelled` are terminal. An
unconfirmed `in_progress` booking is closed to `done` by the system 48h after
the later of `startedAt` and `scheduledAt` (`autoClosed: true`), with a
reminder to the client at 24h. A `requested` booking whose `scheduledAt` has
passed can no longer be accepted and is cancelled by the system
(`cancelledBy: "system"`, `cancelReason: "expired"`). Deleting a listing cancels
its `requested` bookings the same way (`cancelReason: "service_removed"`).

These names must match exactly across:
- Dart enum values
- Firestore document `status` field
- TypeScript `BookingStatus` type
- Firestore security rules checks
- UI label mapping

---

## AppUser

Firestore collection: `users/{uid}`, readable by its owner and staff only (it holds the email and phone number). Everyone else reads names and avatars from `public_profiles`.

| Field | Type | Notes |
|---|---|---|
| `id` | String | Firebase Auth UID (document ID) |
| `displayName` | String | Public display name |
| `photoPath` | String? | The HTTPS download URL of the uploaded photo, not a Storage path. The name is a legacy misnomer; corrected here on 2026-09-02 after being wrong since the field shipped. |
| `email` | String | From Firebase Auth |
| `phoneE164` | String? | Private. Written only by Cloud Functions: at phone sign-up, or by `changeMyPhone` after a code sent to the new number. |
| `country` | String | "FR" or "SN" |
| `activeMode` | String | "client" or "provider", the current UI switch state |
| `pushToken` | String? | FCM token for notifications |
| `gender` | String? | "male" or "female", declared at sign-up. Null means an account that predates the field. |
| `avatarId` | String? | Illustrated avatar chosen from the catalogue, e.g. `human_afro1_t2`. An opaque token resolved by `AvatarCatalog.parse`, never a path. Display order: photo, then avatar, then initials. |
| `createdAt` | Timestamp | UTC |

`activeMode` is the Turo-style switch. It is separate from whether the user has an
active provider profile. A user can be `activeMode=provider` only if `providers/{uid}` exists
and `active=true`.

---

## PublicProfile (`public_profiles/{uid}`)

A PII-free mirror of `users`, **world readable**, because a visitor with no
account browses the catalogue and every card, service detail and review row
carries a name and an avatar. Reading `users` there returns PERMISSION_DENIED,
and opening `users` would have published every address and phone number.

No client can write it, not even an admin: `allow write: if false`. It is
derived from `users/{uid}` by the `mirrorPublicProfile` trigger (Admin SDK,
which bypasses the rules). A client-writable projection would let anyone
publish any name next to any service.

| Field | Type | Notes |
|---|---|---|
| `displayName` | String | Falls back to "" if the source is not a string |
| `photoPath` | String? | Omitted when absent or empty, never written as null |
| `avatarId` | String? | Omitted unless it matches the catalogue grammar: the projection VALUE-checks this one rather than type-checking it |
| `country` | String? | Omitted when absent or empty |
| `phoneVerified` | bool | Derived, whether a number is on file. Never the number. |
| `gender` | String? | Omitted unless "male" or "female" |

The projection is an ALLOWLIST built key by key, never a copy of the source with
a few keys deleted: a deny list would leak the next PII field someone adds to
`users`. Two of the six fields are value-checked and not merely type-checked
(`avatarId`, `gender`), because both are enums the interface turns into a
drawing rather than free text the user owns.

Anything added to the projection must ALSO be added to `projectionsEqual`,
which short-circuits the write when the projection has not changed. A field
missing there means a change to that field alone never reaches the public
document, with no error and a green suite.

## Provider

Firestore collection: `providers/{uid}` (same UID as users/{uid})

| Field | Type | Notes |
|---|---|---|
| `uid` | String | Document ID, same as users/{uid} |
| `bio` | String? | Short description of the provider |
| `serviceArea` | String? | City or zone description |
| `active` | bool | Whether provider profile is active |
| `suspended` | bool | Set by admin : overrides active |
| `createdAt` | Timestamp | When provider profile was activated |

---

## BlockedSlot

Firestore collection: `providers/{uid}/blocked_slots/{slotId}`

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID |
| `date` | Timestamp | Start of blocked period (stored as UTC noon to prevent timezone day-shift) |
| `endDate` | Timestamp? | End of blocked period. If null = entire day blocked |
| `reason` | String? | Optional reason ("Congé", "RDV perso"...) |
| `createdAt` | Timestamp | UTC |

---

## Service

Firestore collection: `services/{serviceId}` (public read)

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID |
| `providerId` | String | UID of the owner (matches `providers/{uid}`) |
| `categoryId` | String | References a category label |
| `title` | String | Service title |
| `description` | String? | Full description |
| `photos` | List\<String\> | Firebase Storage paths |
| `priceType` | String | "hourly" or "fixed" |
| `price` | int | Price in smallest currency unit (centimes) |
| `published` | bool | Only published services are discoverable |
| `serviceZones` | List\<Map\> | `[{label, lat, lng, radiusKm}]` : intervention zones |
| `createdAt` | Timestamp | UTC |
| `updatedAt` | Timestamp | UTC |

`ownerId` is NOT used, the field is `providerId` for consistency with bookings.

### ServiceZone (value object, not a Firestore collection)

| Field | Type | Notes |
|---|---|---|
| `label` | String | Human-readable zone name (city, neighborhood) |
| `latitude` | double | Latitude |
| `longitude` | double | Longitude |
| `radiusKm` | double | Radius in kilometers |

---

## Booking

Firestore collection: `bookings/{bookingId}` (top-level, not subcollection)

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID |
| `customerId` | String | UID of the client |
| `providerId` | String | UID of the provider |
| `serviceId` | String | Reference to the service |
| `status` | String | See BookingStatus above |
| `requestMessage` | String | Free-text message from client |
| `scheduledAt` | Timestamp? | Structured date/time for the appointment (preferred). An instant; picked, shown and reminded at the service location's clock, Africa/Dakar (UTC+0, no DST), whatever the device zone (lib/src/domain/booking/service_time.dart). Event times (createdAt, messages, timeline, notifications) show in the device zone. |
| `schedule` | Map? | Legacy slot info (freeform, kept for backwards compat) |
| `addressSnapshot` | Map? | Client address at time of booking. Shape: `{address: string, lat?: number, lng?: number}` : coordinates come from Google Places when the user picks an autocomplete suggestion and power the distance estimate + directions button on the booking detail page. |
| `chatId` | String? | Set by `acceptBooking()` Cloud Function |
| `reminded24h` | bool | Flag for 24h reminder (set by sendBookingReminders) |
| `reminded1h` | bool | Flag for 1h reminder (set by sendBookingReminders) |
| `createdAt` | Timestamp | UTC |
| `acceptedAt` | Timestamp? | UTC : set by acceptBooking() |
| `rejectedAt` | Timestamp? | UTC : set by rejectBooking() |
| `cancelledAt` | Timestamp? | UTC : set by cancelBooking() |
| `cancelledBy` | String? | uid of the party who cancelled, set by cancelBooking(); `"system"` for an expired request or a deleted listing |
| `cancelReason` | String? | Optional reason (max 500 chars), set by cancelBooking(); `"expired"` for an expired request, `"service_removed"` when the listing was deleted |
| `rejectReason` | String? | Optional word to the client (max 500 chars), set by rejectBooking() |
| `autoClosed` | bool? | true when autoCloseStaleBookings closed it (with `closedBy: "system"`) |
| `doneReminderSentAt` | Timestamp? | When the 24h confirm-or-report reminder went to the client |
| `startedAt` | Timestamp? | UTC : set by markInProgress(), allowed from one hour before `scheduledAt` |
| `doneAt` | Timestamp? | UTC : set by confirmDone() |

`userId` is NOT used, fields are `customerId` and `providerId`.
`updatedAt` is NOT used, individual transition timestamps are used instead.

---

## Chat

Firestore collection: `chats/{chatId}`

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID, derived as `chat_{bookingId}` |
| `bookingId` | String | The booking this chat belongs to |
| `participantIds` | List\<String\> | [customerId, providerId] |
| `customerId` | String | Denormalized for queries |
| `providerId` | String | Denormalized for queries |
| `createdAt` | Timestamp | Set by acceptBooking() |
| `lastMessageAt` | Timestamp? | Updated on each new message |

Chat documents are created exclusively by the `acceptBooking()` Cloud Function.
Clients cannot create chat documents directly.

---

## ChatMessage

Firestore collection: `chats/{chatId}/messages/{messageId}`

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID |
| `chatId` | String | Parent chat ID |
| `senderId` | String | UID of the sender |
| `type` | String | "text", "image", or "voice" |
| `text` | String? | Present when type=text, or as caption for images |
| `mediaUrl` | String? | Present when type=image or type=voice (Storage URL) |
| `createdAt` | Timestamp | UTC, use `createdAt` not `sentAt` |

Firestore rules: message create requires `text OR mediaUrl` (not both mandatory).

Field name is `createdAt` (not `sentAt`), aligns with all other collections.

---

## Review

Firestore collection: `reviews/{reviewId}`

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID |
| `bookingId` | String | Booking this review belongs to |
| `reviewerId` | String | UID of the author |
| `revieweeId` | String | UID of the person being reviewed |
| `reviewerRole` | String | "client" or "provider" |
| `rating` | int | 1 to 5 |
| `comment` | String? | Free text |
| `categoryId` | String? | Service category, captured from the booking at review time. Null on legacy reviews |
| `hidden` | bool? | Moderation verdict, written ONLY by `hideReview` / `unhideReview`. **Absent means visible**, which is how the historical corpus reads |
| `createdAt` | Timestamp | UTC |

Reviews are bilateral: after `done`, both the client and provider can leave a review.
One review per (bookingId, reviewerRole) pair, enforced by rules.

**`hidden` is read-only on the client.** It is deliberately absent from the Dart
serializer: the `create` rule on `reviews` carries no field allowlist, so a client
able to write the key could stamp or clear its own moderation flag. The app reads
it and filters `watchForUser` and `watchRecentForUser`; `watchForBooking` is NOT
filtered, because `hasReviewedProvider` uses it to know whether a review already
exists and hiding one there would offer the form again into a refused write.

**Not a security boundary.** `firestore.rules` still allows any signed-in account
to read a hidden review directly. Tightening that needs a moderator exemption plus
emulator tests, and is tracked separately.

`reviewerRole` is written by the client and constrained by no rule. It is fine for
choosing a notification audience, and must never decide a publication: the server
resolves the author's role from the BOOKING (see `provider_rating.ts`).

---

## ProviderTrust : `provider_trust/{uid}`

Public projection of a provider's identity verification. World-readable,
`write: if false` for every client including the provider it describes: it is
derived by the decision transaction (Admin SDK) and never typed by hand.

| Field | Type | Notes |
|---|---|---|
| `identityStatus` | `'verified' \| 'pending'` | Absent document = not verified. A refusal is publicly indistinguishable from never having submitted |
| `updatedAt` | timestamp | |

Owned end to end by the identity subsystem, which DELETES the document on
reject and on revoke. Nothing whose lifecycle is the ACCOUNT's may live here.

## ProviderRating : `provider_ratings/{uid}`

Public rating aggregate of a provider. World-readable, because a client reads
it before choosing; `write: if false` for everyone, because a reputation the
subject can type is not a reputation.

| Field | Type | Notes |
|---|---|---|
| `ratingSum` | int | Sum of the ratings that count |
| `ratingCount` | int | How many. Below 3 the app shows "Nouveau" rather than an average |
| `updatedAt` | timestamp | |

A review counts only when its author is the CUSTOMER of the booking, which the
BOOKING establishes: `reviewerRole` is written by the client, no rule
constrains it, and it is absent from historical reviews. Hidden reviews do not
count, and moderation moves the aggregate in real time.

Deliberately separate from `provider_trust`: that document is deleted on an
identity refusal, which would take a provider's whole reputation with it.

Companion register `rating_events/{reviewId}` holds `{ counted }` for
idempotency. Closed to every client and NEVER purged: unlike
`processed_events`, the backfill's safety depends on it being permanent.

Moderation (`hideReview`, `unhideReview`, `deleteReview`) writes the review, the
aggregate, the register and the `admin_logs` entry in ONE transaction. It has
to: the backfill only ever COUNTS, so a decrement lost between two transactions
is a drift no replay can repair. Every transition is decided on the recorded
`counted` state, never by re-evaluating the predicate, because an unhide reads a
review that is still `hidden`, and a hide landing before the backfill would
subtract from an aggregate that never held the review.

The predicate itself exists twice, in `functions/src/provider_rating.ts` and in
`scripts/rating_predicate.py`. `shared/rating-parity-cases.json` is the single
table of cases both are tested against, so a divergence fails a test instead of
silently making the aggregate disagree with what a replay computes.

## PhoneShare

Firestore collection: `bookings/{bookingId}/phoneShares/{uid}`

| Field | Type | Notes |
|---|---|---|
| `phone` | String | E164 format |
| `createdAt` | Timestamp | UTC |

Document ID is the UID of the user whose phone is shared.
Readable only when booking status is `accepted` or beyond.

---

## Report

Firestore collection: `reports/{reportId}`

| Field | Type | Notes |
|---|---|---|
| `id` | String | Document ID |
| `reporterId` | String | UID of the reporting user |
| `targetType` | String | "user", "service", "message" |
| `targetId` | String | ID of the reported resource |
| `reason` | String | Free text |
| `status` | String | "open", "resolved", "dismissed" |
| `createdAt` | Timestamp | UTC |

---

## Notification

Firestore collection: `notifications/{uid}/items/{notifId}`

| Field | Type | Notes |
|---|---|---|
| `type` | String | See notification types below |
| `title` | String | Notification title |
| `body` | String | Notification body |
| `bookingId` | String? | Related booking |
| `chatId` | String? | Related chat |
| `read` | bool | Read flag |
| `createdAt` | Timestamp | UTC |

Notification types: `new_message`, `booking_accepted`, `booking_rejected`, `booking_in_progress`, `booking_done`, `booking_reminder`

---

## Enums summary

```
BookingStatus : requested | accepted | in_progress | done | rejected | cancelled
UserRole      : customer | provider | admin   (technical auth role, not UI mode)
ActiveMode    : client | provider              (UI switch, stored on AppUser)
MessageType   : text | image | voice | system
PriceType     : hourly | fixed
Country       : FR | SN
ReviewerRole  : client | provider
TargetType    : user | service | message       (for reports)
ReportStatus  : open | resolved | dismissed
CategoryId    : menage | plomberie | jardinage | electricite | peinture | bricolage | gardeEnfants
```

---

## PhoneShare access rule

PhoneShare documents are readable by booking participants when:
```
booking.status ∈ { accepted, in_progress, done }
```
Not when: `requested`, `rejected`, `cancelled`.

Sharing is voluntary and confirmed: a participant shares their own account
number after a confirmation sheet, only while `status ∈ { accepted,
in_progress }`. The sharer can delete their document at any time, after
`done` too; nobody else but an admin can.

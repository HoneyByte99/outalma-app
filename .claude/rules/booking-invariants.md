# Booking Invariants

## Canonical statuses

```
requested   → client created, awaiting provider
accepted    → provider accepted, chat unlocked
in_progress → service underway
done        → service completed, reviews unlocked
rejected    → provider rejected
cancelled   → cancelled before accept
```

## State machine

```
requested → accepted     (provider: acceptBooking)
requested   → rejected     (provider: rejectBooking)
requested   → cancelled    (client OR provider: cancelBooking)
accepted    → in_progress  (provider: markInProgress)
accepted    → cancelled    (client OR provider: cancelBooking, with reason)
in_progress → done         (client: confirmDone)
in_progress → cancelled    (client OR provider: cancelBooking, with reason)
requested   → cancelled    (system: expireStaleRequests, slot passed unanswered)
requested   → cancelled    (system: onServiceDeleted, the listing was deleted)
```

No other transitions are valid. A booking may be cancelled by either party
while it is still active (requested, accepted or in_progress); cancellation
after acceptance records `cancelReason` + `cancelledBy`. `done`, `rejected`
and `cancelled` are terminal.

## Rules

- Client creates booking requests via `createBooking()`.
- Provider accepts or rejects via `acceptBooking()` / `rejectBooking()`.
- Either party can cancel via `cancelBooking()` while status ∈ {requested, accepted, in_progress}; an optional reason is stored.
- Provider triggers `in_progress` via `markInProgress()`, at the earliest one hour before `scheduledAt` (any time when the booking has none).
- An unconfirmed `in_progress` booking is closed by the system 48h after the later of `startedAt` and `scheduledAt` (`autoCloseStaleBookings`, `autoClosed: true`); the client is reminded at 24h to confirm or report.
- A `requested` booking whose `scheduledAt` has passed cannot be accepted; `expireStaleRequests` cancels it (`cancelledBy: "system"`, `cancelReason: "expired"`) and tells both parties.
- Deleting a listing cancels its `requested` bookings (`cancelledBy: "system"`, `cancelReason: "service_removed"`) and tells both parties; an accepted or started booking goes on, and the app shows « Annonce supprimée » in place of the title.
- `rejectBooking()` takes an optional reason for the client (`rejectReason`).
- Client confirms completion via `confirmDone()`.
- Chat is created only by `acceptBooking()` (never exists for a booking cancelled/rejected while still `requested`). If a booking is cancelled AFTER acceptance, the chat remains readable to participants as history and becomes read-only (no new message, rules-enforced), as after `done`.
- Phone number (PhoneShare) is readable by participants when `status ∈ {accepted, in_progress, done}`. Sharing is voluntary, confirmed, and only while `accepted` or `in_progress`; the sharer can withdraw it at any time. A blocked pair (either direction) cannot read each other's share.
- Reviews are bilateral: after `done`, both client and provider can leave a review.
- All status transitions are server-authoritative (Cloud Functions only).
- Dart, Firestore documents, Firestore rules, and TypeScript must use identical status strings.

## Non-negotiable

If any booking contract is ambiguous between layers, stop and align to
`docs/domain-model-canonical.md` before building further.

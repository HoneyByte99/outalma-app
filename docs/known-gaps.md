# Known gaps — logic inconsistency audit (2026-06-12)

Full-codebase audit of client/provider logic asymmetries (Flutter, Cloud Functions,
Firestore rules). Items are removed as they are fixed; re-date the file when a new
audit replaces it.

## Resolved 2026-06-12 (✅ deployed)

The provider-journey plan (Batches 1–5 below) was implemented and the
**Firestore rules + Cloud Functions were deployed to `outalmaservice-d1e59` on
2026-06-12** (build `1.0.0+23` to TestFlight). Server-authoritative behaviour is
live.

Latest deploy: **2026-12-06**, indexes, Firestore and Storage rules and all
functions (new: `expireStaleRequests`). Build `1.0.0+39` went to TestFlight the
same evening, about an hour after the rules. Builds older than 39 can no longer write reviews (the rules now
require `reviewerRole` and a server `createdAt`). Builds 37 and 39 were built
with a demo `firebase_options.dart` and reach no backend (no listings, no
sign-in); build `1.0.0+40`, uploaded the same night, carries the production
config and replaces them. A normal build now refuses demo options at start.
Build `1.0.0+41` (2026-12-07) adds the sign-up fixes: the account country
follows the dial code (or the device region for email), the phone field opens
on +221 on a phone set to Senegal.

`verifyPhoneOtpAndSignIn` and `verifyPhoneOtpAndSignUp` were deployed on
2026-12-07 (sign-up ticket, existing number signed in from sign-up): a number
verified on the sign-in screen creates its account without a second code.

- **Batch 1 — Provider journey.** Provider inbox now has a Completed tab
  (`providerCompletedBookingsProvider`) listing done/rejected/cancelled bookings;
  this unlocks the provider→client review flow (shared `BookingDetailPage`, review
  section is bilateral). A `RatingSummary` widget surfaces the client's rating +
  review count on inbox cards and on the booking detail (provider viewer).
- **Batch 2 — Blocking = coupure totale.** `createBooking` refuses a blocked pair
  (either direction); the `reviews` create rule refuses a blocked pair;
  `discoverableServicesProvider` hides a blocked provider's services from search.
- **Batch 3 — Notifications.** `approveService`/`rejectService` notify the provider
  (audience: provider); new `onReviewCreated` trigger notifies the reviewee;
  booking reminders carry a `{type, bookingId}` push payload; `suspendProvider`
  notifies the provider; tapping a notification switches `activeMode` to the
  notification's audience before navigating.
- **Batch 4 — Booking/service UI.** A service can only be published with an active,
  non-suspended provider profile (services rule `publishAllowed()` + a friendly
  client-side guard). Inbox cards show a chat shortcut for any booking with a chat
  (active or completed).
- **Batch 5 — Contract debt.** `_providerToFirestore` no longer rewrites moderation
  fields on update (create vs update split); `_bookingToFirestore` now serializes
  `cancelReason`/`cancelledBy`.

### Round 2 — field-testing feedback (2026-06-12, deployed with the above)

- **Reservation safety (server).** `createBooking` now rejects an address outside
  the service's intervention zones (haversine), and rejects a slot overlapping
  (±60 min) an existing non-terminal booking. Services rule whitelists `categoryId`
  to the 7 catalogue categories (also closes the old #16).
- **Working hours + free slots.** `ProviderProfile.workingHourStart/End` (default
  8–18); the client booking step offers only free slots (working hours − blocked −
  past) as chips instead of a free time picker. No more 4am requests. The calendar
  greys out days with no free slot and a slot is required (2026-12-06).
  Booked hours are not hidden: Firestore rules let a client read only their own
  bookings, so the old client-side filter never saw the provider's agenda. The
  server refuses a taken slot (`BOOKING_SLOT_TAKEN`) and the sheet asks for
  another hour.
- **Lazy onboarding.** Dashboard shows a non-blocking "complete your profile" nudge
  when bio/serviceArea are missing (instead of a blocking "activate" on a missing
  doc) — fixes "I can accept missions but the app says activate your profile".
- **Service cards.** Moderation `status` is read into the model and shown as an
  icon+colour badge (pending/rejected/online/offline). Inbox CTA "Open chat" →
  "More details". Lingering photo-removed snackbar fixed (cleared on dispose).
- **Chat images** bounded to 1024×1024 @ q80 on every platform.
- **Trust.** MarketplaceDisclaimer at booking, service detail and onboarding.
- **a11y.** Icon-first category chips.
- **RGPD.** Self-service export replaced by a `requestDataExport` request
  (`data_export_requests` collection, admin-fulfilled by email).

## Still open

- **Rating farming between colluding accounts (P1, audit F7).** `provider_ratings` counts every review a client leaves a provider, so two accounts can still stack 5 stars over several real-looking bookings. Since 2026-12-06 it takes more than minutes: a start opens one hour before the slot, the review window needs `done`, an expired request cannot be accepted, and each review carries the server's time. The fix still open: count one review per (client, provider) pair, the latest, in the aggregate and its Python parity cases, then require a verified phone for a review to count.

- **#12 (P2, minor) Cancellation UX.** At `requested` the provider terminates via
  *reject* and the client via *cancel* (both terminal — adequate). After acceptance,
  cancel for either role is an app-bar icon rather than a primary button. Acceptable
  for MVP; revisit if users miss it.
- **Wolof locale (P2).** App is FR/EN only. Icon-first affordances were added for
  low-literacy users, but a `wo` locale needs real translation content from a Wolof
  speaker (not machine output) — left for a dedicated translation pass.
- **Admin export fulfilment (P2).** `requestDataExport` files the request;
  compiling + emailing the export from the admin dashboard (and the email provider
  wiring) is still to be built on the admin side.

## Verified healthy (no need to re-audit)

- Start tied to the appointment (2026-12-06): markInProgress refuses a start more than one hour before `scheduledAt`, the app greys out Démarrer until then and says when it opens, and the auto-close waits 48h after the later of start and appointment.
- Appointment times (2026-12-06): picked, shown and reminded at Dakar time, the service location's clock (Senegal only), on any device; event times show in the device zone. Before, a device in Paris stored 10:00 as 09:00 UTC and showed message times in UTC.

- Notifications stay useful (2026-12-07): a conversation keeps a single unread notification, refreshed with the latest message (`upsertMessageNotification`), and it disappears once the thread is open. Tapping a notification lands on its target (chat, booking at `/booking/:id`, dashboard) after switching mode if needed, or says the target is gone. A notification can be swiped away, « Tout effacer » clears a tab after confirmation, and `purgeOldNotifications` deletes every day the read ones older than 30 days and all of them after 90. `scripts/clean-notifications.js` applies the same rules to existing data (dry run by default).
- Deleted listings (2026-12-07): onServiceDeleted cancels the listing's waiting requests on behalf of the system (`cancelReason: "service_removed"`) and tells both sides; accepted and started bookings go on, every booking screen reads « Annonce supprimée » instead of a blank title. The app has no delete button yet (a provider pauses a listing), so this covers the console, the admin and the owner rule.
- Discovery shows the same four MVP categories as the dashboard (2026-12-07): the home used to list jardinage or plomberie listings their owner could not see on their own dashboard. A provider's public profile follows the same rule, the listing form only offers the four (`config/pricing.boundedCategories`), and category names follow the app language everywhere. Every screen that names a booking's listing (calendar and chat included) reads « Annonce supprimée » once it is gone. A listing or account notice (approved, refused, suspended) opens the provider dashboard instead of nothing.
- Session edge cases (2026-12-07): a session whose account is gone or refused by the rules is signed out instead of leaving a guest screen with an email banner; the splash waits for the session; sign-in always has a way out; sign-out returns to the public home; signed-out lists emit an empty value so no account sees the previous one's data. A sign-in or sign-up screen pushed from the home leaves for the home (or the page that asked for an account) once the session opens, since go_router does not redirect a pushed route; the email and password then go to Apple Passwords (`webcredentials` on the web.app domain). Saving was checked on the simulator; filling from Passwords needs a device build, as simulator builds carry no entitlements.
- Unanswered requests (2026-12-06): acceptBooking refuses a request past its slot and expireStaleRequests cancels it on behalf of the system (`cancelledBy: "system"`, `cancelReason: "expired"`), telling both parties. The inbox lists requests by appointment.
- Auto-close is visible (2026-12-06): a reminder reaches the client 24h after the start, the 48h close says it was automatic in both notifications, and the timeline reads « Clôturée automatiquement ». A refusal asks first and may carry a word to the client (`rejectReason`).
- Reputations per role (2026-12-06): a client's reputation and a provider's public review list only use reviews written from the other side (`reviewerRole`, now rule-checked), so praise earned as a provider never stands for a client and the provider list matches its aggregate.
- Reviews (2026-12-06): the create rule allows only the app's fields, the server's time, a comment of 1000 characters at most, the author's real side, and closes 14 days after `doneAt`.
- Booking state machine aligned across Dart / TypeScript / rules / docs.
- Phone share correctly gated to `accepted/in_progress/done`; the shared number must be the sharer's own (rules), and `users/{uid}` is no longer readable by other accounts (2026-12-06).
- Phone share is confirmed in a sheet, can be withdrawn by its sharer at any time, and can no longer be created after `done` (rules and UI, 2026-12-06). A number already seen may of course have been noted by the other party.
- Chat becomes read-only after `done` or a cancellation after acceptance (rules and banner, 2026-12-06); chat only created by `acceptBooking`.
- Message rules (2026-12-06): a new message has the app's exact fields, type text, image or voice (no `system` from a client), `createdAt` set by the server, empty `readBy`, not edited nor deleted; a read receipt only adds the reader.
- Blocking cuts the phone share (2026-12-06): a blocked pair, either direction, can no longer read each other's share; each still reads its own, and only admins list shares. Blocking does not cancel the booking (owner's call).
- Review duplicate prevention (deterministic `{bookingId}_{reviewerId}` id) and
  `done`-only window are server-enforced and symmetric.
- Account deletion (RGPD) cleans both modes' data.
- Booking lifecycle notifications (requested/accepted/rejected/cancelled/
  in_progress/done) are complete, push + in-app, with correct tab audience.
- All "Critical known risks" from the pre-rewrite CLAUDE.md (model/enum
  mismatches, missing repositories, no navigation, no notifications) are fixed.

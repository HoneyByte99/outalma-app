# Test accounts in production

Since 2026-12-07 the production project `outalmaservice-d1e59` holds only seed
accounts (`@outalma.test`, `@outalma-test.dev`) and three admin accounts. Every
other account and its data were deleted that day.

Passwords: `DEFAULT_PASSWORD` and `TEST_PASSWORDS` in
`scripts/seed-test-2026.js`, which sets them on every seed account.

| Account | Role | What to test |
| --- | --- | --- |
| client1@outalma.test | client | requests waiting, a start due within the hour, a job to confirm, a finished job to review, a cancelled booking, chats, notifications |
| client2@outalma.test | client | the same with other providers, a refused and an expired request |
| provider1@outalma.test | provider | two requests to answer, a start open now, a job in progress, a review to leave |
| provider2@outalma.test | provider | a request for tomorrow, a finished job to review, jardinage and peinture services |
| provider3@outalma.test | provider | a job in two days, a refused request, reviews received, plomberie and électricité services |
| provider4@outalma.test | provider | a request, a job in progress, a cancelled booking |
| seed.user.01 to 20@outalma-test.dev | providers and clients | older history (2025 and 2026), catalogue in Dakar |
| admin.test@, mod.test@outalma-test.dev | admin, moderator | admin dashboard |

The dated bookings (`t26_` ids) are placed around the day the script runs. To
get fresh ones, delete the `t26_` documents and run it again:

```bash
node scripts/seed-test-2026.js --dry-run
node scripts/seed-test-2026.js
```

The `seed.user.*` accounts carry admin and moderator claims; anyone with the
seed password is therefore an admin in production.

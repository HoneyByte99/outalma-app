# Test accounts in production

Since 2026-12-07 the production project `outalmaservice-d1e59` holds only seed
accounts and three real admin accounts. Every other account and its data were
deleted that day.

Every seed signs in by email as `prenom.nom@outalma.test`, whatever its role.
Passwords: `DEFAULT_PASSWORD` and `TEST_PASSWORDS` in
`scripts/seed-test-2026.js`, which sets them.

## What every seed account has

One account works in both modes, so each of the 26 seeds has:

- a complete profile (gender, photo, a fictitious phone in the ARCEP fiction
  range `+33 6 39 98` when it had none) and an active provider profile;
- at least two published services in Dakar, all in the four categories the MVP
  shows (ménage, repassage, cuisine, garde d'enfants);
- as a client, eight bookings spread over 2026 with seven providers: mostly
  done with reviews both ways, some cancelled before or after acceptance, some
  refused;
- right now: a request waiting for its provider, an accepted booking in the
  coming days, a job finished three days ago and still to review, and for one
  account in three a job in progress to confirm;
- as a provider, the mirror of the above from the accounts next to it: requests
  to answer, jobs to start, reviews received and a public rating;
- chats with messages for every accepted booking, and notifications.

## Accounts

| Account | Notes |
| --- | --- |
| sophie.martin@, mamadou.diallo@, marie.leclerc@, ahmed.sow@, pierre.dubois@, fatou.ndiaye@ | also hold the `t26_` scenarios: a start open within the hour, an expired request, a refusal with a reason |
| moussa.diallo@, astou.sarr@, bineta.sy@, aminata.traore@, cheikh.mbaye@, mariama.bah@, ousmane.diop@, rokhaya.sarr@, abdoulaye.fall@, ndeye.cisse@, mamadou.kouyate@, aissatou.barry@ | older catalogue and 2025 history as well |
| lamine.diouf@, bintou.konate@, seydou.coulibaly@, marieme.thiam@, khadija.diallo@, oumar.balde@, awa.camara@, thomas.lefevre@ | long client history from the first seeds |
| admin@, moderateur@ | admin and moderator claims, no profile |

All on `@outalma.test`. The twenty accounts of the first seeds (from
moussa.diallo to thomas.lefevre) still carry admin and moderator claims.

## Re-running

The dated bookings are placed around the day the script runs. The script never
rewrites an existing document: to get fresh dates, delete the `t26_` and `h26_`
bookings (with their `chat_` chats and reviews) and run it again. Each run also
brings older seeds in line: a listing in a hidden category moves to an MVP one,
a booking gets its own provider's listing, an address, the dates of its status
and a chat once accepted, a review gets the right category. Provider ratings are
rebuilt from the reviews on every run.

```bash
node scripts/seed-test-2026.js --dry-run
node scripts/seed-test-2026.js
```

The local emulators have their own seed and accounts, see
docs/local-emulators.md.

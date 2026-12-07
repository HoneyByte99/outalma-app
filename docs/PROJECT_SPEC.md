# Outalma — Spec MVP

Marketplace de services à domicile (client ↔ provider), une seule app, France + Sénégal.
Les prestations ont lieu au Sénégal (décision du 6 décembre 2026) : un rendez-vous se donne à l'heure de Dakar, quel que soit le fuseau du téléphone.
Cibles : Android, iOS, Web — même codebase Flutter.
Scope MVP : 100-1 000 users. Pas de paiement intégré.

---

## 0. Décisions produit (non négociables)

1. **Un compte, deux modes.** Un utilisateur peut être client et provider. Switch UI persistant façon Turo. L'`activeMode` est stocké sur le profil user.

2. **Machine d'état booking stricte.**
   ```
   requested → accepted    (provider: acceptBooking)
   requested → rejected    (provider: rejectBooking)
   requested → cancelled   (client OU provider: cancelBooking)
   accepted  → in_progress (provider: markInProgress, au plus tôt une heure avant scheduledAt)
   accepted  → cancelled   (client OU provider: cancelBooking, motif facultatif)
   in_progress → done      (client: confirmDone ; ou système 48 h après max(startedAt, scheduledAt))
   in_progress → cancelled (client OU provider: cancelBooking, motif facultatif)
   requested   → cancelled (système : expireStaleRequests, créneau passé sans réponse)
   ```
   Une réservation s'annule par l'un ou l'autre tant qu'elle est active (`requested`, `accepted`, `in_progress`) ; l'annulation enregistre `cancelledBy` et, s'il est donné, `cancelReason`. Une demande dont le créneau est passé ne peut plus être acceptée ; le système l'annule (`cancelledBy: "system"`, `cancelReason: "expired"`) et prévient les deux parties. Il annule de même les demandes d'une annonce supprimée (`cancelReason: "service_removed"`) ; une réservation déjà acceptée continue. Un refus peut porter un mot pour le client (`rejectReason`). 24 h après le début d'une prestation non confirmée, le client reçoit un rappel (confirmer ou signaler) ; à 48 h elle est clôturée (`autoClosed`), et les notifications et le suivi le disent. `done`, `rejected` et `cancelled` sont terminaux. Pas d'autre transition directe.

3. **Chat booking-gated.** Pas de messagerie libre. Un chat est créé uniquement par `acceptBooking()` : il n'existe donc pas pour une demande rejetée ou annulée avant acceptation. Après `done` ou une annulation postérieure à l'acceptation, il reste lisible par les participants comme historique, en lecture seule.

4. **Téléphone privé (BlaBlaCar).** Le numéro n'est jamais public. Une fois le booking `accepted`, chaque participant peut choisir de partager le sien, après confirmation, tant que la prestation n'est pas terminée ; il peut le retirer à tout moment. Un numéro partagé reste lisible par l'autre participant, `done` compris.

5. **Server-authoritative.** Toutes les transitions de statut passent par Cloud Functions. Le client ne peut jamais écrire `status` directement.

6. **Reviews bilatérales.** Après `done`, le client note le provider ET le provider note le client. Chaque booking génère au plus 2 reviews.

---

## 1. UX Pillars

- **Uber (simplicité)** : 3 étapes max pour booker — service → créneau + adresse + message → envoyer.
- **BlaBlaCar (confiance)** : profil + avis + contact unlock après accept + reporting.
- **Turo (switch mode)** : un switch clair "Mode Client / Mode Provider" dans l'app.
- **Map utile** : affichage distance + zone de service, pas de suivi live en MVP.
- **Accessibilité Sénégal** : UX extrêmement simple pour des utilisateurs peu alphabétisés. Messages vocaux et images dans le chat.

---

## 2. Modules MVP

### Client
- Auth + profil (email + mot de passe, mot de passe oublié)
- Browse / Search services (catégories avec icônes, liste, filtre par localisation)
- Localisation Uber Eats-style : pill dans l'AppBar, autocomplete Places API, rayon configurable, favoris sauvegardés
- Service detail + zones de service (multi-zones avec lat/lng/rayon)
- Créer une demande de booking (date structurée `scheduledAt` + adresse autocomplete + message libre)
- Détection de conflits (bookings existants + créneaux bloqués du provider)
- Suivi booking (timeline de statuts) + annulation tant que la réservation est active (motif facultatif après acceptation)
- Mini calendrier des bookings en cours (TableCalendar 2 semaines)
- Chat (après accept uniquement) : texte, images (galerie + caméra), messages vocaux
- Laisser un avis (après done)

### Provider
- Activation du mode provider (sans validation externe)
- CRUD services (photos, multi-zones d'intervention, prix)
- Inbox de demandes + accept/reject avec notifications
- Marquer un booking en cours (in_progress)
- Calendrier provider (TableCalendar, vue mois ou 2 semaines) avec le nombre de rendez-vous par jour (pastille teal) + créneaux bloqués (signe rouge, sans nombre)
- Gestion des créneaux bloqués (1-7 jours, avec raison optionnelle)
- Gestion bookings (actifs + historique)
- Chat (par booking) : texte, images, vocaux
- Laisser un avis sur le client (après done)

### Admin (panel web séparé — voir `docs/admin/`)
- Dashboard : compteurs bookings, reports, providers, services
- Gestion utilisateurs et providers (suspension)
- Modération signalements
- Modération messages chat
- Gestion catégories de services
- Gestion rôles admin/moderator
- Voir `docs/admin/admin-spec.md` pour le détail

---

## 3. Flows

### Flow client (happy path)
```
Browse/Search (localisation + catégorie)
  → Service detail
  → Booking request (date + adresse + message)
  → [CF] createBooking → status=requested
  → Attente réponse provider (notif push)
  → [CF] acceptBooking → status=accepted + chat créé
  → Chat ouvert (texte/image/vocal) + contact déverrouillé
  → [CF] markInProgress → status=in_progress
  → [CF] confirmDone → status=done
  → Laisser un avis
```

### Flow provider
```
Inbox (notif push nouvelle demande)
  → Voir demande + calendrier
  → acceptBooking() ou rejectBooking()
  → (si accept) Chat + coordonnées client visibles
  → Marquer "en cours" → markInProgress()
  → Client confirme done → status=done
  → Laisser un avis sur le client
```

---

## 4. Schéma Firestore

### `service_types/{categoryId}`
Collection de référence — définit les catégories de services autorisées. Document ID = valeur de `categoryId`.

| Champ | Type | Notes |
|---|---|---|
| `label` | String | Nom affiché (ex: "Ménage") |
| `active` | bool | Si `false`, la catégorie n'est plus proposable |
| `sortOrder` | int | Ordre d'affichage |
| `createdAt` | Timestamp | UTC |

### `users/{uid}`
| Champ | Type | Notes |
|---|---|---|
| `displayName` | String | Nom public |
| `email` | String | Sync depuis Firebase Auth (vide pour les comptes créés via OTP téléphone) |
| `photoPath` | String? | URL HTTPS de téléchargement de la photo importée, et non un chemin Storage. Le nom est un abus de langage historique, corrigé ici le 2026-09-02. |
| `phoneE164` | String? | Privé — jamais exposé publiquement |
| `country` | String | "FR" ou "SN" |
| `activeMode` | String | "client" ou "provider" |
| `pushToken` | String? | Token FCM pour les notifications |
| `gender` | String? | "male" ou "female", déclaré à l'inscription. Null pour un compte antérieur au champ. |
| `avatarId` | String? | Avatar illustré choisi dans le catalogue, par exemple `human_afro1_t2`. Jeton opaque résolu par `AvatarCatalog.parse`, jamais un chemin. Ordre d'affichage : photo, puis avatar, puis initiales. |
| `createdAt` | Timestamp | UTC |

### `providers/{uid}`
Même UID que `users/{uid}`. Créé quand l'utilisateur active le mode provider.

| Champ | Type | Notes |
|---|---|---|
| `bio` | String? | Présentation courte |
| `serviceArea` | String? | Ville ou zone d'intervention |
| `active` | bool | Profil provider actif |
| `suspended` | bool | Mis par admin — désactive le provider |
| `createdAt` | Timestamp | UTC |

### `providers/{uid}/blocked_slots/{slotId}`
Créneaux pendant lesquels le provider est indisponible.

| Champ | Type | Notes |
|---|---|---|
| `date` | Timestamp | Début de la période (stocké en UTC noon) |
| `endDate` | Timestamp? | Fin de la période. Si null = journée entière |
| `reason` | String? | Raison optionnelle ("Congé", "RDV perso"...) |
| `createdAt` | Timestamp | UTC |

### `services/{serviceId}`
Lecture publique.

| Champ | Type | Notes |
|---|---|---|
| `providerId` | String | UID du provider |
| `categoryId` | String | Voir catégories ci-dessous |
| `title` | String | Titre du service |
| `description` | String? | Description complète |
| `photos` | List\<String\> | Chemins Firebase Storage |
| `priceType` | String | "hourly" ou "fixed" |
| `price` | int | En centimes |
| `published` | bool | Seuls les services publiés sont visibles |
| `serviceZones` | Array\<Map\> | Zones d'intervention `[{label, lat, lng, radiusKm}]` |
| `createdAt` | Timestamp | UTC |
| `updatedAt` | Timestamp | UTC |

**Catégories MVP (valeurs de `categoryId`) :**
- `menage` — Ménage & entretien
- `plomberie` — Plomberie
- `jardinage` — Jardinage & extérieur
- `electricite` — Électricité
- `peinture` — Peinture
- `bricolage` — Bricolage & montage
- `gardeEnfants` — Garde d'enfants

Les catégories sont contrôlées par la collection `service_types/`. Pas de catégorie libre — c'est l'admin qui définit les types de service disponibles.

### `bookings/{bookingId}`
Collection racine (pas de sous-collection).

| Champ | Type | Notes |
|---|---|---|
| `customerId` | String | UID du client |
| `providerId` | String | UID du provider |
| `serviceId` | String | Référence au service |
| `status` | String | Voir machine d'état section 0 |
| `requestMessage` | String | Message libre du client |
| `scheduledAt` | Timestamp? | Date/heure structurée du RDV (remplace `schedule` freeform) |
| `schedule` | Map? | Legacy — créneau freeform (conservé pour rétrocompatibilité) |
| `addressSnapshot` | Map? | Adresse du client au moment du booking. Contient `address` (string) et optionnellement `lat`/`lng` (doubles) issus de Google Places, utilisés pour afficher la distance et un bouton itinéraire dans la page de détail. |
| `chatId` | String? | Défini par `acceptBooking()` |
| `reminded24h` | bool | Flag pour le reminder 24h avant |
| `reminded1h` | bool | Flag pour le reminder 1h avant |
| `createdAt` | Timestamp | UTC |
| `acceptedAt` | Timestamp? | Défini par `acceptBooking()` |
| `rejectedAt` | Timestamp? | Défini par `rejectBooking()` |
| `cancelledAt` | Timestamp? | Défini par `cancelBooking()` |
| `cancelledBy` | String? | uid de la partie qui a annulé, défini par `cancelBooking()`, ou `"system"` pour une demande expirée |
| `cancelReason` | String? | Motif facultatif (500 caractères au plus), défini par `cancelBooking()` ; `"expired"` pour une demande expirée, `"service_removed"` pour une annonce supprimée |
| `rejectReason` | String? | Mot facultatif au client (500 caractères au plus), défini par `rejectBooking()` |
| `startedAt` | Timestamp? | Défini par `markInProgress()` |
| `doneAt` | Timestamp? | Défini par `confirmDone()` ou par la clôture automatique |
| `autoClosed` / `closedBy` | bool / String | Posés par `autoCloseStaleBookings` (`closedBy: "system"`) |
| `doneReminderSentAt` | Timestamp? | Rappel « confirmez ou signalez » envoyé au client, 24 h après le début |

### `chats/{chatId}`
Créé exclusivement par `acceptBooking()`. ID dérivé : `chat_{bookingId}`.

| Champ | Type | Notes |
|---|---|---|
| `bookingId` | String | Booking parent |
| `participantIds` | List\<String\> | [customerId, providerId] |
| `customerId` | String | Dénormalisé pour queries |
| `providerId` | String | Dénormalisé pour queries |
| `createdAt` | Timestamp | UTC |
| `lastMessageAt` | Timestamp? | Mis à jour à chaque message |

### `chats/{chatId}/messages/{messageId}`
| Champ | Type | Notes |
|---|---|---|
| `chatId` | String | Dénormalisé pour éviter les requêtes parent |
| `senderId` | String | UID de l'expéditeur |
| `type` | String | "text", "image" ou "voice" |
| `text` | String? | Présent si type=text (ou caption pour image) |
| `mediaUrl` | String? | URL Storage si type=image ou type=voice |
| `createdAt` | Timestamp | UTC |

### `reviews/{reviewId}`
| Champ | Type | Notes |
|---|---|---|
| `bookingId` | String | Booking concerné |
| `reviewerId` | String | UID de l'auteur |
| `revieweeId` | String | UID de la personne notée |
| `reviewerRole` | String | "client" ou "provider" |
| `rating` | int | 1 à 5 |
| `comment` | String? | Texte libre, 1000 caractères au plus |
| `categoryId` | String? | Catégorie du service noté |
| `hidden` | bool | Toujours `false` à la création ; seul un admin le passe à `true` |
| `createdAt` | Timestamp | Heure du serveur (la règle exige `request.time`) |

Un booking génère au plus 2 documents review (un par sens). La règle n'accepte que ces champs, un `reviewerRole` conforme au côté de l'auteur dans la réservation, et ferme les avis 14 jours après `doneAt`.

### `bookings/{bookingId}/phoneShares/{uid}`
| Champ | Type | Notes |
|---|---|---|
| `phone` | String | Format E164 |
| `createdAt` | Timestamp | UTC |

L'ID du document est le UID de l'utilisateur dont le numéro est partagé.
Lisible par les participants dès que `status ∈ {accepted, in_progress, done}`.
Le partage est volontaire et confirmé : création seulement en `accepted` ou `in_progress`, retrait par son auteur à tout moment.

### `reports/{reportId}`
| Champ | Type | Notes |
|---|---|---|
| `reporterId` | String | UID du signaleur |
| `targetType` | String | "user", "service" ou "message" |
| `targetId` | String | ID de la ressource signalée |
| `reason` | String | Texte libre |
| `status` | String | "open", "resolved" ou "dismissed" |
| `createdAt` | Timestamp | UTC |

### `notifications/{uid}/items/{notifId}`
Notifications in-app par utilisateur.

| Champ | Type | Notes |
|---|---|---|
| `type` | String | "new_message", "booking_accepted", "booking_rejected", "booking_in_progress", "booking_done", "booking_reminder" |
| `title` | String | Titre de la notification |
| `body` | String | Corps de la notification |
| `bookingId` | String? | Booking concerné |
| `chatId` | String? | Chat concerné |
| `read` | bool | Marquée comme lue |
| `createdAt` | Timestamp | UTC |

---

## 5. Modèle de sécurité

Deny-by-default. Règles complètes dans `firebase/firestore.rules`.

| Collection | Règle |
|---|---|
| `users` | Lecture/écriture = soi-même ou admin |
| `providers` | Lecture publique ; écriture = soi-même ou admin |
| `providers/blocked_slots` | Lecture/écriture = provider owner |
| `services` | Lecture publique ; écriture = provider owner ou admin |
| `service_types` | Lecture publique ; écriture = admin |
| `bookings` | Lecture = participants ou admin ; **statut non modifiable par le client** — Cloud Functions seulement |
| `chats` | Lecture/écriture = participants ou admin ; création par Cloud Function uniquement |
| `chats/messages` | Lecture = participants ; création = participant authentifié (senderId = uid), réservation ni terminée ni annulée, champs de l'app seulement, type text, image ou voice, `createdAt` = heure serveur, `readBy` vide ; text OU mediaUrl requis ; accusé de lecture = ajout de son seul uid |
| `phoneShares` | Lisible si `status ∈ {accepted, in_progress, done}` et participant ; création par l'auteur en `accepted` ou `in_progress` ; suppression par l'auteur ; illisible entre deux comptes bloqués (chacun lit le sien) ; liste réservée aux admins, l'app lit chaque partage par son id |
| `reviews` | Lecture publique ; création = reviewer authentifié, une fois par sens par booking, champs de l'app seuls, heure du serveur, 14 jours après la fin au plus |
| `reports` | Création = tout utilisateur authentifié ; lecture/modération = admin |
| `notifications` | Lecture/écriture = owner uniquement |

### Storage rules

| Path | Règle |
|---|---|
| `/public/services/{serviceId}/*` | Lecture publique ; écriture = provider owner, images < 10MB |
| `/private/chats/{chatId}/media/*` | Lecture/écriture = utilisateur authentifié, < 20MB |
| `/public/users/{uid}/*` | Lecture publique ; écriture = owner, images < 5MB |

---

## 6. Cloud Functions

### Callable (client → server)

| Fonction | Déclencheur | Préconditions | Effet |
|---|---|---|---|
| `createBooking(providerId, serviceId, requestMessage, scheduledAt?, schedule?, addressSnapshot?)` | Client | Auth requis, scheduledAt doit être futur si fourni | Crée booking status=requested, stocke `reminded24h=false`, `reminded1h=false` |
| `acceptBooking(bookingId)` | Provider | status=requested, appelant=provider (ou admin), scheduledAt encore à venir | status=accepted, crée chat, set chatId + acceptedAt |
| `rejectBooking(bookingId, reason?)` | Provider | status=requested, appelant=provider (ou admin) | status=rejected, set rejectedAt, rejectReason si donné |
| `cancelBooking(bookingId, reason?)` | Client ou Provider | status ∈ {requested, accepted, in_progress}, appelant=participant (ou admin) | status=cancelled, set cancelledAt, cancelledBy, cancelReason si donné |
| `markInProgress(bookingId)` | Provider | status=accepted, appelant=provider (ou admin) | status=in_progress, set startedAt |
| `confirmDone(bookingId)` | Client | status=in_progress, appelant=client (ou admin) | status=done, set doneAt |
| `setAdminClaim(uid, admin)` | Admin | Appelant=admin | Pose ou retire le custom claim admin |

### Triggers Firestore

| Trigger | Événement | Effet |
|---|---|---|
| `onMessageCreate` | `chats/{chatId}/messages/{messageId}` créé | Notif push + in-app à l'autre participant ; met à jour `lastMessageAt` ; body adapté au type (texte/image/vocal) |
| `onBookingStatusChange` | `bookings/{bookingId}` mis à jour (status change) | Notif push + in-app au participant concerné selon la transition |

### Scheduled

| Fonction | Fréquence | Effet |
|---|---|---|
| `sendBookingReminders` | Toutes les 30 min | Envoie rappels push + in-app 24h et 1h avant `scheduledAt` pour les bookings accepted/in_progress |

### Admin callable (à implémenter — voir `docs/admin/`)

| Fonction | Effet |
|---|---|
| `setModeratorClaim(uid, moderator)` | Pose ou retire le custom claim moderator |
| `suspendProvider(uid, reason?)` | Set `providers/{uid}.suspended=true`, unpublish services |
| `unsuspendProvider(uid)` | Set `providers/{uid}.suspended=false` |
| `removeService(serviceId)` | Set `services/{serviceId}.published=false` |
| `deleteMessage(chatId, messageId)` | Supprime le message (modération) |
| `resolveReport(reportId, action, notes?)` | Résout le signalement + log action |

---

## 7. Stack technique

| Couche | Choix |
|---|---|
| App mobile | Flutter (Android + iOS + Web) |
| State management | Riverpod |
| Navigation | GoRouter |
| Backend | Firebase (Auth, Firestore, Storage, Cloud Functions Gen2, FCM) |
| Functions runtime | Node 20 / TypeScript |
| Geocoding | Google Places API (New) — compatible CORS web |
| Calendrier | table_calendar (FR locale) |
| Chat media | image_picker + record + just_audio |
| Admin panel | Flutter Web séparé (même Firebase project) |

---

## 8. Hors scope MVP

- Paiement intégré (Stripe, mobile money)
- Vérification d'identité (KYC)
- Géolocalisation temps réel
- IA et recommandations
- Abonnements premium
- Croissance, referrals, promotions
- Admin avancé (analytics, bulk actions)
- Multi-langue (français en priorité, wolof/anglais post-MVP)

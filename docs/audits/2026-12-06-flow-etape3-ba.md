# Audit BA du parcours, étape 3 : démarrage, fin de service, avis croisés (2026-12-06)

Périmètre : test de bout en bout sur deux simulateurs iOS (c = client, p = prestataire). Le prestataire passe la réservation en cours, le client confirme la fin, chacun laisse un avis. Captures : `c03` à `c08`, `p01`, `p02`, `p09` à `p11`. Le code a été relu sans être modifié, et rien n'a été exécuté.

## Verdict

La machine d'état est bien appliquée côté serveur (`accepted → in_progress` par le prestataire seulement, `in_progress → done` par le client seulement, avis créables seulement en `done`, un avis par auteur et par réservation). Le parcours de l'étape 3 tient donc techniquement. En revanche, **aucune règle ne relie le cycle de vie à la date du service**. Le scénario testé (tout boucler le 6 décembre pour un service prévu le 10) passe sans friction. Et comme la clôture automatique `autoCloseStaleBookings` part de `startedAt`, un démarrage anticipé suffit à clôturer une réservation, verrouiller le chat et ouvrir les avis avant même que le service ait eu lieu. Côté avis, la note préremplie à 5 étoiles, la publication immédiate et non aveugle, l'absence de limite sur le commentaire et le mélange des réputations client et prestataire fragilisent la crédibilité des notes. Il faut corriger ces points avant d'ouvrir à de vrais utilisateurs. Le reste relève du polissage.

## Carte du parcours (tel qu'exécuté)

| # | Acteur | Étape observée | Preuve | Statut |
|---|---|---|---|---|
| 1 | Prestataire | Détail en `accepted`, CTA « Démarrer le service », numéro du client visible, icône d'annulation | `p01` | Nécessaire |
| 2 | Prestataire | Appui sur « Démarrer le service » : passage direct en `in_progress`, simple snackbar « Service démarré », aucune confirmation, aucun contrôle de date (service prévu 4 jours plus tard) | `p02` | Nécessaire, mais à protéger (garde de date + confirmation) |
| 3 | Prestataire | Après démarrage : plus aucune barre d'action, aucun message « en attente de la confirmation du client » | `p02` | Simplifiable : remplacer le vide par un état explicite |
| 4 | Client | Notification « Prestation commencée » (push + in-app) | `functions/src/index.ts:664` | Nécessaire |
| 5 | Client | Détail en `in_progress` : icône d'annulation présente, gros CTA vert « Confirmer la fin du service » | `c03` | Nécessaire |
| 6 | Client | Boîte de dialogue « Confirmer la fin ? » | `c04` | Nécessaire (le texte devrait dire que le chat sera verrouillé) |
| 7 | Client | `done` : snackbar « Service terminé ! », annulation disparue, « Laisser un avis » en bouton secondaire sous « Accéder au chat » | `c05` | Simplifiable : l'avis devient l'action dominante |
| 8 | Client | Notification « Prestation terminée » attribuée au prestataire, alors que c'est le client qui vient d'agir | `functions/src/index.ts:677-688` | Supprimable pour le client (redondante) |
| 9 | Client | Formulaire d'avis, 5 étoiles présélectionnées | `c06` | Simplifiable : partir de 0 étoile |
| 10 | Client | Passage à 4 étoiles, envoi | `c07` | Nécessaire |
| 11 | Client | « Avis envoyé, merci ! » | `c08` | Nécessaire |
| 12 | Prestataire | Notification « Nouvel avis » (le prestataire peut lire l'avis du client avant d'écrire le sien) | `functions/src/index.ts:3018-3095` | À revoir (avis aveugles) |
| 13 | Prestataire | Détail en `done` : « Laisser un avis » + « Partager mon numéro » toujours proposé | `p09` | CTA de partage supprimable en `done` |
| 14 | Prestataire | Formulaire « Évaluez le client », 5 étoiles présélectionnées | `p10` | Simplifiable : partir de 0 étoile |
| 15 | Prestataire | « Avis envoyé, merci ! » | `p11` | Nécessaire |

## Constats

### F1. Aucune garde de date sur `markInProgress` : le démarrage anticipé déclenche la clôture automatique (bloquant)

- **Preuve.** `functions/src/index.ts:831` ne vérifie que `status === 'accepted'` et l'appelant, sans jamais lire `scheduledAt`. `p02` montre « Service en cours » le 6 décembre pour un créneau le 10 décembre à 09:00. `autoCloseStaleBookings` (`functions/src/index.ts:1406`, 48 h) clôture sur la base de `startedAt` seul (`index.ts:1443-1445`).
- **Impact.**
  - Un prestataire qui démarre 4 jours à l'avance voit sa réservation passer automatiquement en `done` 2 jours **avant** le service. Le client perd alors la possibilité d'annuler (`done` est terminal), le chat se verrouille (`firebase/firestore.rules:537-549`) et les deux parties reçoivent « Prestation terminée, laissez un avis ».
  - Un prestataire qui démarre puis ne vient pas obtient quand même un `done` comptabilisé (`totalBookingsDone`, `index.ts:3098`) et le droit de noter le client.
  - Rappels incohérents : `sendBookingReminders` traite aussi les `in_progress` (`index.ts:1273`). Un service « en cours » reçoit donc « Votre prestation est prévue demain ».
  - Hypothèse du testeur corrigée : le démarrage anticipé ne **bloque pas** l'annulation (`cancelBooking` accepte `in_progress`, `index.ts:770`). C'est la clôture automatique qui la bloque, 48 h plus tard.
- **Correctif minimal (dans la Cloud Function, c'est là qu'il doit vivre).**
  1. Dans `markInProgress` : si `scheduledAt` est renseigné, refuser quand `now < scheduledAt - 2 h` avec `failed-precondition` et un message lisible. Les réservations historiques sans `scheduledAt` restent autorisées. Une comparaison en UTC suffit, sans gestion de fuseau.
  2. Dans `autoCloseStaleBookings` : partir de `max(startedAt, scheduledAt) + 48 h` au lieu de `startedAt + 48 h`.
  3. Dans l'interface : désactiver « Démarrer le service » avant la fenêtre, avec un libellé du type « Disponible le 10 déc. à 07:00 ». C'est un simple confort : la règle reste au serveur.
  4. Test de régression dans `functions/test/booking_lifecycle.test.ts` (refus avant la fenêtre, acceptation dedans, auto-clôture calée sur `scheduledAt`).

### F2. Aucune garde de date sur `confirmDone` : un client peut clôturer avant le service et verrouiller le chat (bloquant)

- **Preuve.** `functions/src/index.ts:874` ne vérifie que `status === 'in_progress'` et l'appelant. Dans `c03`, le CTA vert est proposé dès que le prestataire a démarré, quelle que soit la date. Le texte de `c04` ne dit pas que le chat deviendra lecture seule.
- **Impact.** Un appui prématuré (ou une collusion) clôt la réservation, verrouille le chat 4 jours avant l'intervention et ouvre les avis.
- **Abus.** Deux comptes complices peuvent créer, accepter, démarrer, terminer et s'attribuer 5 étoiles en quelques minutes : c'est exactement le test du jour. La garde de F1 ajoute de la friction, mais ne suffit pas, car `createBooking` accepte un créneau dans une heure. Le correctif anti-ferme est dans F7.
- **Correctif.** Si F1 est en place (démarrage au plus tôt 2 h avant), `confirmDone` est mécaniquement borné. Garde complémentaire peu coûteuse dans la Cloud Function : refuser `confirmDone` si `now < scheduledAt`. Côté interface, ajouter « Le chat passera en lecture seule » au texte de la boîte de dialogue.

### F3. La clôture automatique existe mais reste invisible et ses messages sont faux (majeur)

- **Preuve.**
  - `autoCloseStaleBookings` (`functions/src/index.ts:1389-1455`) clôt après 48 h et pose `autoClosed: true, closedBy: 'system'`.
  - Le modèle Dart ne lit aucun de ces champs (`lib/src/domain/models/booking.dart`, `lib/src/data/firestore/firestore_collections.dart:406-407` lit seulement `cancelReason`/`cancelledBy`).
  - Le trigger de notification envoie au prestataire « Le client a confirmé la fin de la prestation » (`index.ts:694`) même pour une clôture système.
  - Aucun rappel au client avant la clôture.
  - Le commentaire cite « SPEC section 1.5 / CADRAGE section 4 », absents de `docs/PROJECT_SPEC.md`, et la règle des 48 h n'est documentée ni dans le spec, ni dans `booking-invariants.md`, ni dans `domain-model-canonical.md`.
- **Réponse à la question du testeur.** Le blocage infini n'existe pas : la réservation se clôt seule au bout de 48 h et le prestataire peut alors noter. En revanche, rien ne prévient le client ni ne lui permet de contester.
- **Impact.** Le prestataire reçoit une information fausse. Le client voit « Terminé » sans savoir pourquoi et ne peut pas signaler « service non réalisé » autrement que par le drapeau de signalement générique.
- **Correctif.**
  1. Envoyer au client, 24 h après le démarrage, un rappel « Confirmez la fin ou signalez un problème ; clôture automatique le … ».
  2. Adapter les textes du cas `done` à `autoClosed`.
  3. Lire `autoClosed` en Dart et afficher « Clôturé automatiquement » dans la timeline.
  4. Documenter la règle (spec, invariants, modèle canonique).

### F4. Note préremplie à 5 étoiles des deux côtés (majeur)

- **Preuve.** `lib/src/features/review/review_form_page.dart:97` (`int _rating = 5;`), captures `c06` et `p10`.
- **Impact.** Un utilisateur pressé envoie 5 étoiles par défaut : la moyenne est gonflée et perd sa valeur de signal. Sur le marché sénégalais, avec une faible littératie, l'effet de défaut est encore plus fort. L'agrégat ne peut pas distinguer un 5 choisi d'un 5 subi.
- **Correctif.** Initialiser à 0, désactiver « Envoyer l'avis » tant qu'aucune étoile n'est choisie et afficher un libellé sous les étoiles (1 « Décevant » … 5 « Excellent »).

### F5. Avis publiés immédiatement et non aveugles : risque de représailles (majeur)

- **Preuve.** La lecture est publique pour tout compte connecté (`firebase/firestore.rules:672`). `onReviewCreated` notifie l'autre partie aussitôt (`functions/src/index.ts:3018-3095`). Dans le test, le client publie à 18:00 et le prestataire écrit le sien à 18:01 (`c08`, `p10`), avec la possibilité de lire d'abord l'avis reçu.
- **Impact.** Un client qui met 2 étoiles s'expose à un 1 étoile en retour, ce qui pousse tout le monde à surnoter. Le système bilatéral perd sa valeur.
- **Correctif (à arbitrer, voir Q2).** Révélation simultanée : chaque avis reste masqué jusqu'à ce que les deux soient déposés ou que la fenêtre expire (14 jours). Cela peut se faire avec le champ serveur `hidden` déjà en place (créé `hidden: true` par le trigger puis révélé) ou avec un champ `revealedAt`. Version minimale pour le MVP : ne pas montrer à l'autre partie l'avis reçu tant qu'elle n'a pas écrit le sien, et notifier « Vous avez reçu un avis, laissez le vôtre pour le voir ».

### F6. Règle de création d'avis trop permissive (majeur)

- **Preuve.** `firebase/firestore.rules:678-705`. Ce que le serveur contrôle bien :
  - note entière entre 1 et 5 ;
  - identifiant déterministe `{bookingId}_{reviewerId}` et création seule, donc un avis par auteur et par réservation ;
  - `revieweeId` = l'autre participant ;
  - réservation en `done` ;
  - pas d'avis entre paires bloquées ;
  - `hidden` limité à `false`.

  Ce qu'il laisse passer :
  - **aucune liste blanche de clés** : on peut ajouter n'importe quel champ ;
  - **`comment` sans contrôle de type ni de longueur** (et aucun `maxLength` dans l'interface, `review_form_page.dart:198`) ;
  - `reviewerRole` et `categoryId` libres ;
  - `createdAt` fixé par l'horloge du téléphone (`lib/src/application/review/review_providers.dart:103`) au lieu de `request.time`, alors que la réputation client est triée sur ce champ (`firestore_review_repository.dart`) ;
  - **aucune fenêtre temporelle** : un avis reste possible des années après `doneAt` ;
  - aucune modification ni suppression par l'auteur (seulement l'admin) : acceptable pour le MVP, mais une faute de frappe est définitive ;
  - un avis ne peut pas être signalé par un utilisateur (`TargetType` = user, service, message ; `domain-model-canonical.md`), la modération `hideReview` n'a donc pas de déclencheur côté utilisateur.
- **Recalcul de la moyenne prestataire.** Il est sain : `countReview` (`functions/src/provider_rating.ts`) ne compte que les avis dont l'auteur est le `customerId` de la réservation, ignore les avis masqués, est idempotent via `rating_events` et transactionnel avec la modération.
- **Correctif.**
  1. `keys().hasOnly([...])`.
  2. `comment == null || (comment is string && comment.size() <= 1000)`, avec un `maxLength` identique dans l'interface.
  3. `createdAt == request.time`.
  4. `reviewerRole` cohérent avec la réservation.
  5. Fenêtre `request.time < bookingData.doneAt + duration.value(14, 'd')`.
  6. Ajouter `review` comme cible de signalement.
  7. Tests dans `functions/test/rating_rules.test.ts`.

### F7. Agrégat vulnérable au « farming » entre comptes complices (majeur)

- **Preuve.** `countsTowardProviderRating` (`functions/src/provider_rating.ts`) n'exclut que l'auto-réservation (`customerId === providerId`). Toutes les réservations d'un même client chez un même prestataire comptent. Rien ne vérifie l'âge du compte ni la vérification du téléphone de l'auteur.
- **Impact.** Un second compte suffit pour accumuler des 5 étoiles en boucle (voir F2). L'agrégat passe le seuil « Nouveau » (3 avis) en quelques minutes.
- **Correctif minimal.** Ne compter qu'**un avis par paire (client, prestataire)**, le plus récent, dans `provider_ratings`. Ensuite, mais c'est différable : exiger un téléphone vérifié de l'auteur pour que l'avis compte. La parité TS/Python (`shared/rating-parity-cases.json`) doit suivre.

### F8. Réputations client et prestataire mélangées pour un même compte (majeur)

- **Preuve.**
  - `clientReputationProvider` (`lib/src/application/review/review_providers.dart`) agrège tous les avis où `revieweeId == uid`, y compris ceux reçus **en tant que prestataire**.
  - `UserReviewsPage` (`lib/src/features/review/user_reviews_page.dart`) liste tous les avis reçus, quel que soit le rôle, alors que l'en-tête prestataire lit `provider_ratings`, qui ne compte que les avis de clients.
- **Impact.** Avec un compte unique en deux modes (décision produit n° 1), un prestataire bien noté paraît être un « bon client » et réciproquement. Sur la page publique d'un prestataire, la liste ne correspond pas au compteur affiché.
- **Correctif.** Filtrer par rôle de l'auteur. Comme `reviewerRole` n'est pas fiable (F6), l'idéal est que le serveur pose un champ `revieweeRole` dérivé de la réservation dans `onReviewCreated`, puis que les requêtes filtrent dessus (index composite à ajouter).

### F9. Démarrer le service sans confirmation, à l'inverse de la fin (majeur)

- **Preuve.** `_MarkInProgressBar` (`lib/src/features/booking/booking_detail_page.dart:1262-1300`) appelle directement le use case. `p02` montre le passage immédiat. `_ConfirmDoneBar` affiche une boîte de dialogue (`c04`).
- **Impact.** Une action irréversible (aucun retour vers `accepted`) qui lance aussi le compte à rebours de la clôture automatique peut partir d'un appui accidentel. L'asymétrie est incohérente.
- **Correctif.** Ajouter une boîte de dialogue « Démarrer maintenant ? Le client sera prévenu. » en réutilisant le composant de `_ConfirmDoneBar`.

### F10. Les docs se contredisent sur l'annulation après acceptation (majeur)

- **Preuve.** L'annulation est autorisée en `requested`, `accepted` et `in_progress` dans le code (`functions/src/index.ts:770`, `booking_detail_page.dart:162-176`) et dans `.claude/rules/booking-invariants.md`. Mais :
  - `docs/PROJECT_SPEC.md` (section 0.2 « Pas d'annulation après accept en MVP », section 2 « annulation si status=requested », table section 6 `cancelBooking` « status=requested ») ;
  - `docs/domain-model-canonical.md` (« No cancellation after `accepted` in MVP » ; machine d'état sans les transitions d'annulation) ;
  - `.claude/rules/testing-bar.md` (« Cancel booking (only when status=requested) »)

  disent le contraire. Les types de notification listés (`domain-model-canonical.md`, spec section 4) omettent aussi `booking_requested`, `booking_cancelled` et `review_received`.
- **Vérification de l'observation du testeur.** L'icône d'annulation **ne disparaît pas** en `in_progress` : elle est visible dans `c03` (client) et `p02` (prestataire). Elle disparaît en `done` (`c05`, `p09`). C'est conforme aux invariants et à la Cloud Function, qui sont alignés entre eux.
- **Impact.** Les règles du dépôt imposent de s'arrêter et de réaligner sur `domain-model-canonical.md` quand les couches divergent. Ici, c'est la doc « source de vérité » qui est en retard, et un agent ou un développeur qui la suivrait réintroduirait une régression.
- **Correctif.** Mettre à jour le spec, le modèle canonique et `testing-bar.md`, et y ajouter `cancelReason`, `cancelledBy`, `autoClosed` et `closedBy` dans la table `Booking`.

### F11. Annuler en `in_progress` permet d'échapper aux avis (mineur, question produit)

- **Preuve.** `cancelBooking` accepte `in_progress` pour les deux parties (`index.ts:770`). Les avis sont réservés au statut `done` (`firestore.rules:686`). La boîte de dialogue reprend « Annuler la demande ? » et « Cette action est irréversible. » (`booking_detail_page.dart:53`), un libellé pensé pour une demande, pas pour un service en cours. Le motif est facultatif, alors que les invariants disent « with reason ».
- **Impact.** Un prestataire qui sent un client mécontent peut annuler avant la confirmation pour éviter un mauvais avis. Un client peut faire de même.
- **Correctif.** Voir Q3. Au minimum : un libellé dédié (« Annuler la prestation en cours ? ») et un motif obligatoire après acceptation.

### F12. Partage du téléphone encore proposé après `done`, et lisible sans limite (mineur)

- **Preuve.** `p09` et `p11` affichent « Partager mon numéro » en `done`. `_ContactSection` affiche le bouton quel que soit le statut, dans la section visible en accepted, in_progress et done (`booking_detail_page.dart:271-283`, `554`). Les règles autorisent création et mise à jour en `done` (`firestore.rules:30-33`, `613-641`) et la lecture n'a pas de limite de temps. Le spec dit « reste lisible jusqu'à `done` », une formulation ambiguë.
- **Impact.** Partager après la fin n'a pas d'usage dans le parcours (le service est fini, le chat est verrouillé) et favorise le contournement de la plateforme. Un numéro partagé reste lisible sans limite de durée.
- **Correctif.** Masquer le CTA en `done`. Dans les règles, refuser la création en `done` et limiter la lecture à `doneAt + 7 jours` (voir Q4). Clarifier la phrase du spec.

### F13. Timeline : décalage horaire, aucun état d'attente, aucun avis (mineur)

- **Preuve.**
  - Décalage : « Service en cours 6 déc., 17:00 » alors que le simulateur affiche 18:00 (`p02`). La cause, déjà connue et récurrente depuis les étapes précédentes : `dateTimeFromFirestore` renvoie de l'UTC (`lib/src/data/firestore/firestore_serialization.dart:11`) et `formatAbsoluteDateTime` formate sans `toLocal()` (`lib/src/core/utils/date_utils.dart:19-20`). C'est juste par hasard au Sénégal (UTC+0), décalé d'une heure en France l'hiver et de deux l'été.
  - L'entrée de fin **existe** dans le code (`booking_detail_page.dart:885`, libellé « Terminé »). Elle n'est simplement pas visible dans les captures, qui sont coupées. Le libellé diffère toutefois de la snackbar « Service terminé ! » (`c05`).
  - En `in_progress`, aucune étape future n'est affichée (`booking_detail_page.dart:887-890` ne couvre que requested et accepted) : ni « En attente de votre confirmation » pour le client, ni « En attente de la confirmation du client » pour le prestataire, qui n'a plus aucune barre d'action (`p02`).
  - Les avis n'apparaissent pas dans la timeline, et l'avis reçu n'est visible nulle part dans le détail de la réservation.
- **Correctif.**
  1. `toLocal()` dans le formateur, une seule correction pour tous les écrans.
  2. Une étape future en `in_progress` selon le rôle, avec la date de clôture automatique.
  3. Libellé « Service terminé » (ou « Clôturé automatiquement », voir F3).
  4. En option : « Avis envoyé » et « Avis reçu » dans la timeline.

### F14. Notification `done` envoyée au client pour sa propre action (mineur)

- **Preuve.** `functions/src/index.ts:677-688` : le client reçoit « Prestation terminée » avec le prestataire comme expéditeur, alors que c'est lui qui vient de confirmer. Le commentaire en tête du trigger (« always being told about the OTHER party's action ») est donc contredit.
- **Bilan des notifications de l'étape 3.**
  - `in_progress` : client notifié, et c'est correct.
  - `done` : prestataire notifié (texte faux en cas de clôture automatique, voir F3), client notifié à tort.
  - `review_received` : la personne notée est notifiée (in-app + push).
  - Rien pour rappeler de laisser un avis.
  - Pas d'icône dédiée à `review_received`, `booking_cancelled`, `booking_requested` ni `booking_reminder` (`lib/src/features/notifications/notifications_page.dart:529-549`).
- **Correctif.** Ne notifier le client que si `closedBy == 'system'` (« Clôture automatique, laissez un avis »). Ajouter un rappel unique « Laissez votre avis » à J+2 pour celui qui n'a pas écrit, avec le même planificateur que les rappels. Ajouter les icônes manquantes.

### F15. Hiérarchie des actions après `done` (mineur)

- **Preuve.** Dans `c05` et `p09`, « Accéder au chat » reste le bouton principal plein alors que le chat est en lecture seule, et « Laisser un avis » n'est qu'un bouton secondaire en contour.
- **Impact.** Cela va contre la règle « single dominant action » de `design-bar.md` : l'action attendue est l'avis.
- **Correctif.** En `done` sans avis, « Laisser un avis » devient le bouton plein ou la barre du bas, et le chat passe en secondaire (« Voir la conversation »).

### F16. Catégorie de l'avis exposée à une condition de course (mineur)

- **Preuve.** `review_form_page.dart:56-59` lit `serviceDetailProvider(...).valueOrNull?.categoryId`. Si le service n'est pas encore chargé au moment de l'envoi, l'avis est écrit sans `categoryId`.
- **Correctif.** C'est au serveur de poser `categoryId` depuis la réservation dans `onReviewCreated`, comme pour `revieweeRole` (F8).

## Questions produit ouvertes

1. **Fenêtre de démarrage.** À partir de quand le prestataire peut-il démarrer : 2 h avant le créneau, le jour même, ou à l'heure exacte ? Et faut-il une tolérance pour un démarrage en retard (après le créneau) sans limite ?
2. **Avis aveugles.** Accepte-t-on la révélation simultanée (double aveugle, fenêtre de 14 jours), ou garde-t-on la publication immédiate pour le MVP en acceptant le biais de représailles ?
3. **Annulation en `in_progress`.** Faut-il la garder pour les deux parties ? Si oui, doit-elle ouvrir un avis (expérience de l'annulation) ou au moins laisser une trace visible sur le profil (taux d'annulation) ?
4. **Téléphone après `done`.** Combien de temps le numéro reste-t-il lisible : jamais après `done`, 7 jours, ou sans limite ? Le spec actuel est ambigu.
5. **Clôture automatique.** Les 48 h conviennent-elles, en particulier au Sénégal où la connectivité peut retarder la confirmation ? Faut-il un statut ou un signalement « service non réalisé » distinct d'un signalement générique ?
6. **Modification d'avis.** Autorise-t-on l'auteur à corriger son avis pendant 24 h ou 48 h, ou reste-t-on en création seule ?
7. **Réputation client.** Doit-elle rester calculée côté application sur les 50 derniers avis, ou passer à un agrégat serveur comme pour les prestataires (cohérence, coût, anti-ferme) ?

## Top 10 priorisé

| Rang | Action | Constat | Sévérité | Lieu |
|---|---|---|---|---|
| 1 | Garde de date dans `markInProgress` (au plus tôt `scheduledAt - 2 h`) et auto-clôture calée sur `max(startedAt, scheduledAt)` | F1 | Bloquant | Cloud Function + test |
| 2 | Garde `confirmDone` (`now >= scheduledAt`) et mention du verrouillage du chat dans la boîte de dialogue | F2 | Bloquant | Cloud Function + interface |
| 3 | Note à 0 par défaut, envoi désactivé sans étoile | F4 | Majeur | `review_form_page.dart` |
| 4 | Durcir la règle `reviews` : clés autorisées, commentaire de 1000 caractères au plus, `createdAt == request.time`, fenêtre de 14 jours | F6 | Majeur | `firestore.rules` + tests |
| 5 | Clôture automatique : rappel au client, textes justes, `autoClosed` lu en Dart, documentation | F3, F14 | Majeur | Functions + Dart + docs |
| 6 | Un avis compté par paire (client, prestataire) dans l'agrégat | F7 | Majeur | `provider_rating.ts` + parité |
| 7 | Séparer les réputations client et prestataire (`revieweeRole` posé par le serveur) | F8, F16 | Majeur | Trigger + requêtes + index |
| 8 | Boîte de confirmation sur « Démarrer le service » | F9 | Majeur | `booking_detail_page.dart` |
| 9 | Réaligner spec, modèle canonique et `testing-bar.md` sur l'annulation et les nouveaux champs | F10 | Majeur | Docs |
| 10 | Timeline : `toLocal()`, état d'attente en `in_progress`, libellé « Service terminé » ; avis en action principale après `done` ; CTA téléphone masqué en `done` | F13, F15, F12 | Mineur | Interface + règles |

Reportés après le top 10 : avis aveugles (F5, selon la réponse à Q2), signalement d'un avis, libellé et motif de l'annulation en cours (F11), rappel « laissez votre avis », icônes de notification.

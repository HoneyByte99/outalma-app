# Audit BA du parcours de réservation, étape 2 : après acceptation (détail, téléphone, chat)

Date : 2026-12-06. Test de bout en bout sur deux simulateurs iOS (client « Awa Diop » en mode sombre, prestataire « Moussa Ndiaye » en mode clair), réservation « Nounou à temps plein » prévue le jeu. 10 déc. à 09:00, acceptée le 6 déc. vers 17:56 heure de Paris.

Sources : captures `scratchpad/flow/2-chat/` (préfixe c = client, p = prestataire) et `1-reservation-prestataire/09-apres-acceptation-suivi-1655.png`, code `lib/src/features/chat/`, `lib/src/features/booking/booking_detail_page.dart`, `lib/src/data/repositories/firestore_chat_repository.dart`, `firestore_phone_share_repository.dart`, `firebase/firestore.rules`, `functions/src/index.ts`, confrontés à `docs/PROJECT_SPEC.md`, `.claude/rules/booking-invariants.md`, `docs/domain-model-canonical.md`, `docs/known-gaps.md`.

Périmètre : ce qui se passe entre l'acceptation et le démarrage de la prestation. Les points de l'étape 1 (garde de date à la création, cause racine UTC) ne sont repris que lorsqu'ils produisent un effet nouveau ici.

## Verdict

Le parcours nominal fonctionne : le chat temps réel est fluide des deux côtés, le partage de numéro est bien limité au propre numéro du compte et aux statuts accepted, in_progress, done. Mais quatre règles métier ne tiennent pas dès qu'on sort du chemin heureux : (1) le prestataire peut démarrer la prestation des jours avant le créneau, ce qui déclenche une auto-clôture 48 h plus tard, verrouille le chat et ouvre les avis avant la prestation ; (2) bloquer quelqu'un ne touche ni la réservation active ni le numéro déjà partagé, alors que le texte de confirmation promet l'inverse ; (3) après une annulation post-acceptation le chat reste écrivable, contrairement à l'invariant ; (4) les règles Firestore laissent un participant fabriquer un faux message « système ». S'y ajoutent une perte de contexte (chat vide, sans rappel de la demande) et l'heure décalée d'une heure en France. Rien de cela n'exige de refonte : ce sont des gardes serveur, des règles et du texte.

## Carte du parcours, étape 2 telle qu'elle s'exécute

| # | Étape observée | Preuve | Verdict |
|---|---|---|---|
| 1 | Le prestataire accepte. Son détail montre Contact, « Accéder au chat » et, en bouton principal collant, « Démarrer le service » | 09-apres-acceptation-suivi-1655 | Nécessaire, mais « Démarrer » est **simplifiable** (masquer jusqu'au jour J) |
| 2 | Le client reçoit la notification « Demande acceptée », la carte passe en « Acceptée » | c02-liste-acceptee | Nécessaire |
| 3 | Le client ouvre le détail : prestataire, service, message, créneau, adresse, distance, bouton « Itinéraire » | c03-detail-client-itineraire | Nécessaire, sauf « Itinéraire » et « Distance estimée » côté client : **supprimables** (c'est sa propre adresse) |
| 4 | Bloc Contact : « Numéro non encore partagé » + « Partager mon numéro (numéro de test) » | c04-detail-client-contact | Nécessaire, **simplifiable** (libellés ambigus) |
| 5 | Un tap partage le numéro, sans confirmation ni retrait possible | c05-numero-partage-sans-confirmation | Nécessaire mais à **cadrer** (confirmation, retrait, expiration) |
| 6 | Le prestataire voit le numéro, appel en un tap et raccourci WhatsApp (pas SMS) | code `booking_detail_page.dart:613-698`, pas de capture | Nécessaire |
| 7 | Les deux ouvrent le chat : écran vide « Démarrez la conversation », aucun rappel de la demande ni du créneau | c06-chat-client-vide, p01-chat-vide-sans-contexte | **Simplifiable** : une carte récapitulative remplace la ressaisie |
| 8 | Le client tape « salut » (pas de majuscule automatique) et envoie ; horodatage 16:58 pour 17:58 | c07, c08-salut-sans-majuscule, c09-salut-envoye-1658 | Nécessaire ; défauts d'heure et de saisie |
| 9 | Le prestataire reçoit en temps réel, répond « ok » | p10-salut-recu, p11, p12-ok-saisi, p13-ok-envoye | Nécessaire |
| 10 | Le client reçoit « ok » ; double coche sur son message | c14-ok-recu | Nécessaire ; la sémantique de « lu » est à revoir |
| 11 | Icônes Bloquer et Signaler dans l'en-tête du chat, des deux côtés | c06, p01 | Signaler : nécessaire. Bloquer : nécessaire mais **incomplet** sur une réservation active |

## Constats

### E2-01 [bloquant] Démarrage possible des jours avant le créneau, puis auto-clôture avant la prestation

**Preuves.** 09-apres-acceptation-suivi-1655 : « Démarrer le service » est le bouton principal dès l'acceptation, le 6 déc. pour un créneau le 10 déc. `booking_detail_page.dart:141-142` affiche la barre pour tout statut accepted ; `_MarkInProgressBar` (`:1254-1325`) appelle directement la fonction, sans dialogue de confirmation. `functions/src/index.ts:811-851` (`markInProgress`) ne vérifie que le statut et le rôle, jamais `scheduledAt`. `index.ts:664-675` notifie le client « Votre prestataire a commencé la prestation ». Le client voit alors la barre « Confirmer la fin » (`booking_detail_page.dart:147-148`). `index.ts:1405-1455` (`autoCloseStaleBookings`) passe en done toute réservation in_progress depuis 48 h, calculé sur `startedAt`. `firebase/firestore.rules:538-542` verrouille alors le chat en lecture seule.

**Impact.** Un tap accidentel le jour de l'acceptation suffit : le client reçoit une notification fausse, peut confirmer une fin de prestation qui n'a pas eu lieu, et sans action de sa part la réservation est clôturée le 8 déc., deux jours avant le créneau. Le chat devient « Mission terminée. Conversation en lecture seule. » au moment où les parties en ont le plus besoin, les avis s'ouvrent sur une prestation inexistante (risque de notation abusive), et le créneau du 10 n'apparaît plus comme actif. Le client n'a aucun moyen de contester ni d'annuler (done est terminal).

**Correctif.** Serveur : `markInProgress` refuse avant `scheduledAt - 2 h` (fenêtre à confirmer, en UTC côté serveur) quand `scheduledAt` existe. Client : masquer ou désactiver le bouton avant la fenêtre avec un libellé « Disponible le 10 déc. à partir de 07:00 », et ajouter une confirmation. Auto-clôture : partir de `max(startedAt, scheduledAt)`. Ce point complète la garde de date que regarde l'audit de l'étape 1 ; ici l'enjeu est la chaîne notification, clôture, verrou du chat, avis.

### E2-02 [bloquant] Bloquer n'a aucun effet sur la réservation active ni sur le numéro partagé

**Preuves.** `chat_page.dart:278-318` : bloquer écrit seulement `users/{moi}/blockedUsers/{autre}` (`chat_providers.dart:126-142`), aucun appel serveur. Le texte de confirmation (`app_fr.arb:827`) dit « il ne pourra plus vous contacter ». Or `firestore.rules:612-640` (phoneShares) ne teste pas le blocage : le numéro reste lisible, avec appel et WhatsApp en un tap. La réservation reste accepted : le prestataire peut toujours démarrer, les rappels 24 h et 1 h partent (`index.ts:1254+`), le prestataire peut se présenter. Côté bloqueur, le chat disparaît de la liste (`chat_providers.dart:72`) et les messages de l'autre sont masqués de l'historique (`chat_page.dart:939-944`), y compris ceux qui justifiaient un signalement. Côté bloqué, le champ de saisie reste actif et l'envoi échoue sur un message d'erreur générique (règle `notBlockedPair`, `firestore.rules:533-536`). `known-gaps.md` annonce « Blocage = coupure totale », ce qui est vrai pour la création de réservation et les avis, pas pour une réservation déjà acceptée.

**Impact.** Pour un service à domicile (garde d'enfants dans ce test), c'est le cas de sécurité le plus sensible : la personne qui bloque croit couper le lien, alors que l'autre garde son numéro, son adresse et un rendez-vous confirmé. La promesse du dialogue est fausse.

**Correctif.** Décision produit attendue (voir questions), recommandation : bloquer pendant une réservation active déclenche, après un second dialogue explicite, l'annulation de la réservation avec `cancelledBy` = le bloqueur et une raison « blocage » (via une fonction serveur, pas le client), notifie l'autre partie d'une annulation neutre, coupe la lecture de phoneShares pour la paire bloquée (règle) et crée un signalement interne pour la modération. Garder l'historique visible pour le bloqueur en lecture seule plutôt que de le masquer, afin qu'il puisse signaler un message précis. Réécrire le texte de confirmation pour dire exactement ce qui se passe.

### E2-03 [majeur] Les règles des messages permettent de fabriquer un faux message système, une fausse lecture et une fausse date

**Preuves.** `firestore.rules:550-557` (create) ne vérifie ni `type`, ni la liste des champs, ni `createdAt == request.time`, ni `readBy` vide. Or `chat_page.dart:1442-1461` affiche tout message `type == system` comme une pastille centrée et neutre, sans avatar ni expéditeur, c'est-à-dire comme un message officiel de l'application. `_messageToFirestore` (`firestore_collections.dart:510-526`) envoie `createdAt` à l'heure de l'appareil et `readBy` fourni par l'émetteur. La règle d'édition (`firestore.rules:577-587`) compare `request.time` à ce `createdAt` client.

**Impact.** Un participant malveillant peut écrire, avec un client Firestore modifié, une pastille « Outalma : merci de régler un acompte au +221... » indiscernable d'un message système (fraude au paiement, le paiement étant hors app). Il peut aussi antidater ou postdater un message (ordre faussé, message épinglé en bas), étendre indéfiniment sa fenêtre d'édition avec une date future, et s'attribuer une fausse double coche en préremplissant `readBy`. Une horloge d'appareil décalée produit les mêmes désordres sans malveillance.

**Correctif.** Règle create : `type in ['text','image','voice']`, `createdAt == request.time`, `readBy` absent ou vide, `deleted == false`, `edited == false`, `keys().hasOnly([...])`. Client : écrire `FieldValue.serverTimestamp()`. Réserver `system` aux Cloud Functions (Admin SDK), ce qui sert directement la carte récapitulative de E2-05.

### E2-04 [majeur] Chat après annulation post-acceptation : quatre sources, trois comportements

**Preuves.** Invariant (`booking-invariants.md`) : chat lisible en historique après une annulation post-acceptation. Spec (`PROJECT_SPEC.md` section 0, points 2 et 3) : pas d'annulation après acceptation en MVP, chat inaccessible après annulation. `.claude/rules/testing-bar.md` exige de tester l'accès au chat « not after cancel/reject » et une annulation « only when status=requested », donc contredit aussi l'invariant. Code : `firestore.rules:538-542` ne verrouille l'écriture que sur done, donc un chat de réservation annulée reste **écrivable** ; `chat_page.dart:822` et `:1035-1040` ne verrouillent le champ de saisie que sur done ; `booking_detail_page.dart:284-291` masque le bouton chat dès que le statut est cancelled ; `chats_list_page.dart:153-163` range ce chat dans l'onglet des conversations terminées, d'où il s'ouvre avec un champ de saisie actif. `onMessageCreate` (`index.ts:499+`) notifie ces messages comme les autres.

**Impact.** Après « Réservation annulée. Le créneau est de nouveau libre. », les deux parties peuvent continuer à s'écrire et à se notifier sur une réservation morte, sans que le détail de réservation montre l'accès. C'est exactement la porte d'entrée du contournement hors plateforme (« annulez, on s'arrange directement ») et du harcèlement après un refus.

**Correctif.** Règle : `bookingActiveForChat` devient « statut in ['accepted','in_progress'] ». Chat : bannière « Réservation annulée. Conversation en lecture seule. » sur cancelled comme sur done. Détail : pour cancelled avec `chatId`, un lien secondaire « Voir l'historique ». Documentation : aligner `PROJECT_SPEC.md` section 0 (points 2 et 3), la table des Cloud Functions (`cancelBooking` y est encore limité à requested) et `testing-bar.md` sur l'invariant, puis ajouter le test de règle « message refusé sur cancelled, lecture permise ».

### E2-05 [majeur] Le chat s'ouvre vide, sans contexte de la réservation

**Preuves.** c06-chat-client-vide et p01-chat-vide-sans-contexte : « Démarrez la conversation », rien d'autre. `acceptBooking` (`index.ts:428-444`) crée le chat avec `lastMessageAt: null` et aucun message. L'en-tête ne montre que le nom (`chat_page.dart:843-873`) ; la liste des chats ne montre que le nom et le dernier message (`chats_list_page.dart`, lignes de rendu vers 230-285). Le message de demande et l'éventuel message vocal (`audioMessageUrl`) ne restent visibles que dans le détail de réservation (c03).

**Impact.** Le prestataire doit quitter le chat pour retrouver le créneau et l'adresse ; le client se répète. Avec deux réservations entre les mêmes personnes, deux fils portent le même nom et rien ne les distingue.

**Réponse à la question du testeur.** Recopier le message de demande comme premier message du client est déconseillé : ce serait un texte attribué au client qu'il n'a pas écrit dans ce contexte, et dans ce test c'est le modèle par défaut (« Pouvez-vous me contacter pour convenir d'un rendez-vous ? », c02, c03), qui n'apporte rien et contredit le créneau déjà choisi. Recommandation : une **carte récapitulative** écrite par `acceptBooking` (message `type: system` créé côté serveur, cf. E2-03) en tête du fil : service, date et heure locales, adresse, message de demande entre guillemets avec un lien vers le vocal, lien « Voir la réservation ». Ajouter en sous-titre d'en-tête et dans la liste des chats « service, date du créneau ». Le modèle de message par défaut relève de l'étape 1.

### E2-06 [majeur] Partage du téléphone : écart avec la spec, ni confirmation, ni retrait, ni expiration

**Preuves.** Spec section 0, point 4 : le numéro « devient lisible pour les deux participants dès que le booking est accepted ». Le code fait un partage volontaire, côté par côté (`booking_detail_page.dart:549-558`, `:715-765`). Un tap écrit immédiatement (`firestore_phone_share_repository.dart:21-34`), sans dialogue (c05). Aucun retrait : `allow delete: if isAdmin()` (`firestore.rules:640`), pas de méthode de retrait dans le dépôt. Lecture et création autorisées aussi sur done, sans limite de durée (`firestore.rules:29-33`, `:620-630`) : on peut partager après la fin de la prestation, et le numéro reste lisible pour toujours. Le numéro est copié au moment du partage : un changement de numéro ultérieur n'est pas reflété. Aucune notification à l'autre partie (aucun déclencheur sur phoneShares dans `functions/src`). Le raccourci est WhatsApp (`wa.me`, `:632-645`), pas SMS comme noté par le testeur. En cas d'erreur de lecture, le bloc Contact disparaît en silence (`:490-492`). c05 juxtapose « Numéro non encore partagé » (numéro de l'autre) et « Votre numéro est partagé » (le sien) : on lit une contradiction.

**Conformité aux invariants.** Lecture limitée aux statuts accepted, in_progress, done : conforme. Après annulation, la lecture est refusée : conforme, mais le numéro a déjà pu être vu et noté, ce qui rend le retrait par l'utilisateur d'autant plus utile avant l'annulation. Le partage survit à done sans fin : la règle est conforme à la lettre de l'invariant, mais pas à l'esprit « BlaBlaCar » de la spec.

**Impact.** Donnée personnelle exposée sans geste réfléchi ni retour en arrière ; incohérence documentaire sur un point classé « non négociable » ; l'autre partie ne sait pas qu'un numéro est disponible.

**Correctif.** Trancher la spec (voir questions). Dans tous les cas : dialogue de confirmation qui dit ce que l'autre pourra faire (appeler, WhatsApp) ; action « Ne plus partager » (règle delete pour `isSelf(uid)`) ; création refusée sur done ; lecture coupée N jours après `doneAt` ; message système dans le chat « Awa a partagé son numéro » ; libellés distincts « Numéro de Moussa : pas encore partagé » et « Vous avez partagé votre numéro ».

**Faut-il les deux canaux en MVP ?** Oui, mais pas au même rang. Le chat doit rester le canal par défaut : il est le seul à porter le signalement, la modération, le blocage et une preuve en cas de litige, et il couvre déjà les besoins des utilisateurs peu alphabétisés (vocal, photo). Supprimer le partage de numéro ne ferait pas disparaître les numéros : ils seraient tapés en clair dans le chat, sans contrôle. Recommandation : garder le partage comme canal encadré et secondaire (confirmation, retrait, expiration, éventuellement débloqué seulement à partir de J-1), et mettre le chat en avant dans le détail. C'est aussi plus simple que de construire de la détection de numéros dans les messages, hors MVP.

### E2-07 [majeur, récurrence de l'étape 1] Heure décalée d'une heure et séparateurs de jour calculés en UTC

**Preuves.** c09-salut-envoye-1658 : message affiché 16:58, barre d'état 17:58 ; idem p10, p13, c14, et la timeline 16:55 et 16:56 (c04, 09). Même cause que l'étape 1 : `firestore_serialization.dart:9-19` rend des `DateTime` UTC, `date_utils.dart` les formate sans `toLocal()`. Nouveaux effets propres au chat : `formatChatDaySeparator` (`date_utils.dart`, construit `DateTime(dt.year, dt.month, dt.day)` à partir des composantes UTC) et `isDifferentDay` comparent des jours UTC.

**Exemples.** Message envoyé le 7 déc. à 00:30 à Paris = 23:30 UTC le 6 : il s'affiche « 23:30 », sous un séparateur « Hier », alors qu'il date d'aujourd'hui. Deux messages à 00:30 et 01:30 heure de Paris (23:30 et 00:30 UTC) sont séparés par un séparateur de jour au milieu de la même journée locale, le premier sous « Hier », le second sous « Aujourd'hui ». À l'inverse, 23:50 et 00:10 heure de Paris, de part et d'autre de minuit, restent sous le même séparateur. En heure d'été la fenêtre fautive va de 00:00 à 02:00. Au Sénégal (UTC+0) le défaut est invisible, ce qui explique qu'il ait pu passer. Effet secondaire : au lendemain du passage à l'heure d'été, `todayDay.difference(day).inDays` vaut 0 pour un écart de 23 h, et les messages de la veille s'affichent sous « Aujourd'hui ». La fenêtre d'édition de 15 min (`chat_page.dart:327-332`) compare des instants et n'est pas touchée par le fuseau, seulement par l'horloge de l'appareil (cf. E2-03).

**Correctif.** Un seul correctif partagé avec l'étape 1 : convertir en local à l'entrée de chaque fonction de `date_utils.dart` (`formatTime`, `formatAbsoluteDateTime`, `formatChatDaySeparator`, `isDifferentDay`, format du jour de semaine), et calculer l'écart en jours sur des dates calendaires (`DateTime.utc(y, m, d)` construits à partir des composantes locales) pour neutraliser le changement d'heure. Tests unitaires avec un fuseau Europe/Paris, cas 00:30 et lendemain de changement d'heure.

### E2-08 [mineur] La double coche signifie « écran de chat monté », pas « lu »

**Preuves.** `chat_page.dart:102-104` marque lu au montage, `:829-842` à chaque nouvel événement du flux, sans tester que la route est au premier plan ni que l'application est active. Le chat reste monté quand on ouvre le profil depuis l'en-tête, ou quand l'application passe en arrière-plan tant que l'écoute Firestore vit. `isRead` (`:1464`) = un autre uid dans `readBy`, que l'émetteur peut préremplir (E2-03). `markMessagesRead` ne regarde que les 100 derniers messages (`firestore_chat_repository.dart:118-140`). Les accusés de lecture ne figurent ni dans la spec ni dans le modèle canonique.

**Impact.** Faible aujourd'hui, mais la double coche sert d'argument en cas de litige (« vous aviez lu mon message d'annulation »).

**Correctif.** Ne marquer lu que si `ModalRoute.of(context)?.isCurrent` et l'état de cycle de vie `resumed` ; remarquer au retour au premier plan. Documenter `readBy` dans le modèle canonique.

### E2-09 [mineur] En-tête de chat asymétrique

**Preuves.** c06 (client) : avatar, nom, pictogramme, chevron vers le profil du prestataire. p01 (prestataire) : nom seul, sans avatar ni lien. `chat_page.dart:843-873` ne rend l'en-tête riche que si l'autre est le prestataire.

**Impact.** Le prestataire ne peut pas vérifier d'un geste la note et les avis du client depuis le chat, alors que `_ClientSummary` existe dans le détail.

**Correctif.** Même en-tête des deux côtés ; côté prestataire, le tap ouvre le résumé client ou le détail de la réservation.

### E2-10 [mineur] Pas de majuscule automatique dans le champ de message

**Preuves.** c08 « salut », p12 « ok ». `chat_page.dart:2348-2352` (et le champ de légende `:2038-2041`) ne définit pas `textCapitalization`. Les suggestions en anglais (c07) viennent du clavier du simulateur, pas de l'application.

**Correctif.** `textCapitalization: TextCapitalization.sentences` sur les deux champs.

### E2-11 [mineur] « Itinéraire » et « Distance estimée » affichés au client vers sa propre adresse

**Preuves.** c03, c04 : le client voit « Distance estimée : ~7.9 km » et « Itinéraire » vers « Dakar, Région de Dakar, Sénégal ». `booking_detail_page.dart:1059-1101` n'applique aucun filtre de rôle ; la distance est mesurée depuis la zone d'intervention du prestataire.

**Impact.** Bruit visuel côté client, et l'adresse au niveau de la ville rend l'itinéraire peu utile même pour le prestataire (précision de l'adresse : étape 1).

**Correctif.** Réserver distance et itinéraire au prestataire.

### E2-12 [mineur] Barre d'onglets réduite qui chevauche le contenu

**Preuves.** c04, c05 et 09 : le bouton flottant avec la pastille « 6 » recouvre la ligne « Service à venir » de la timeline.

**Correctif.** Marge basse du `ListView` égale à la hauteur de la barre réduite.

### E2-13 [mineur] L'envoi attend l'accusé du serveur

**Preuves.** `firestore_chat_repository.dart:58-66` attend `ref.set` puis `ref.get` ; `_send` (`chat_page.dart:215-275`) garde `_sending` à vrai pendant ce temps. Hors ligne, le `set` ne se résout qu'au retour du réseau : le bouton reste en envoi et l'icône d'horloge prévue pour l'état en attente n'est presque jamais visible.

**Correctif.** Ne pas attendre le `set` pour vider le champ ; laisser le flux local afficher l'horloge.

### E2-14 [mineur] Écarts de documentation

Absents de `domain-model-canonical.md` et de la spec : champs `readBy`, `edited`, `deleted`, `reactions`, `replyTo*` des messages, sous-collection `typing`, type `system` (présent dans l'énumération mais pas dans la table ChatMessage), type de notification `booking_cancelled`, champ `audioMessageUrl` de la réservation. La table des Cloud Functions de la spec limite encore `cancelBooking` à requested. Mettre à jour en même temps que E2-03 et E2-04.

## Questions produit ouvertes

1. **Téléphone : automatique ou volontaire ?** La spec dit lisible par les deux dès l'acceptation, le code fait un partage volontaire par chacun. Lequel garder, et faut-il un partage mutuel (je ne vois le numéro de l'autre que si je partage le mien) ?
2. **Durée de visibilité du numéro** après done (7 jours ? 30 ?), et retrait possible à tout moment ?
3. **Blocage pendant une réservation active** : annulation automatique, ou blocage refusé tant qu'une réservation est en cours, avec renvoi vers « Annuler » puis « Signaler » ? Qui reçoit quelle notification ?
4. **Fenêtre de démarrage** : à partir de quand « Démarrer le service » est-il permis (2 h avant ? le jour J ?) et l'auto-clôture doit-elle partir de `startedAt` ou de `scheduledAt` ?
5. **Chat après annulation** : lecture seule (invariant) ou inaccessible (spec) ?
6. **Chat après done** : verrou immédiat, ou délai de 24 à 48 h pour les suites pratiques (objet oublié, facture) ?
7. **Carte récapitulative** : faut-il y afficher l'adresse complète, sachant que le chat est lisible par la modération ?
8. **Accusés de lecture** : utiles en MVP, ou une simple coche « envoyé » suffit-elle ?
9. **Un fil par réservation ou par paire** de personnes ? Aujourd'hui un fil par réservation, sans élément pour les distinguer.

## Top 10 priorisé

1. **E2-01** Garde de date serveur sur `markInProgress`, bouton masqué avant la fenêtre avec confirmation, auto-clôture calculée depuis `max(startedAt, scheduledAt)`.
2. **E2-02** Blocage sur réservation active : décision produit, puis fonction serveur (annulation, coupure du numéro pour la paire, signalement interne), texte de confirmation exact, historique conservé en lecture seule.
3. **E2-03** Durcir la règle de création des messages : liste blanche de types et de champs, `createdAt == request.time`, `readBy` vide, `system` réservé au serveur.
4. **E2-04** Verrou du chat sur cancelled (règle et bannière), lien « Voir l'historique » dans le détail, alignement de la spec sur l'invariant.
5. **E2-07** Conversion en heure locale et jours calendaires dans `date_utils.dart`, correctif commun avec l'étape 1, tests Europe/Paris.
6. **E2-05** Carte récapitulative écrite par `acceptBooking`, sous-titre « service, date » dans l'en-tête et la liste des chats.
7. **E2-06** Partage du numéro : confirmation, retrait, message système d'information, libellés clairs, et décision spec automatique ou volontaire.
8. **E2-06** Visibilité du numéro : création refusée sur done, lecture coupée N jours après `doneAt`.
9. **E2-08** Accusés de lecture fondés sur la route au premier plan et l'application active.
10. **Lot de finition** E2-09, E2-10, E2-11, E2-12, E2-13, E2-14 : en-tête symétrique, majuscule automatique, itinéraire réservé au prestataire, marge sous la barre réduite, envoi non bloquant, documentation.

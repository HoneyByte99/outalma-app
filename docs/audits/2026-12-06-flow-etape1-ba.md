# Audit BA du parcours de réservation, étape 1 (demande puis acceptation)

Date : 2026-12-06. Périmètre : test de bout en bout sur deux simulateurs iOS (fuseau Paris, UTC+1), émulateurs Firebase et données du seed. Côté client : Awa Diop demande « Nounou à temps plein » (Moussa Ndiaye) pour le jeudi 10 décembre à 10:00 à Dakar. Côté prestataire : Moussa Ndiaye accepte la demande.

Sources lues : docs/PROJECT_SPEC.md, .claude/rules/booking-invariants.md, docs/domain-model-canonical.md, docs/known-gaps.md, CLAUDE.md, le code de la feuille de réservation, de la couche application et de la couche data, les Cloud Functions (functions/src/index.ts), firebase/firestore.rules et scripts/emulators/seed.js. Captures : flow/1-reservation (01 à 29) et flow/1-reservation-prestataire (01 à 09).

Aucun code n'a été modifié. Les numéros de ligne correspondent à l'état du dépôt au 2026-12-06.

## 1. Verdict

Le parcours fonctionne de bout en bout (la demande est créée, reçue, acceptée, le chat est ouvert), mais il n'est pas fiable sur trois points qui touchent au cœur du produit :

1. **L'heure n'est pas fiable.** Toutes les dates lues dans Firestore sont affichées en UTC. Un client en France voit un rendez-vous une heure plus tôt que celui qu'il a choisi (10:00 devient 09:00), et les horodatages de la timeline sont décalés. La grille de créneaux est générée dans le fuseau de l'appareil alors que les heures de travail et les blocages du prestataire sont en « heure murale UTC ». Ajouter un simple toLocal() ne suffit pas : il faut décider dans quel fuseau vit un rendez-vous (recommandation : celui du lieu de la prestation, donc Dakar).
2. **Les règles de disponibilité ne sont pas appliquées.** Une demande peut partir sans date, ou avec une date et sans créneau. Dans ce cas l'app envoie 09:00 en silence, y compris un jour entièrement bloqué. Le serveur ne vérifie ni les heures de travail ni les créneaux bloqués. Côté client, le calcul des créneaux libres repose sur une requête que les règles Firestore interdisent probablement : il ne voit donc pas les réservations des autres clients.
3. **Le cycle de vie peut être court-circuité.** « Démarrer le service » est disponible dès l'acceptation, quatre jours avant la date, sans aucune garde serveur. Combiné à la clôture automatique 48 h après le démarrage, une prestation peut passer à « terminée » (avis ouverts) avant même d'avoir eu lieu.

Le reste relève de la simplification : un message pré-rempli qui contredit la demande, un brouillon perdu au moindre tap hors de la feuille, une adresse au niveau de la ville acceptée, une redirection après envoi qui ne montre pas la demande, un onboarding rejoué pour un compte déjà connecté, un partage du numéro en double opt-in.

En l'état, il ne faut pas lancer de test utilisateur en France ni avec la diaspora avant d'avoir corrigé F1, F2 et F4.

## 2. Carte du parcours tel qu'il s'exécute

Légende : **Nécessaire** (garder), **Simplifiable** (garder mais alléger), **Supprimable** (retirer).

### 2.1 Côté client (Awa Diop)

| # | Étape réelle | Capture | Verdict | Commentaire |
|---|---|---|---|---|
| C1 | Accueil, tap sur la carte du service | 01 | Nécessaire | Le filtre « Tout le Sénégal » affiche aussi un service situé à « Paris 11e » (voir F20). |
| C2 | Chargement (squelette) puis fiche service | 02, 03 | Nécessaire | L'avertissement marketplace apparaît ici, puis de nouveau dans la feuille (C6). |
| C3 | « Demander ce service » : feuille étape 1, message pré-rempli générique | 04 | Simplifiable | Le message arrive en premier alors que c'est l'information la moins structurante. Le texte pré-rempli contredit la suite (F5). |
| C4 | Étape 2 : « Choisir une date » ouvre un sélecteur modal (pré-sélection au lendemain), puis OK | 05, 06, 19 | Simplifiable | Trois taps pour une date. Le sélecteur propose des jours bloqués (F9). |
| C5 | Jours sans créneau : bandeau « Aucun créneau libre », mais « Continuer » reste actif | 07, 08 | Supprimable (l'impasse) | L'utilisateur découvre l'indisponibilité après coup, et peut quand même continuer (F2, F9). |
| C6 | Choix du créneau 10:00, libellé « (optionnel) » | 09, 10, 20, 21 | Nécessaire | Le créneau est en réalité indispensable à la cohérence du système (F2). |
| C7 | Étape 3 : adresse, erreur rouge affichée avant toute saisie | 11, 22 | Simplifiable | Erreur prématurée. Pas de pré-remplissage avec l'adresse enregistrée ou la dernière utilisée (F7). |
| C8 | Saisie au clavier, le clavier masque « Envoyer » | 12, 23 | Simplifiable | Il faut fermer le clavier pour envoyer. |
| C9 | Choix d'une suggestion : la liste reste ouverte, « OK » du clavier ne la ferme pas | 13, 14, 15, 24, 25 | Simplifiable | Deux gestes de plus pour rien. « Dakar, Région de Dakar, Sénégal » est accepté comme adresse (F7). |
| C10 | Tap hors de la feuille : feuille fermée, brouillon perdu, retour à l'étape 1 | 16, 17 | Supprimable | Perte totale du brouillon sans confirmation (F6). |
| C11 | Seconde tentative complète, puis « Envoyer la demande » et spinner | 18 à 27 | Nécessaire | Aucun récapitulatif avant envoi (date, heure, adresse, message). |
| C12 | Retour sur « Mes réservations », onglet « En cours », jour courant ; la nouvelle demande n'est pas visible | 28 | Simplifiable | Il faut taper le 10 décembre dans le calendrier pour la retrouver (F8). |
| C13 | Carte de la demande : « Prévu : 10 déc., 09:00 » au lieu de 10:00 | 29 | Bloquant | Bug d'heure (F1). |

Compte réel : environ 11 taps plus la saisie de l'adresse pour le chemin nominal, contre « 3 étapes max » visées par la spec (section 1, pilier Uber).

### 2.2 Côté prestataire (Moussa Ndiaye)

| # | Étape réelle | Capture | Verdict | Commentaire |
|---|---|---|---|---|
| P1 | Demande d'autorisation des notifications au premier écran de l'onboarding | 01 | Simplifiable | Demandée avant toute explication. À demander en contexte (par exemple au premier service publié ou à la première demande envoyée). |
| P2 | Onboarding en 4 écrans alors que le compte est déjà connecté | 02 | Supprimable (pour un compte connecté) | Le drapeau est local à l'appareil (F12). |
| P3 | Dernier écran : phrase « En continuant, vous acceptez » plus case à cocher, bouton principal « Explorer sans compte » | 03, 04 | Simplifiable | Double consentement sur le même écran, libellé faux pour un compte connecté (F12). |
| P4 | Tableau de bord prestataire | 05 | Nécessaire | Il invite à « Vérifier mon identité » alors que le client voit un badge vérifié (F19). |
| P5 | Missions puis Demandes : carte de la demande « Prévu : 10 déc. à 09:00 », note 4.1 sans libellé | 06 | Nécessaire | Carte peu lisible : ni nom du client, ni libellé de la note, deux dates sans libellé (F17). |
| P6 | Détail : client, service, message, créneau, adresse avec distance, Refuser / Accepter | 07 | Nécessaire | Pas de statut en tête, pas de vue sur l'agenda du jour (spec : « Voir demande + calendrier »). Refuser part en un tap (F14). |
| P7 | Accepter, snackbar « Demande acceptée » | 08 | Nécessaire | RAS sur le principe. |
| P8 | Après acceptation : contact « Numéro non encore partagé » plus « Partager mon numéro », chat, timeline « Demande envoyée 16:55 » à 17:55, bouton « Démarrer le service » | 09 | Simplifiable (contact), Bloquant (Démarrer) | Partage manuel des deux côtés (F11). Démarrage possible quatre jours avant (F4). Horodatages en UTC (F1). |

## 3. Constats

Chaque constat indique sa gravité (**bloquant**, **majeur**, **mineur**), les preuves, l'impact et la correction recommandée.

### F1. Heures affichées en UTC et grille de créneaux dans un fuseau incohérent (bloquant)

**Preuves**
- Capture 10 : le créneau 10:00 est sélectionné. Captures 29 (client) et 06, 07 (prestataire) : « 10 déc., 09:00 ». Capture 09 (prestataire) : « Demande envoyée 6 déc., 16:55 » alors que l'horloge indique 17:55.
- Écriture : lib/src/features/booking/booking_request_sheet.dart:235-245 construit un DateTime **local** (10:00 heure de Paris), puis lib/src/application/booking/create_booking_use_case.dart:33 envoie scheduledAt.toUtc(), soit 09:00Z. L'instant stocké est juste.
- Lecture : lib/src/data/firestore/firestore_serialization.dart:9-19 renvoie toujours un DateTime **UTC** (raw.toDate().toUtc()).
- Affichage : DateFormat formate les champs du DateTime tel quel, donc l'heure UTC. Un seul endroit appelle toLocal() dans toute l'app (lib/src/features/provider/identity/identity_status_page.dart:115 et 124).

**Cause racine confirmée** : la donnée est un instant correct, mais tous les affichages formatent la valeur UTC sans conversion. Le décalage vaut zéro au Sénégal (UTC+0 toute l'année), ce qui explique que le bug soit passé inaperçu. Il vaut une heure en France l'hiver, deux heures l'été.

**Endroits touchés** (grep de DateFormat, formatTime, formatAbsoluteDate, formatAbsoluteDateTime, formatRelativeTime, formatChatDaySeparator et isSameDay sur des dates Firestore) :

| Fichier:ligne | Ce qui est affiché | Donnée |
|---|---|---|
| lib/src/core/utils/date_utils.dart:12-22 | formatRelativeTime (nom du jour, date), formatAbsoluteDate, formatAbsoluteDateTime, formatTime | toutes les dates passées en paramètre |
| lib/src/core/utils/date_utils.dart:27-44 | formatChatDaySeparator et isDifferentDay comparent des champs UTC à DateTime.now() local | séparateurs du chat |
| lib/src/features/booking/booking_detail_page.dart:32-36 | _formatSchedule (bloc « Créneau ») | scheduledAt |
| lib/src/features/booking/booking_detail_page.dart:913 | timeline (Demande envoyée, acceptée, etc.) | createdAt, acceptedAt, startedAt, doneAt... |
| lib/src/features/booking/booking_list_page.dart:428-431 | « Prévu : ... » sur la carte client | scheduledAt |
| lib/src/features/booking/booking_list_page.dart:376 | « Demande du ... » | createdAt |
| lib/src/features/booking/booking_list_page.dart:197-199 et 239-242 | filtre par jour et pastilles du calendrier (isSameDay sur champs UTC) | scheduledAt |
| lib/src/features/provider/provider_inbox_page.dart:278 et 286-289 | date de la demande et « Prévu : ... à ... » | createdAt, scheduledAt |
| lib/src/features/provider/provider_calendar_page.dart:262, 326 | rattachement des réservations à un jour (isSameDay) | scheduledAt |
| lib/src/features/provider/provider_calendar_page.dart:476-479, 511, 564-567 | date, jour et heure des réservations dans l'agenda | scheduledAt |
| lib/src/features/chat/chat_page.dart:1004, 1153, 1539 | heure des messages et séparateurs de jour | createdAt |
| lib/src/features/chat/chats_list_page.dart:262 | heure ou jour du dernier message | lastMessageAt |
| lib/src/features/notifications/notifications_page.dart:395 | date des notifications anciennes | createdAt |
| lib/src/application/provider/provider_providers.dart:208-228 | réservations « du jour » utilisées pour calculer les créneaux : compare les champs UTC de scheduledAt au jour local choisi | scheduledAt |

Cas à part, cohérents entre eux mais sur une autre convention : les créneaux bloqués sont écrits et relus en « heure murale UTC » (lib/src/domain/models/blocked_slot.dart:3-6 et 45-52, provider_calendar_page.dart:635-636 et 920-942). Le seed écrit les blocages journée entière à 12:00 UTC (scripts/emulators/seed.js:689-693) : ils sont robustes au fuseau, ce qui explique que les 9 et 14 décembre soient bien vides (captures 07, 08).

**Même confusion dans le calcul des créneaux** (booking_request_sheet.dart:450-499) :
- Heures de travail : profile.effectiveHourStart et effectiveHourEnd (8 à 18 pour ce prestataire) sont appliquées comme **heures locales de l'appareil** (ligne 476). Pour un client à Paris, la grille 08:00 à 17:00 correspond en réalité à 07:00 à 16:00 à Dakar, hors des heures du prestataire.
- Heures passées : comparaison locale contre locale (ligne 477), cohérente.
- Blocages : blocksStart compare l'heure **locale** du créneau à l'heure **UTC** du blocage (blocked_slot.dart:50-51). À Paris, un blocage de 10:00 à 12:00 heure de Dakar masque les chips 10:00 et 11:00 de Paris, soit 09:00 à 11:00 à Dakar : décalé d'une heure.
- Réservations existantes : la différence est calculée sur des instants (ligne 482), donc juste en absolu, mais le filtre du jour (provider_providers.dart:223-225) prend le jour UTC.
- Serveur : la fenêtre de ±60 min (functions/src/index.ts:344-370) travaille sur des instants, donc elle est cohérente.
- Rappels : sendBookingReminders formate l'heure dans le fuseau du **pays du compte client** (functions/src/index.ts:1250-1251 et 1307-1311). C'est une troisième convention, ni l'appareil ni le lieu.

**Impact** : client et prestataire voient une heure différente de celle choisie dès que l'appareil n'est pas en UTC. La diaspora (client en France qui réserve pour sa famille à Dakar) est précisément la cible la plus exposée. Si l'on corrige seulement l'affichage avec toLocal(), le client parisien verra 10:00 et le prestataire dakarois 09:00. Chacun aura « raison » dans son fuseau, mais le client dira « 10 h » à sa famille sur place, et ce sera faux.

**Question produit et recommandation** : un rendez-vous est une **heure murale du lieu de la prestation**, pas un instant à convertir dans le fuseau de l'appareil. Les **événements** (envoi, acceptation, message de chat, notification) sont en revanche des instants, à afficher dans le fuseau de l'appareil.
- Recommandation : afficher et choisir le rendez-vous dans le fuseau du lieu de la prestation. Aujourd'hui, le serveur impose que la prestation soit au Sénégal (functions/src/index.ts:185-210), donc c'est Africa/Dakar. Quand le fuseau de l'appareil diffère, ajouter la mention « heure de Dakar » à côté de l'heure.
- Mise en œuvre conseillée : ajouter au booking un champ timeZone (par exemple Africa/Dakar) fixé par le serveur à partir du pays de l'adresse. Générer la grille de créneaux, appliquer heures de travail et blocages, et formater scheduledAt dans ce fuseau (paquet timezone). Garder l'instant UTC en base. Ne pas coder en dur « Dakar = UTC », sinon l'ouverture de la France recréera le bug.
- Événements : un utilitaire unique formatEventTime(dt) qui appelle toLocal(), utilisé par date_utils, la timeline, le chat et les notifications.
- Serveur : aligner les rappels sur booking.timeZone plutôt que sur le pays du compte.
- Tests : tests unitaires avec un fuseau d'appareil forcé (Paris, puis Dakar) sur la grille de créneaux, blocksStart, le filtre du jour et le formatage.

### F2. Date et créneau facultatifs : envoi silencieux à 09:00, même un jour bloqué ; le serveur ne vérifie pas la disponibilité (bloquant)

**Preuves**
- Le libellé « Sélectionnez un créneau (optionnel) » apparaît en 05, 07, 09 (lib/l10n/app_fr.arb:445).
- booking_request_sheet.dart:250-258 : à l'étape 2, « Continuer » n'est bloqué que si le prestataire est en pause. On peut donc avancer sans date, ou avec une date sans créneau (captures 07 et 08 : bandeau « Aucun créneau libre » et « Continuer » actif).
- booking_request_sheet.dart:235-245 : si une date est choisie sans créneau, _scheduledAt prend **09:00 par défaut**. Ce 09:00 n'est montré nulle part au client et n'est jamais confronté aux blocages ni aux heures de travail.
- functions/src/index.ts:242-253 : scheduledAt est facultatif côté serveur, seule une date dans le passé est refusée. Les lignes 341-370 vérifient uniquement le chevauchement de ±60 min avec une autre réservation. **Aucune vérification des créneaux bloqués ni des heures de travail.** La spec (section 6) indique bien « scheduledAt? ».

**Impact** : un client peut envoyer une demande pour le 9 décembre (jour de congé bloqué) : elle partira pour 09:00, une heure qu'il n'a jamais choisie et que le prestataire verra comme un choix du client. Une demande sans date du tout n'a ni rappel, ni pastille dans les calendriers, ni contrôle de chevauchement. Elle est aussi triée par date de création. La règle « offrir uniquement des créneaux libres » (known-gaps, Round 2) n'est donc qu'une aide visuelle, pas une règle.

**Correction recommandée**
- Rendre date **et** créneau obligatoires dans l'app : retirer « (optionnel) » et désactiver « Continuer » tant qu'aucun créneau n'est choisi. Supprimer la valeur par défaut de 09:00.
- Côté serveur, dans createBooking : scheduledAt obligatoire, à l'intérieur des heures de travail du prestataire (dans le fuseau du lieu, voir F1) et hors créneaux bloqués. Le serveur reste la source de vérité, comme pour les zones.
- Si le produit veut garder un mode « à convenir », en faire un choix explicite (« Je préfère convenir de l'heure avec le prestataire ») qui envoie scheduledAt nul. L'afficher comme tel des deux côtés, sans heure inventée.

### F3. Les créneaux libres sont calculés côté client sur des données incomplètes, et les erreurs sont masquées (majeur)

**Preuves**
- booking_request_sheet.dart:461-468 lit providerBookingsForDateProvider, qui interroge **toutes** les réservations du prestataire (lib/src/data/repositories/firestore_booking_repository.dart:29-34, where providerId == X).
- firebase/firestore.rules:473-481 : allow list uniquement pour un participant (customerId ou providerId égal à l'appelant). Une requête filtrée seulement sur le providerId d'un autre utilisateur ne peut pas prouver la règle : Firestore la refuse en entier.
- booking_request_sheet.dart:495-497 : le catch avale toute erreur et affiche une liste vide, donc le même message « Aucun créneau libre » qu'un vrai jour plein.
- Les créneaux du 10 décembre se sont pourtant affichés (capture 09). L'explication la plus probable : le SDK renvoie d'abord le cache local, qui ne contient que les réservations d'Awa avec ce prestataire, avant le refus du serveur. À confirmer par un test de règles sur l'émulateur (il n'existe aujourd'hui aucun test « list bookings by providerId » dans tests/firestore.rules.test.ts).
- Quand le serveur refuse un chevauchement, le message affiché est le texte anglais du serveur (« The provider already has a booking around this time. », functions/src/index.ts:364-367), via le repli e.message de booking_request_sheet.dart:402-415. Le commentaire de la ligne 405 affirme que les autres refus sont déjà en français : c'est faux pour « Provider is currently unavailable. », « scheduledAt must be in the future. », « Service is not published. ».

**Impact** : la grille propose des heures déjà prises par d'autres clients. Le refus n'arrive qu'à l'envoi, en anglais. Une panne réseau ou un refus de permission se présente comme « jour complet ».

**Correction recommandée** : déplacer le calcul des disponibilités sur le serveur. Une callable getAvailableSlots(providerId, date) qui applique heures de travail, blocages, réservations actives et heures passées dans le fuseau du lieu, et réutilise le même code que la validation de createBooking. Sinon, une projection publique sans données personnelles (par exemple provider_busy/{uid} avec de simples plages). Distinguer l'état d'erreur (« Impossible de charger les disponibilités, réessayer ») de l'état « aucun créneau ». Mapper tous les refus de createBooking sur un details.code stable, avec un texte français, comme pour BOOKING_OUTSIDE_ZONES.

### F4. « Démarrer le service » disponible dès l'acceptation, sans garde de date, et clôture automatique 48 h après (bloquant)

**Preuves**
- Capture 09 : le bouton « Démarrer le service » est disponible le 6 décembre pour un rendez-vous le 10.
- lib/src/features/booking/booking_detail_page.dart:138-143 : la barre s'affiche dès status == accepted, sans condition de date.
- functions/src/index.ts:811-851 (markInProgress) : contrôle du statut et de l'appelant seulement, aucune comparaison avec scheduledAt.
- functions/src/index.ts:1389-1455 (autoCloseStaleBookings) : passe en done tout booking in_progress depuis plus de 48 h.

**Impact** : un tap par erreur (le bouton est le CTA principal de l'écran) déclenche la notification « service commencé » au client quatre jours avant. Puis, 48 h plus tard, la réservation passe automatiquement en « terminée », ce qui ouvre les avis bilatéraux **avant** que la prestation ait eu lieu. Cela fausse la réputation, qui est le pilier de confiance du produit. Il n'existe pas non plus de retour arrière de in_progress vers accepted.

**Correction recommandée**
- Côté serveur, markInProgress refuse si now < scheduledAt moins une marge (proposition : 2 h ; à arbitrer, voir Q4). Code d'erreur stable, texte en français.
- Côté app, afficher le bouton désactivé avec « Disponible le 10 déc. à partir de 08:00 », ou ne pas l'afficher du tout et mettre en avant le chat et l'itinéraire.
- Option complémentaire : compter la clôture automatique à partir du plus tardif de startedAt et scheduledAt.

### F5. Message pré-rempli générique qui contredit la demande (majeur)

**Preuves** : captures 04 et 18. Texte : « Bonjour, je suis intéressé(e) par votre service ... Pouvez-vous me contacter pour convenir d'un rendez-vous ? » (lib/l10n/app_fr.arb:436, injecté par booking_request_sheet.dart:108-115). Le prestataire le reçoit tel quel (captures 06, 07) avec une date, un créneau et une adresse déjà fixés. Comme le champ est pré-rempli, la condition « message non vide » (ligne 251) est toujours remplie.

**Impact** : le message n'apporte aucune information et laisse croire que le rendez-vous reste à fixer. Le prestataire ne sait pas ce qu'on attend de lui (âge des enfants, durée, surface...). Il n'a aucune base pour accepter en connaissance de cause.

**Correction recommandée** : champ vide avec une indication propre à la catégorie (par exemple pour la garde d'enfants : « Nombre et âge des enfants, horaires, besoins particuliers »). Le placer en dernière étape, juste avant un récapitulatif. Le rendre facultatif, ou exiger un minimum de caractères, au choix du produit (Q5). Le mode vocal existant convient bien au public peu alphabétisé : le mettre en avant.

### F6. Un tap hors de la feuille efface tout le brouillon (majeur)

**Preuves** : captures 16 et 17. lib/src/features/shared/app_sheet.dart:25-50 ouvre showModalBottomSheet avec isDismissible par défaut (vrai), sans PopScope ni confirmation. L'état du brouillon vit dans le State de la feuille (booking_request_sheet.dart:60-90) et disparaît avec elle.

**Impact** : trois étapes et une adresse perdues pour un geste involontaire, fréquent sur une feuille à 85 % de hauteur dont le haut laisse voir la page.

**Correction recommandée** : dès que le brouillon diffère de l'état initial, demander confirmation (« Abandonner la demande ? ») au tap extérieur, au glissement et au retour. Mieux encore, conserver le brouillon par service (provider Riverpod gardé en vie le temps de la session) et le restaurer à la réouverture.

### F7. Étape adresse : erreur avant saisie, adresse au niveau de la ville acceptée, liste de suggestions et clavier gênants (majeur)

**Preuves**
- Captures 11 et 22 : « L'adresse est requise ... » en rouge dès l'arrivée sur l'étape (booking_request_sheet.dart:1499-1507, affiché tant que le champ est vide, avec la couleur d'erreur).
- Captures 14, 25, 26 : « Dakar, Région de Dakar, Sénégal » est accepté. Le détail prestataire affiche « Distance estimée : ~7.9 km » (07), calculée sur le centre de la ville. Le serveur n'exige ni coordonnées ni précision (functions/src/index.ts:223-225, « intentionally permissive for MVP »). Le contrôle de zone ne s'applique qu'en présence de coordonnées.
- Captures 14, 15, 25 : la liste de suggestions reste affichée après un choix, et « OK » du clavier ne la ferme pas. Captures 12 et 23 : le clavier masque « Envoyer la demande ».
- Pas de pré-remplissage avec l'adresse enregistrée (l'icône de favori, sans libellé, existe pourtant) ni avec la dernière adresse utilisée.

**Impact** : le prestataire « se déplace toujours », mais il reçoit une ville au lieu d'une adresse. La distance affichée est trompeuse. Au Sénégal, l'adressage passe souvent par des repères, que l'app ne permet pas de saisir. Les frictions de saisie se cumulent sur l'étape la plus longue.

**Correction recommandée**
- Afficher l'erreur seulement après une tentative d'envoi ou une sortie du champ ; avant, un simple libellé neutre.
- Pré-remplir avec l'adresse par défaut ou la dernière utilisée, modifiable en un tap.
- Refuser une suggestion de type ville ou région (types Places locality ou administrative_area), ou exiger un champ « Précisions / repère » (quartier, immeuble, point de repère) quand l'adresse n'est pas au niveau de la rue.
- Fermer la liste après un choix, fermer le clavier sur « OK », garder le bouton d'envoi visible au-dessus du clavier.
- Côté serveur : addressSnapshot obligatoire avec coordonnées, cohérent avec la règle « le prestataire se déplace toujours ».

### F8. Après l'envoi, le client ne voit pas sa demande ; « En cours » mélange deux sens (majeur)

**Preuves**
- booking_request_sheet.dart:395-401 : context.go(AppRoutes.bookings) et une snackbar. Capture 28 : la liste s'ouvre sur aujourd'hui, la nouvelle demande est hors écran sous deux réservations du jour. Il faut taper le 10 dans le calendrier (capture 29).
- lib/src/features/booking/booking_list_page.dart:108-118 : l'onglet « En cours » regroupe requested, accepted et in_progress. Or « En cours » est aussi le libellé du statut in_progress (lib/l10n/app_fr.arb:289 et 293). Sur la capture 28, l'onglet « En cours » contient des cartes « En cours » et « En attente ». Même ambiguïté chez le prestataire (inboxTabActive, ligne 559). L'onglet « Terminées » contient aussi les demandes refusées et annulées.
- Tri par date de rendez-vous croissante (booking_list_page.dart:203-208), sans séparer le passé : une demande dont la date est dépassée apparaît en tête.

**Impact** : pas de confirmation visible de ce qui a été envoyé, doute sur la réussite, vocabulaire de statut brouillé.

**Correction recommandée** : après l'envoi, ouvrir le détail de la nouvelle réservation (l'id est renvoyé par createBooking, create_booking_use_case.dart:55-60), avec un en-tête « Demande envoyée, en attente de réponse de Moussa ». Renommer les onglets « À venir » et « Historique » (ou « Actives » et « Passées »), et réserver « En cours » au statut. Dans « À venir », grouper par statut (« En attente de réponse », « Confirmées », « En cours »).

### F9. Le sélecteur de date propose des jours entièrement bloqués (majeur)

**Preuves** : captures 06, 07, 08. booking_request_sheet.dart:424-441 appelle showDatePicker sans selectableDayPredicate. Les 9 et 14 décembre sont bloqués dans le seed (scripts/emulators/seed.js:688-694), et l'utilisateur ne l'apprend qu'après avoir choisi.

**Impact** : essais à l'aveugle, trois taps par essai.

**Correction recommandée** : remplacer le sélecteur modal par une bande horizontale de jours (14 à 30 jours) où chaque jour affiche son état (complet, bloqué, nombre de créneaux libres), alimentée par la callable de F3. À défaut, griser les jours bloqués avec selectableDayPredicate. Proposer d'emblée le premier jour disponible.

### F10. Unité de réservation : créneau d'une heure alors que le service est vendu à la journée (majeur, question produit)

**Preuves** : capture 03, « Nounou à temps plein, 6 500 F CFA/jour », description « du lundi au vendredi ». La grille propose des créneaux d'une heure (booking_request_sheet.dart:475-489). Le contrôle serveur de chevauchement est de ±60 min (functions/src/index.ts:344-370). Le modèle Service ne porte aucune durée.

**Impact** : un prestataire « à la journée » peut recevoir jusqu'à dix demandes le même jour. Rien n'indique au client combien de temps il réserve. Le calcul de disponibilité est faux pour toute prestation de plus d'une heure (ménage, jardinage, peinture).

**Correction recommandée** : ajouter une durée au service, ou une durée estimée saisie par le client pour un service à l'heure. Pour priceType journée, réserver la journée entière (pas de chip horaire, ou une heure d'arrivée seulement). Bloquer [début, début + durée] dans les contrôles client et serveur.

### F11. Contact : partage manuel du numéro des deux côtés, en écart avec la spec (majeur)

**Preuves** : capture 09, « Numéro non encore partagé » plus « Partager mon numéro ». booking_detail_page.dart:466-600 : chaque participant doit taper pour partager le sien. La règle de lecture est conforme (firebase/firestore.rules:30-33 et 613-641 : lisible si status est accepted, in_progress ou done, et le numéro doit être celui du compte). En revanche, PROJECT_SPEC section 0.4 dit que le numéro « devient lisible pour les deux participants dès que le booking est accepted », et le flux de la section 3 parle de « contact déverrouillé » à l'acceptation.

**Impact** : pour un public qui passe par l'appel et WhatsApp, le contact reste bloqué tant que l'autre partie n'a pas pensé à taper le bouton. Il faut deux actions et deux personnes. La promesse « contact débloqué après acceptation » n'est pas tenue.

**Correction recommandée** (à arbitrer, Q6) : partage automatique des deux numéros par acceptBooking (écriture serveur des deux phoneShares depuis users.phoneE164), avec un réglage de retrait dans le profil. Variante minimale : à l'acceptation, une invite explicite « Partager mon numéro avec Awa ? » côté prestataire, et la même côté client à l'ouverture de la notification. Mettre la spec à jour dans les deux cas.

### F12. Onboarding rejoué pour un compte connecté, consentement en double, action principale incohérente (majeur)

**Preuves** : captures 01 à 04 côté prestataire. lib/src/app/router.dart:143-149 : l'onboarding passe avant toute vérification d'authentification, sur la base d'un drapeau **local à l'appareil** (lib/src/features/onboarding/onboarding_page.dart:105-109, SharedPreferences onboarding_done). Une session Firebase restaurée (réinstallation, nouveau simulateur) repasse donc par l'onboarding. Le dernier écran affiche à la fois « En continuant, vous acceptez » et une case à cocher, avec « Explorer sans compte » comme bouton principal (03, 04). L'inscription demande encore une fois les CGU (lib/src/features/auth/sign_up_page.dart:73 et 122), et termsAcceptedAt existe déjà sur le profil (lib/src/domain/models/app_user.dart:21).

**Impact** : friction et confusion (« sans compte » alors que l'on est connecté). Le consentement est demandé jusqu'à trois fois, sous deux formes contradictoires (acceptation implicite et case explicite).

**Correction recommandée** : si l'utilisateur est authentifié et que users.termsAcceptedAt existe, sauter l'onboarding et poser le drapeau local. Ne garder qu'une forme de consentement (la case explicite) et retirer la phrase « En continuant, vous acceptez ». Libellés : « Commencer » en principal, « J'ai déjà un compte » en secondaire. Demander l'autorisation des notifications plus tard, en contexte.

### F13. Demandes dont la date est passée toujours acceptables, sans expiration (majeur)

**Preuves** : functions/src/index.ts:391-452 (acceptBooking) ne compare pas scheduledAt à la date du jour. Le seed crée une demande requested datée de deux jours dans le passé pour le prestataire (scripts/emulators/seed.js:621), qui reste donc acceptable. La boîte « Demandes » est triée par date de création (lib/src/features/provider/provider_inbox_page.dart:125-126) et non par urgence. Aucune tâche planifiée ne fait expirer une demande sans réponse.

**Impact** : un prestataire peut accepter un rendez-vous déjà passé, ce qui ouvre un chat sans objet. Le client n'a jamais de réponse définitive : sa demande reste « En attente » indéfiniment.

**Correction recommandée** : acceptBooking refuse si scheduledAt est passé. Une tâche planifiée fait expirer les demandes requested dont la date est dépassée, ou sans réponse après N heures (statut cancelled avec cancelledBy system et un motif, pour rester dans la machine d'état canonique ; sinon un statut expired, à décider en Q3). Notifier le client. Trier la boîte par date de rendez-vous la plus proche.

### F14. Refus en un tap, sans confirmation ni motif (mineur)

**Preuves** : booking_detail_page.dart:1160-1190 (_reject appelle directement rejectBookingUseCase). Capture 07 : « Refuser » est à côté de « Accepter ».

**Impact** : action terminale et irréversible sur un tap mal placé. Le client ne sait pas pourquoi il est refusé (date, zone, type de besoin) et ne peut pas reformuler.

**Correction recommandée** : une boîte de confirmation avec des motifs rapides (« Pas disponible à cette date », « Hors de ma zone », « Prestation non adaptée », « Autre »), transmis au client dans la notification. Le serveur stocke rejectReason, sur le modèle de cancelReason.

### F15. Écarts de documentation sur la machine d'état et le chat (mineur, mais contractuel)

**Preuves** : PROJECT_SPEC section 0.2 (« Pas d'annulation après accept en MVP »), section 0.3 (chat « inaccessible avant et après annulation/rejet ») et section 6 (cancelBooking avec la précondition status=requested), ainsi que docs/domain-model-canonical.md (« No cancellation after accepted in MVP »). Or .claude/rules/booking-invariants.md, functions/src/index.ts:767-770 et booking_detail_page.dart:157-176 autorisent l'annulation depuis accepted et in_progress, et gardent le chat lisible. CLAUDE.md impose d'aligner les couches au moindre doute.

**Impact** : la source dite « de vérité » contredit le comportement livré. Risque de régression si quelqu'un « corrige » le code d'après la spec.

**Correction recommandée** : mettre à jour PROJECT_SPEC (sections 0, 3 et 6) et domain-model-canonical à partir de booking-invariants. Y ajouter les décisions de cet audit (date obligatoire, garde de démarrage, expiration).

### F16. Carte de demande prestataire peu lisible (mineur)

**Preuves** : capture 06. lib/src/features/provider/provider_inbox_page.dart:255-305 : avatar générique, pas de nom de client, la ligne « 6 déc. 2026 » (date de création) sans libellé au-dessus de « Prévu : ... », une note « 4.1 7 avis » sans indiquer qu'il s'agit de la note **du client**.

**Correction recommandée** : « Awa D. · client noté 4.1 (7 avis) », « Reçue il y a 2 min », puis la date du rendez-vous en élément dominant.

### F17. Détail de réservation : statut absent, rendez-vous absent de la timeline, avertissement répété (mineur)

**Preuves** : captures 07 à 09. Aucun badge de statut en tête de page. La timeline affiche « Service à venir » sans date (booking_detail_page.dart:874-891) alors que scheduledAt est connu. L'avertissement marketplace apparaît sur la fiche service (03), dans la feuille de réservation (11) et dans l'onboarding (03 prestataire). L'annulation après acceptation n'est qu'une icône dans la barre du haut (gap #12 connu).

**Correction recommandée** : un en-tête avec statut et date du rendez-vous ; « Rendez-vous le 10 déc. à 10:00 (heure de Dakar) » comme étape future de la timeline ; un seul avertissement, sur la fiche service, et un rappel d'une ligne dans le récapitulatif.

### F18. Calendrier client qui commence le dimanche (mineur)

**Preuves** : capture 28 (dim., lun., ...) contre le sélecteur de date en 06 (L, M, M...). TableCalendar sans startingDayOfWeek (booking_list_page.dart:216-245).

**Correction recommandée** : startingDayOfWeek lundi, comme dans la convention française et sénégalaise.

### F19. Badge « vérifié » côté client, invitation à se vérifier côté prestataire (mineur, à vérifier)

**Preuves** : capture 03 (badge vert à côté de Moussa Ndiaye) contre capture 05 du prestataire (« Vérifier mon identité, obtenez le badge »). Le seed n'écrit que la projection publique provider_trust (scripts/emulators/seed.js:365-370). Le tableau de bord lit le dossier privé de vérification, absent du seed (lib/src/features/provider/provider_dashboard_page.dart:1134-1155).

**Impact** : probablement un artefact du seed, mais qui révèle deux sources de vérité pour un même état.

**Correction recommandée** : compléter le seed avec le dossier privé ; vérifier qu'en production les deux restent liés par la même transaction (c'est le cas d'après domain-model-canonical, section ProviderTrust).

### F20. Catalogue « Tout le Sénégal » qui affiche un service à Paris (mineur, question produit)

**Preuves** : capture 01, « Création de potager, 10 000 F CFA/jour, Paris 11e +1 ». Le serveur refuse toute adresse de prestation hors du Sénégal (functions/src/index.ts:185-210). La spec annonce pourtant « France + Sénégal ».

**Impact** : service visible mais impossible à réserver en France. Prix en F CFA pour une zone parisienne.

**Correction recommandée** : trancher le périmètre géographique (Q1). Si le Sénégal seul est ouvert, filtrer la découverte sur les zones sénégalaises et le refléter dans la spec. Sinon, lever la règle serveur et traiter le fuseau par lieu (F1).

### F21. Tests de règles obsolètes sur bookings (mineur)

**Preuves** : tests/firestore.rules.test.ts:337-357 attend qu'un client puisse créer un booking et modifier des champs hors statut, alors que firebase/firestore.rules:486 et 495 interdisent toute écriture client. Aucun test ne couvre la requête « list bookings by providerId » utilisée par la feuille de réservation.

**Correction recommandée** : réaligner ces tests sur les règles actuelles et ajouter le cas de F3.

## 4. Questions produit pour le propriétaire

1. **Périmètre géographique** : la prestation est-elle réservée au Sénégal (règle serveur actuelle) ou ouverte en France (spec et catalogue) ? La réponse conditionne F1, F20 et la gestion des fuseaux.
2. **Fuseau d'un rendez-vous** : un client en France qui réserve à Dakar pour sa famille doit-il voir l'heure de Dakar (recommandé, avec la mention « heure de Dakar ») ou l'heure de son appareil ? Recommandation : l'heure du lieu de la prestation pour le rendez-vous, l'heure de l'appareil pour les événements.
3. **Date facultative** : faut-il garder un mode « à convenir » sans heure, explicite, ou rendre date et créneau obligatoires (recommandé pour le MVP) ? Et que devient une demande sans réponse : expiration après combien d'heures, ou à la date du rendez-vous, avec quel statut (cancelled par le système ou un nouveau statut expired) ?
4. **Démarrage** : à partir de quand le prestataire peut-il démarrer (2 h avant, le jour même) ? Faut-il permettre d'annuler un démarrage fait par erreur ?
5. **Message de demande** : obligatoire ou facultatif ? Faut-il des questions guidées par catégorie ?
6. **Partage du numéro** : automatique à l'acceptation (promesse de la spec, recommandé pour ce public) ou au choix de chacun ?
7. **Durée des prestations** : une durée par service, une durée choisie par le client, ou la journée entière pour les services à la journée ?
8. **Motif de refus** : le transmettre au client ?
9. **Précision d'adresse** : exiger une adresse au niveau de la rue, ou accepter quartier plus repère (plus réaliste à Dakar) ?

## 5. Top 10 priorisé

| Rang | Constat | Gravité | Pourquoi maintenant |
|---|---|---|---|
| 1 | F1 Heures en UTC et fuseau du rendez-vous | Bloquant | Chaque réservation faite depuis la France affiche une heure fausse ; la décision Q2 conditionne l'implémentation. |
| 2 | F2 Date et créneau obligatoires, plus de 09:00 implicite, contrôle serveur des blocages et heures de travail | Bloquant | Des demandes partent sur des jours bloqués, à des heures que personne n'a choisies. |
| 3 | F4 Garde de date sur markInProgress | Bloquant | Peut produire une prestation « terminée » et des avis avant le service. |
| 4 | F3 Disponibilités calculées par le serveur, erreurs distinguées, refus en français | Majeur | La grille ne voit pas les autres clients ; refus en anglais. |
| 5 | F13 Pas d'acceptation dans le passé et expiration des demandes | Majeur | Demandes zombies côté client, acceptations sans objet. |
| 6 | F6 Brouillon protégé ou conservé | Majeur | Perte totale sur un geste banal. |
| 7 | F5 et parcours en 3 étapes : créneau, adresse pré-remplie, message guidé, récapitulatif | Majeur | Retire le message contradictoire et environ 4 taps. |
| 8 | F7 Adresse exploitable et saisie sans friction | Majeur | Le prestataire doit savoir où aller. |
| 9 | F8 Redirection vers la demande créée, onglets renommés | Majeur | Confirmation visible, vocabulaire de statut clair. |
| 10 | F11 et F12 Contact débloqué à l'acceptation, onboarding sauté pour un compte connecté | Majeur | Tenir la promesse de la spec et retirer une friction au premier lancement. |

Ensuite : F9 (bande de jours avec disponibilités, à livrer avec F3), F10 (durée des prestations, après décision Q7), F14, F15 (mise à jour de la spec), puis F16 à F21.

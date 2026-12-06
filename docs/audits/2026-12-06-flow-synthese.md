# Audit du parcours de réservation, synthèse (6 décembre 2026)

Test de bout en bout sur deux simulateurs iOS avec les émulateurs Firebase : un client (iPhone 17 Pro, thème sombre) et un prestataire (iPhone 17, thème clair). Parcours joué : demande, acceptation, chat dans les deux sens, partage du numéro, démarrage, fin confirmée, avis des deux côtés. Le parcours passe en entier ; le temps réel (statuts, messages) fonctionne.

Chaque étape a été relue par un lead UI/UX et un lead BA :

| Étape | UI/UX | BA |
|---|---|---|
| 1. Demande et acceptation | [etape1-ux](2026-12-06-flow-etape1-ux.md) | [etape1-ba](2026-12-06-flow-etape1-ba.md) |
| 2. Chat et contact | [etape2-ux](2026-12-06-flow-etape2-ux.md) | [etape2-ba](2026-12-06-flow-etape2-ba.md) |
| 3. Démarrage, fin, avis | [etape3-ux](2026-12-06-flow-etape3-ux.md) | [etape3-ba](2026-12-06-flow-etape3-ba.md) |

## Priorités croisées

Points relevés par plusieurs rapports et vérifiés dans le code.

1. **Heures affichées en UTC.** Créneau choisi à 10:00, affiché 09:00 partout ; messages et suivi décalés d'une heure. Les dates sont lues en UTC (lib/src/data/firestore/firestore_serialization.dart) et formatées sans conversion. Invisible au Sénégal, faux en France. Corrigé le 6 décembre 2026 : un rendez-vous se choisit et s'affiche à l'heure de Dakar, lieu de la prestation, mentionnée à côté du créneau ; les messages et le suivi passent à l'heure du téléphone ; le rappel de la veille donne aussi l'heure de Dakar.
2. **Cycle de vie sans lien avec la date.** markInProgress et confirmDone ne lisent pas scheduledAt (functions/src/index.ts) ; autoCloseStaleBookings clôt 48 h après startedAt. Un démarrage anticipé peut donc clore la réservation avant la prestation. Corrigé le 6 décembre 2026 : démarrage au plus tôt une heure avant scheduledAt (serveur et bouton grisé avec l'heure d'ouverture), clôture automatique 48 h après max(startedAt, scheduledAt).
3. **Démarrer le service sans confirmation**, irréversible, alors que Confirmer la fin en a une. Corrigé le 6 décembre 2026 : même fenêtre de confirmation que pour la fin, qui rappelle que le client sera prévenu.
4. **Avis à 5 étoiles présélectionnées** (review_form_page.dart, _rating = 5) des deux côtés. Corrigé le 6 décembre 2026 : aucune étoile au départ, envoi possible une fois la note choisie.
5. **Feuille de réservation fragile** : tap hors de la feuille qui perd le brouillon, pied de page caché par le clavier (contraire à design-bar.md), jours sans créneau sélectionnables, créneau dit optionnel. Corrigé le 6 décembre 2026 : fermer la feuille avec un brouillon demande confirmation, le pied de page reste au-dessus du clavier, le calendrier ne propose que les jours avec un créneau libre et le créneau est obligatoire. Les heures déjà réservées ne sont pas masquées : les règles Firestore empêchent un client de lire l'agenda du prestataire (le filtre client n'a donc jamais fonctionné) ; le serveur refuse un créneau pris et la feuille propose d'en choisir un autre.
6. **Chat sans contexte** : il s'ouvre vide, sans rappel de la réservation ni du message de demande. Corrigé le 6 décembre 2026 : une carte récapitulative ouvre le fil (service, créneau à l'heure de Dakar, adresse, message de demande, vocal joint, lien vers la réservation) et l'en-tête montre le créneau et le service. La carte est affichée par l'app depuis la réservation, pas écrite comme message système : la règle de création des messages n'est pas encore durcie (point 8).
7. **Partage du numéro** en un tap, sans confirmation ni retrait, encore proposé après la fin. Corrigé le 6 décembre 2026 : feuille de confirmation qui montre le numéro et à qui il sera visible, bouton « Ne plus partager » à tout moment, plus de partage après la fin (règles et écran), lignes nommées (« Numéro de Moussa », « Votre numéro est partagé avec Moussa ») et numéros groupés.
8. **Règles Firestore des messages** trop permissives (type, champs, createdAt non contrôlés) et blocage sans effet côté serveur (rapport BA étape 2, à confirmer par des tests de règles). Corrigé le 6 décembre 2026, tests de règles à l'appui : un message créé n'a que les champs de l'app, un type texte, image ou vocal (pas de message système écrit par un client), l'heure du serveur, aucun accusé de lecture ni marque d'édition ; un accusé de lecture n'ajoute que le lecteur ; une conversation passe en lecture seule après une annulation comme après la fin (règles et bandeau) ; deux comptes bloqués ne lisent plus le numéro l'un de l'autre. Le blocage n'annule pas la réservation en cours : question pour le propriétaire.
9. **Identité visuelle instable** : couleur primaire marine en clair et menthe en sombre, un vert succès en plus, composants Material mêlés au verre natif, photos de banque d'images peu adaptées au marché. Corrigé en partie le 6 décembre 2026 : une seule couleur de marque, la même sarcelle dans les deux thèmes (sarcelle profonde `#0B7563` en clair, menthe en sombre), le marine réservé au texte ; le vert succès, plus franc (`#16A34A`), ne sert plus qu'aux états terminés, jamais à un bouton, à la barre d'onglets ni au mode prestataire ; une seule action pleine par écran sur le détail de réservation (le chat passe en secondaire quand l'écran a sa propre étape, l'avis devient l'action pleine après la fin) ; pastilles de statut pleines sans contour ; WhatsApp nommé en toutes lettres ; en-tête du chat sur le fond de page. Règles écrites dans design-bar.md, test d'architecture à l'appui. Le même jour, les confirmations de la page de réservation (démarrer, confirmer la fin, annuler avant et après acceptation, partager son numéro) passent par une seule feuille, avec motif facultatif pour l'annulation après acceptation et un libellé qui parle de réservation et non de demande ; les barres d'action du bas sont en verre, le contenu défilant dessous. Les dialogues Material du reste de l'app (blocage dans le chat, brouillon de réservation, nom d'une adresse, créneau bloqué, déconnexion et suppression du compte, aide de la vérification d'identité) passent aussi par la même feuille ; un test d'architecture interdit tout dialogue. Restent : photos de prestations adaptées au marché et avatars illustrés mêlés aux photos (contenus à fournir, voir les questions).
10. **Docs en retard** : PROJECT_SPEC, domain-model-canonical et testing-bar interdisent encore l'annulation après acceptation, que le code et booking-invariants autorisent. Corrigé le 6 décembre 2026 : PROJECT_SPEC, domain-model-canonical, testing-bar, release-readiness et mvp-roadmap décrivent l'annulation par l'un ou l'autre tant que la réservation est active, les champs `cancelledBy` et `cancelReason`, la clôture automatique et le chat en lecture seule après une annulation.

## Suite des corrections (6 décembre 2026)

Écarts relevés par les rapports détaillés, corrigés après les dix priorités.

- **Avis (F4, F6).** La règle de création n'accepte que les champs de l'app, l'heure du serveur, un commentaire de 1000 caractères au plus, le rôle qui correspond au côté de l'auteur, et ferme les avis 14 jours après la fin ; tests de règles à l'appui. Le formulaire s'ouvre en feuille depuis la réservation, nomme la personne notée et le service, limite le commentaire ; la réservation montre ensuite l'avis donné, ou dit que les avis sont fermés.
- **Demandes sans réponse (F2).** Une demande dont le créneau est passé ne peut plus être acceptée (serveur et bouton grisé) ; une tâche horaire l'annule au nom du système et prévient les deux parties (« Demande expirée »). La boîte du prestataire trie les demandes par date de rendez-vous.
- **Clôture automatique visible (F3).** Le client reçoit un rappel 24 h après le début (« confirmez ou signalez »), la clôture à 48 h n'affirme plus que le client a confirmé, et le suivi affiche « Clôturée automatiquement ».
- **Refus.** Refuser demande confirmation et propose un mot facultatif au client, affiché dans le suivi, comme le motif d'une annulation.
- **Petits défauts.** Le détail d'une réservation s'ouvre sur son statut et l'étape suivante pour celui qui regarde ; l'itinéraire et la distance ne s'affichent plus qu'au prestataire (la prestation a lieu chez le client) ; le chat met une majuscule en début de phrase ; les calendriers commencent le lundi (test d'architecture).
- **Après l'envoi d'une demande.** Le client arrive sur la demande qu'il vient d'envoyer, au-dessus de la liste de ses réservations ; l'onglet En cours sépare les demandes en attente de réponse des réservations confirmées.

## Questions pour le propriétaire

- Périmètre géographique : tranché, prestations au Sénégal seul.
- Fuseau d'affichage d'un rendez-vous : tranché, heure du lieu de la prestation (Dakar).
- Durée des prestations : une offre vendue à la journée se réserve aujourd'hui par créneau d'une heure.
- Blocage pendant une réservation acceptée : faut-il l'annuler d'office ? Aujourd'hui le blocage coupe le numéro, les nouvelles réservations et les avis, mais la réservation en cours reste active.
- Photos et avatars : les photos de démonstration viennent de banques d'images et les clients sans photo ont une illustration, à côté des photos réelles des prestataires. Faut-il des photos prises au Sénégal, et des initiales plutôt que des illustrations pour les clients ?
- Partage du numéro : volontaire, comme dans le code (spec alignée le 6 décembre 2026) ; à revoir si le propriétaire préfère un partage automatique.

Captures du test : conservées hors dépôt (dossier temporaire de la session).

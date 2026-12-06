# Audit UX/UI, parcours de bout en bout, étape 1 : la demande de réservation

Date : 2026-12-06
Périmètre : demande de réservation côté client (iPhone 17 Pro, thème sombre) puis réception et acceptation côté prestataire (iPhone 17, thème clair).
Captures : `flow/1-reservation/01` à `29` (client), `flow/1-reservation-prestataire/01` à `09` (prestataire), dans le scratchpad de la session de test.
Référence : `.claude/rules/design-bar.md` (calme, premium, une action dominante par écran, réservation pas à pas, langage verre iOS 26).

## Verdict

Le parcours fonctionne de bout en bout, et la structure est bonne : feuille en 3 étapes, créneaux issus des disponibilités, accepter/refuser clair côté prestataire. Mais il n'atteint pas encore la barre « lançable » fixée par le projet, pour trois raisons :

1. **La confiance est entamée au moment clé.** Le client choisit 10:00, l'app affiche 09:00 partout, des deux côtés (29, 06, 07). Un brouillon complet disparaît sur un simple tap hors de la feuille (16, 17).
2. **La feuille de réservation se bat contre l'utilisateur.** Le clavier cache le bouton d'envoi, la touche ✓ ne ferme pas le clavier, une erreur rouge s'affiche avant toute saisie, et le calendrier propose des jours où il n'y a rien à réserver.
3. **L'app n'a pas encore une identité unique.** Le bouton principal est menthe en sombre et bleu marine en clair, si bien que le client et le prestataire semblent utiliser deux produits différents. Les composants Material (sélecteur de date, puces, interrupteurs, FAB, snackbar) côtoient la barre d'onglets en verre native. Les photos de démonstration ne ressemblent pas au marché visé.

Rien de tout cela n'est profond : la plupart des corrections sont locales. Le top 10 en fin de document donne l'ordre conseillé.

Légende des sévérités : **bloquant** (casse la confiance ou empêche de finir sans contournement), **majeur** (friction nette, incohérence visible au premier usage), **mineur** (finition).

---

## Constats par écran

### A. Accueil client (01)

**A1. Lisibilité de la barre d'onglets en verre sur les photos** (mineur)
Constat : sur 01, la barre en verre réfracte les photos des cartes (taches orange et jaunes), et le libellé « Chats », blanc sur jaune, devient difficile à lire.
Preuve : `01-client-accueil.png`.
Recommandation : garder le verre natif, mais faire passer la grille sous un léger dégradé de fond de page dans les 100 derniers points, ou réduire la saturation des images sous la barre. C'est ce que font les apps Apple avec du contenu photo.

**A2. Noms tronqués sur les cartes** (mineur)
Constat : « Antoin... » et « Moussa... » sont coupés, parce que le nom partage sa ligne avec une icône de genre, un badge vérifié, une étoile et la note.
Preuve : 01.
Recommandation : sur la carte, afficher le prénom seul, garder badge et note, et supprimer l'icône de genre (voir B3).

**A3. Prix en F CFA pour un service situé à « Paris 11e », avec le filtre « Tout le Sénégal »** (mineur, à vérifier côté données)
Constat : « Création de potager, 10 000 F CFA/jour, Paris 11e +1 » apparaît alors que le sélecteur indique « Tout le Sénégal ».
Preuve : 01.
Recommandation : vérifier que le filtre de zone s'applique bien à toutes les zones d'un service, et que la devise suit le pays de la zone affichée. Sinon, afficher en priorité la zone qui correspond au filtre.

### B. Fiche service (02, 03)

**B1. Le squelette ne ressemble pas à la page finale** (mineur)
Constat : le squelette (02) montre une barre d'en-tête pleine avec un chevron, puis un bloc image sous cette barre. La page finale (03) a une image pleine largeur sous la barre d'état, avec des boutons ronds flottants. Au chargement, toute la mise en page saute. Le squelette est aussi plat (seulement 3 barres), alors que la page finale montre le prestataire, la description et un pied de page.
Preuve : `02-client-service-chargement.png`, `03-client-fiche-service.png`.
Recommandation : la carte de l'accueil a déjà le titre, le prix, la photo et le prestataire. Transmettre l'objet Service à la route pour afficher la page tout de suite, avec une transition Hero sur la photo, et ne charger en tâche de fond que la description et les avis. Si un squelette reste nécessaire, il doit reprendre exactement la géométrie finale (image pleine largeur sous la barre d'état, boutons flottants).

**B2. Pied de page trop lourd : l'avertissement de 5 lignes repousse le bouton** (majeur)
Constat : le pied de page fixe occupe environ 25 % de l'écran. L'avertissement « Outalma met uniquement en relation... » y prend 5 lignes au-dessus de « Demander ce service ». Le même texte revient en entier à l'étape 3 de la feuille (11) et dans l'onboarding (03 prestataire) : trois fois dans un seul parcours.
Preuve : 03, 11, `03-cgu.png`.
Recommandation : un seul affichage complet, dans l'onboarding et les CGU. Sur la fiche service, retirer l'avertissement du pied de page : le bouton seul suffit (une action dominante). À l'étape d'envoi, remplacer la carte par la variante `dense` sur une ligne (« Accord et paiement se font directement entre vous. En savoir plus »). Le composant `MarketplaceDisclaimer(dense: true)` existe déjà.

**B3. Icône de genre sans libellé** (mineur)
Constat : le petit pictogramme gris à côté de « Moussa Ndiaye » (03) se lit comme « 1 personne » ou comme un compte, pas comme un genre.
Preuve : 03 (et les cartes de 01).
Recommandation : soit le retirer, soit le transformer en information explicite dans le profil (« Homme », « Femme ») si le genre aide vraiment à choisir, par exemple pour la garde d'enfants. Une icône seule ne communique rien.

**B4. Barre d'état peu lisible sur la photo** (mineur)
Constat : l'heure « 17:50 » blanche passe sur le nœud jaune de la photo (03 à 27). Les boutons retour et signalement dépendent de leurs pastilles sombres.
Preuve : 03.
Recommandation : ajouter un dégradé sombre sur les 120 premiers points de l'image (scrim). C'est la règle sur iOS pour tout visuel placé sous la barre d'état.

**B5. Carte prestataire : deux liens concurrents** (mineur)
Constat : « Voir le profil › » et « Voir les avis » sont deux liens de même couleur dans une seule carte. « Voir les avis » est collé à la note.
Preuve : 03.
Recommandation : rendre toute la carte cliquable vers le profil, et rendre la note « ★ 3,6 (11 avis) » elle-même cliquable vers les avis, sans troisième libellé.

### C. Feuille « Demander ce service », étape 1 : le message (04, 18)

**C1. Message prérempli générique, avec écriture inclusive mécanique** (mineur)
Constat : le champ est prérempli par « Bonjour, je suis intéressé(e) par votre service... Pouvez-vous me contacter pour convenir d'un rendez-vous ? Merci ! ». Le client peut continuer sans rien écrire. Le prestataire reçoit alors un texte vide d'information (06, 07) et doit poser toutes les questions dans le chat. Le « (e) » sonne robot.
Preuve : 04, `06-missions-demandes-0900.png`, `07-detail-demande.png`.
Recommandation : laisser le champ vide, avec une indication propre à la catégorie (pour la garde d'enfants : « Nombre d'enfants, âges, horaires souhaités ») et 3 à 4 puces d'aide qui insèrent une amorce. Si un texte par défaut reste, le reformuler sans marque de genre : « Bonjour, votre service « Nounou à temps plein » m'intéresse. »

**C2. Hauteur de feuille différente à chaque étape** (mineur)
Constat : la feuille commence à environ 37 % de la hauteur à l'étape 1 (04), puis 61 % à l'étape 2 sans date (05), 38 % avec les créneaux (09) et 32 % à l'étape 3 (11). Les boutons Retour et Continuer restent en bas, mais le titre et l'indicateur d'étapes sautent à chaque fois, et la photo du dessus apparaît puis disparaît.
Preuve : 04, 05, 09, 11.
Recommandation : fixer la feuille à une seule hauteur (la grande hauteur `sheetFractionTall`, utilisée comme hauteur fixe) pendant tout le parcours. Le contenu défile à l'intérieur. Le parcours paraît alors plus stable et plus « premium ».

**C3. Bande sombre sous la feuille** (mineur)
Constat : sur toutes les captures de la feuille, une bande de la couleur de la page (environ 34 pt) apparaît sous la feuille, au niveau de l'indicateur d'accueil. La feuille ne descend pas jusqu'au bord de l'écran.
Preuve : 04, 05, 09, 11, 26.
Cause : `KeyboardAwareSheet` (`lib/src/features/shared/app_sheet.dart`) entoure le contenu d'un `SafeArea` placé hors du `Container` coloré de la feuille, et la page appelle `showAppSheet` avec `backgroundColor: Colors.transparent`. Résultat : la zone protégée est transparente, et le `SafeArea` interne de `BookingRequestSheet` n'a plus rien à protéger.
Recommandation : le fond de la feuille doit descendre jusqu'au bord. Soit le `SafeArea` passe à l'intérieur de la surface colorée, soit `showAppSheet` reçoit la couleur de surface au lieu de transparent.

### D. Étape 2 : date et créneau (05 à 10, 19 à 21)

**D1. Le sélecteur de date Material propose des jours sans aucun créneau** (majeur)
Constat : `showDatePicker` (`booking_request_sheet.dart`, `_pickDate`) ouvre la boîte de dialogue Material 3 sur toute la période de 90 jours, sans `selectableDayPredicate`. Le client choisit le 9, puis le 14, et ne découvre qu'après coup « Aucun créneau libre ce jour-là » (07, 08). La description dit pourtant « du lundi au vendredi », et le lundi 14 n'a rien. La boîte de dialogue a aussi sa propre surface gris-vert, issue de `ColorScheme.fromSeed`, qui ne correspond pas au bleu nuit de la feuille (06). Elle impose deux taps de plus (OK, puis fermeture).
Preuve : `06-client-selecteur-date.png`, `07-client-date-sans-creneau.png`, `08-client-date-sans-creneau-2.png`, `19-date-picker.png`.
Recommandation : remplacer la boîte de dialogue par un **ruban de jours intégré à la feuille** (2 semaines, défilement horizontal), avec un point sous chaque jour qui a au moins un créneau libre et les jours sans créneau grisés et non sélectionnables. L'app a déjà ce motif avec `table_calendar` dans « Mes réservations » (28) : le réutiliser donne de la cohérence. Les créneaux s'affichent directement sous le ruban, sans boîte de dialogue. Si l'équipe préfère un composant natif, `CupertinoDatePicker` en mode date, intégré dans la feuille, vaut mieux que la boîte de dialogue Material, mais il ne sait pas montrer la disponibilité : le ruban reste la meilleure option.

**D2. « Sélectionnez un créneau (optionnel) » contredit l'interface** (majeur)
Constat : le sous-titre dit « optionnel » alors que l'écran n'offre que des créneaux contraints. Le bouton Continuer reste actif sans date (05) et même sur un jour sans créneau (07, 08). Le client ne sait pas si sa demande partira sans heure, ni ce que le prestataire verra.
Preuve : 05, 07, 09.
Recommandation : décider produit. Soit le créneau est requis (Continuer désactivé tant qu'il manque), soit il est vraiment facultatif, et on propose explicitement « Je suis flexible, le prestataire me proposera un horaire » comme choix visible, au même niveau que les créneaux. Le mot « optionnel » ne doit pas porter seul cette décision.

**D3. Puces de créneau de largeurs inégales, qui s'élargissent à la sélection** (majeur)
Constat : les `ChoiceChip` Material d'un `Wrap` prennent la largeur de leur texte (« 08:00 » est plus large que « 12:00 »). Les lignes ne s'alignent pas : la ligne 1 finit plus loin à droite que la ligne 2 (09). À la sélection, la coche par défaut de Material 3 (`showCheckmark`) élargit la puce et pousse « 11:00 » vers la droite (10, 21). L'état sélectionné est un gris-vert sombre peu contrasté, pas la couleur de marque : on distingue à peine la puce choisie.
Preuve : `09-client-creneaux.png`, `10-client-creneau-choisi.png`, `21-creneau-choisi.png`.
Recommandation : grille fixe de 4 colonnes de même largeur, sans coche. Sélection en aplat de la couleur primaire avec texte inversé, plus un retour haptique léger. Pour 10 créneaux ou plus, regrouper en « Matin / Après-midi ».

**D4. L'heure choisie n'est pas celle affichée ensuite (vu côté UX)** (bloquant)
Constat : 10:00 est choisi (10, 21). La carte client affiche « Prévu : 10 déc., 09:00 » (29). Le prestataire voit « 10 déc. à 09:00 » et « jeu. 10 décembre 2026 à 09:00 » (06, 07). Dans le suivi, « Demande envoyée 16:55 » et « acceptée 16:56 » apparaissent alors que l'appareil indique 17:55 et 17:56 (09 prestataire). Pour l'utilisateur, l'app « se trompe d'heure » sur l'information la plus importante d'une réservation.
Preuve : `29-reservation-0900-au-lieu-de-1000.png`, `06-missions-demandes-0900.png`, `07-detail-demande.png`, `09-apres-acceptation-suivi-1655.png`.
Cause : les dates sont relues en UTC (`lib/src/data/firestore/firestore_serialization.dart`) puis formatées sans `toLocal()` (`lib/src/core/utils/date_utils.dart`, et les `DateFormat` locaux, par exemple dans `provider_inbox_page.dart`). La logique relève de l'audit fonctionnel. Côté UX, il faut retenir ceci : au Sénégal (UTC+0), le défaut est invisible. En France, il fait perdre une ou deux heures selon la saison.
Recommandation UX en plus du correctif : quand le client et le prestataire ne sont pas dans le même fuseau (cas France et Sénégal), afficher le fuseau à côté de l'heure (« 10:00, heure de Dakar »), dans la feuille, sur les cartes et dans le détail. Les deux parties doivent lire la même heure de référence.

### E. Étape 3 : adresse et envoi (11 à 17, 22 à 27)

**E1. Erreur rouge affichée avant toute saisie** (majeur)
Constat : « L'adresse est requise : le prestataire se déplace toujours pour intervenir. » apparaît en rouge dès l'arrivée sur l'étape (11, 22). L'utilisateur est en faute avant d'avoir agi.
Preuve : `11-client-adresse-erreur-avant-saisie.png`, `22-adresse-vide.png`.
Cause : `_StepAddress.build` affiche le texte avec la couleur `oc.error` dès que le champ est vide.
Recommandation : en texte d'aide neutre (couleur secondaire) sous le champ, « Le prestataire vient chez vous », et aucune erreur tant que l'utilisateur n'a pas tenté d'envoyer. Le bouton désactivé suffit à signaler qu'il manque quelque chose.

**E2. Le clavier masque le bouton d'envoi, et la touche ✓ ne ferme pas le clavier** (bloquant)
Constat : dès que le champ adresse a le focus, le clavier recouvre Retour et Envoyer (12, 23). Après le choix d'une suggestion, la touche ✓ bleue est pressée (15), mais le clavier reste. Pour envoyer, il faut savoir faire glisser le contenu pour fermer le clavier : rien ne l'indique.
Preuve : `12-client-clavier-adresse.png`, `15-client-clavier-ok-ne-ferme-pas.png`, `23-clavier-cache-envoi.png`.
Cause : dans `BookingRequestSheet.build`, la rangée de boutons est le dernier enfant de la colonne, à l'intérieur du `SingleChildScrollView`. La règle du design-bar demande l'inverse : `Column[Expanded(scroll view), footer]`, avec la poignée et l'en-tête hors du défilement.
Recommandation : appliquer la règle du design-bar (pied de page hors du défilement, donc toujours au-dessus du clavier). Fermer le clavier explicitement sur ✓ (`onFieldSubmitted`) et au tap sur une zone vide de la feuille (`onTapOutside`). Après le choix d'une suggestion, fermer le clavier automatiquement : l'adresse est complète.

**E3. Les suggestions restent affichées après le choix** (mineur)
Constat : après le tap sur « Dakar, Région de Dakar, Sénégal », le champ est rempli, mais la liste des deux suggestions reste à l'écran (14, 25, et même clavier fermé, 26, 27).
Preuve : `14-client-suggestion-choisie-liste-reste.png`, `25-suggestion-restee.png`, `26-clavier-ferme.png`.
Cause probable : `_selectSuggestion` vide la liste, mais la réponse d'autocomplétion de la dernière frappe arrive après et la remplit à nouveau. Il n'y a ni anti-rebond (debounce) ni rejet des réponses périmées dans `_onChanged`.
Recommandation : debounce de 300 ms, rejet des réponses obsolètes, et liste masquée tant que le texte du champ est celui d'une suggestion validée. Une petite coche verte dans le champ peut confirmer « adresse reconnue ».

**E4. Clavier mal configuré pour une adresse** (mineur)
Constat : la barre de prédiction propose « I / The / I'm » (23) : correction automatique active, dictionnaire anglais en tête. « dakar » est saisi en minuscules (13, 24).
Preuve : `23-clavier-cache-envoi.png`, `13-client-saisie-dakar.png`.
Recommandation : `keyboardType: TextInputType.streetAddress`, `textCapitalization: TextCapitalization.words`, `autocorrect: false`, et `autofillHints: [AutofillHints.fullStreetAddress]` pour profiter du remplissage automatique iOS.

**E5. Un tap au-dessus de la feuille ferme tout et perd le brouillon** (bloquant)
Constat : un tap sur la page assombrie, au-dessus de la feuille, ferme celle-ci sans confirmation (16). En la rouvrant, on repart de l'étape 1 avec le message par défaut : date, créneau et adresse sont perdus (17). Sur iPhone, ce tap est un geste naturel pour « fermer le clavier ».
Preuve : `16-client-feuille-fermee-par-tap.png`, `17-client-brouillon-perdu.png`.
Cause : `showAppSheet` garde la fermeture par la zone extérieure (par défaut de `showModalBottomSheet`), et tout l'état vit dans le `State` de la feuille.
Recommandation : (1) dès qu'une étape a été remplie, un tap à l'extérieur ou un glissement vers le bas demande « Abandonner la demande ? », avec deux choix : Continuer la saisie, Abandonner. C'est le comportement des feuilles iOS (interactive dismiss bloqué quand le contenu a changé). (2) Garder le brouillon par service (fournisseur Riverpod indexé par l'identifiant du service), pour qu'une réouverture reprenne là où on en était.

**E6. « Envoyer la demande » passe sur deux lignes** (mineur)
Constat : dans une demi-largeur, le libellé se coupe en « Envoyer la / demande », désactivé (11) comme actif (26). Le bouton principal perd son aplomb.
Preuve : 11, 22, 26.
Recommandation : libellé court (« Envoyer »). Mieux : Retour devient un chevron dans l'en-tête de la feuille, et le bouton principal prend toute la largeur à chaque étape. Le design-bar demande une action dominante : deux boutons de même poids côte à côte la diluent.

**E7. Bouton d'enregistrement d'adresse sans libellé** (mineur)
Constat : après le choix d'une adresse, une icône « signet + » apparaît à droite de « Utiliser ma position » (14, 26), qui rétrécit. L'icône ne dit pas ce qu'elle fait (elle n'a qu'une infobulle, invisible au doigt).
Preuve : 14, 26.
Recommandation : remplacer par une case ou un interrupteur discret sous le champ : « Enregistrer cette adresse ».

### F. Après l'envoi : « Mes réservations » (28, 29)

**F1. L'utilisateur atterrit sur une liste sans sa demande en vue** (majeur)
Constat : après l'envoi, `context.go(AppRoutes.bookings)` ouvre l'onglet sur les réservations du 6 (28). La nouvelle demande, prévue le 10, est sous le pli. Pour la voir, il faut taper sur le 10 dans le calendrier (29). Le seul retour est un snackbar.
Preuve : `28-retour-liste-snackbar.png`, `29-reservation-0900-au-lieu-de-1000.png`.
Recommandation : un écran de confirmation dédié, ou le détail de la nouvelle demande ouvert directement, qui rappelle ce qui va se passer : « Demande envoyée à Moussa. Il a en général moins de X h pour répondre. Vous serez prévenu. » C'est aussi le bon moment pour demander l'autorisation des notifications (voir G1). À défaut, au minimum, sélectionner le jour de la demande et la mettre en évidence quelques secondes.

**F2. Le snackbar recouvre une carte, juste au-dessus de la barre flottante** (mineur)
Constat : « Demande envoyée avec succès ✓ » (avec une coche en caractère dans le texte) chevauche la troisième carte et touche la barre d'onglets (28). Côté prestataire, « Demande acceptée » recouvre le bouton Itinéraire et le pied de page (08 prestataire). Le snackbar est gris en sombre et bleu marine en clair.
Preuve : 28, `08-acceptee-snackbar.png`.
Recommandation : remplacer les snackbars de succès par une confirmation contextuelle (F1), ou par une bannière brève en haut de l'écran, cohérente avec le verre iOS. Ne pas mettre de coche en caractère dans le texte : une icône suffit.

**F3. L'onglet « En cours » mélange les demandes en attente et les services en cours** (majeur)
Constat : l'onglet « En cours » contient des cartes avec la pastille violette « En cours » (28) et la carte orange « En attente » (29). Le même mot désigne un onglet et un statut, avec deux sens différents. Côté prestataire, les mêmes réservations sont rangées en 3 onglets (Demandes, En cours, Terminées, 06) : les deux modes ne partagent pas le même modèle mental.
Preuve : 28, 29, 06.
Cause : `_BookingTab` (`booking_list_page.dart`) regroupe `requested`, `accepted` et `inProgress` sous `tabActive` = « En cours ».
Recommandation : renommer l'onglet client « À venir » (et garder « Terminées »), ou aligner le client sur le prestataire avec « Demandes / À venir / Terminées ». Réserver le mot « En cours » au seul statut.

**F4. La semaine commence le dimanche ici, le lundi dans le sélecteur** (mineur)
Constat : le calendrier de « Mes réservations » commence par « dim. » (28). Le sélecteur de date de la feuille commence par « L » (06). En France comme au Sénégal, la semaine commence le lundi.
Preuve : 28, 06.
Cause : `TableCalendar` sans `startingDayOfWeek` (valeur par défaut : dimanche) dans `booking_list_page.dart`. À vérifier aussi dans `provider_calendar_page.dart`.
Recommandation : `startingDayOfWeek: StartingDayOfWeek.monday` partout, ou une valeur dérivée de la locale.

**F5. Le bouton « Mois » affiche l'état suivant, pas l'état actuel** (mineur)
Constat : le calendrier montre deux semaines, et le bouton indique « Mois » (28). C'est le comportement par défaut de `table_calendar`, qui affiche le format vers lequel on va basculer. Beaucoup d'utilisateurs y lisent l'état actuel.
Preuve : 28.
Recommandation : un petit contrôle segmenté « 2 semaines | Mois », ou une poignée à tirer vers le bas pour déplier le mois, comme dans Calendrier sur iOS.

**F6. « Prévu » pour une demande que personne n'a confirmée** (mineur)
Constat : « Prévu : 10 déc., 09:00 » s'affiche sur une carte « En attente » (29, 06). Pour le client comme pour le prestataire, cela laisse croire que c'est convenu.
Preuve : 29, 06.
Recommandation : « Souhaité le 10 déc. à 10:00 » tant que la demande est en attente, « Prévu le... » après acceptation.

### G. Prestataire : premier lancement et onboarding (01 à 04)

**G1. L'autorisation des notifications est demandée dès la première diapositive** (majeur)
Constat : la boîte système « Autorisez-vous « Outalma » à vous envoyer des notifications ? » couvre la diapositive de bienvenue (01 prestataire), avant que la moindre valeur ait été montrée. Un refus ici est presque définitif sur iOS, et c'est justement le canal qui prévient le prestataire d'une nouvelle demande.
Preuve : `01-permission-notif-onboarding.png`.
Cause : `notificationInitProvider` (`auth_providers.dart`) appelle `requestPermission` dès qu'un utilisateur est authentifié, indépendamment de l'écran affiché.
Recommandation : un écran de pré-autorisation au moment où la valeur est évidente. Côté prestataire : sur le tableau de bord, une carte « Soyez prévenu dès qu'un client vous demande » avec un bouton, ou juste après la publication du premier service. Côté client : sur la confirmation d'envoi (F1). La boîte système ne s'ouvre qu'après un « Oui » dans l'app.

**G2. Onboarding montré à un compte déjà connecté, avec « Explorer sans compte » comme action principale** (majeur)
Constat : le prestataire est déjà authentifié (la demande d'autorisation, liée à l'authentification, le prouve), mais l'app lui montre les 4 diapositives, puis un écran final dont le bouton principal est « Explorer sans compte », avec « J'ai déjà un compte » en lien secondaire (03, 04 prestataire). Après l'acceptation, il arrive directement sur son tableau de bord (05). Les deux boutons ne correspondaient donc à rien de ce qui s'est passé.
Preuve : `03-cgu.png`, `04-cgu-cochee.png`, `05-tableau-de-bord.png`.
Cause : la porte d'onboarding du routeur (`router.dart`) passe avant l'état d'authentification, et l'indicateur « onboarding vu » est dans SharedPreferences. Cet indicateur disparaît à la réinstallation, alors que la session Firebase survit dans le trousseau iOS.
Recommandation : si une session existe, ne pas rejouer l'onboarding. Si l'acceptation des CGU doit être recueillie (nouvelle version, par exemple), une feuille unique « Nos conditions ont évolué » suffit. Pour un visiteur réel, la hiérarchie de l'écran final devrait être : principal « Créer un compte » (ou « Commencer »), secondaire « Explorer sans compte », tertiaire « J'ai déjà un compte ».

**G3. Double consentement : « En continuant, vous acceptez » et une case à cocher** (mineur)
Constat : le sous-titre dit « En continuant, vous acceptez nos conditions... », puis une case « J'accepte les conditions d'utilisation » est exigée (03, 04). Les deux mécanismes se contredisent : continuer vaut acceptation, ou il faut cocher ? L'écran empile en plus un titre, ce sous-titre, l'avertissement complet de 6 lignes, deux liens, la case, les points de pagination (collés à la case) et deux boutons.
Preuve : 03, 04 prestataire.
Recommandation : garder un seul mécanisme. La case explicite est la plus solide juridiquement : retirer alors le « En continuant ». Retirer l'avertissement de cet écran, ou n'en garder qu'une ligne, et regrouper les deux liens en une phrase : « J'accepte les conditions d'utilisation et la politique de confidentialité », avec les mots soulignés comme liens.

**G4. Illustrations génériques** (mineur)
Constat : poignée de main et fusée Material dans des disques gris (02, 03 prestataire), logo minuscule. C'est l'« aspect gabarit générique » que le design-bar demande d'éviter.
Preuve : `02-onboarding-clair.png`, 03.
Recommandation : voir la partie « Images et photos » plus bas. Trois visuels propres à la marque (scènes locales, ou illustrations dans une direction artistique unique), et un logo plus présent sur la première diapositive.

### H. Prestataire : tableau de bord (05)

**H1. Le FAB « + » recouvre l'interrupteur « En ligne » du premier service** (majeur)
Constat : le bouton flottant carré bleu marine se pose sur l'interrupteur de la carte « Nounou à temps plein » (05). Un tap destiné à « + » peut mettre le service hors ligne, et inversement.
Preuve : `05-tableau-de-bord.png`.
Recommandation : sur iOS, l'action « Ajouter » se place dans l'en-tête à grand titre (bouton « + » rond en verre à droite de « Tableau de bord »), pas en FAB Material. À défaut, ajouter sous la liste une marge égale à la hauteur du FAB plus la barre d'onglets.

**H2. Deux styles d'interrupteur sur le même écran, aucun natif** (mineur)
Constat : « Disponible » utilise un interrupteur vert avec une icône de boutique dans le curseur. « En ligne » utilise un interrupteur bleu marine sans icône (05). Ce sont deux `Switch` Material 3, très « Android ».
Preuve : 05.
Recommandation : `Switch.adaptive`, ou `CupertinoSwitch`, avec une seule couleur active (la couleur de succès) pour tous les états « activé ».

**H3. Catégorie tronquée** (mineur)
Constat : « Garde d'enfa... » dans la puce de catégorie du service (05).
Preuve : 05.
Recommandation : mettre la catégorie sur sa propre ligne sous le titre, ou l'abréger proprement (« Enfants »).

### I. Prestataire : Missions > Demandes (06)

**I1. Le prestataire décide sans savoir qui demande** (majeur)
Constat : la carte affiche un avatar gris générique, le titre du service, une date sans libellé (« 6 déc. 2026 », la date de la demande), « Prévu : 10 déc. à 09:00 » et « ★ 4.1 7 avis » sans dire que c'est la note du client. Le nom du client n'apparaît nulle part sur la carte, alors que le détail montre un avatar illustré et le nom (07).
Preuve : `06-missions-demandes-0900.png`, `07-detail-demande.png`.
Cause : `provider_inbox_page.dart` dessine toujours `Icons.person_outline`, n'affiche pas le nom du client et ne libelle ni la date de demande ni la note.
Recommandation : en titre de carte, l'avatar réel et le prénom du client (« Awa D. »). En deuxième ligne, le service. En troisième, « Souhaité le jeu. 10 déc. à 10:00 ». Puis « Cliente notée 4,1 (7 avis) » ou « Nouvelle cliente ». La date de demande devient relative et discrète (« il y a 2 min »).

**I2. Trois affordances pour une seule action** (mineur)
Constat : chaque carte combine une pastille de statut, un chevron et une rangée « Plus de détails » séparée par un trait (06). La carte est haute (3 cartes par écran), et la pastille vole de la largeur au titre (« Taille de haies et arb... »).
Preuve : 06.
Recommandation : toute la carte est cliquable. Retirer la rangée « Plus de détails » et le chevron. La pastille passe sous le titre. Dans l'onglet « Demandes », la pastille « En attente » est d'ailleurs redondante : tout y est en attente.

**I3. Actions d'en-tête différentes d'un onglet à l'autre** (mineur)
Constat : le tableau de bord a la cloche (18), Missions a une icône calendrier à la place (06). Le client a la cloche sur Accueil et sur Réservations (01, 28).
Preuve : 05, 06, 28.
Recommandation : la cloche au même endroit sur toutes les racines d'onglet, et le calendrier comme deuxième action à côté.

### J. Prestataire : détail de la demande, acceptation, suivi (07 à 09)

**J1. Deux boutons principaux sombres en concurrence** (majeur)
Constat : après l'acceptation, « Accéder au chat » (bouton plein bleu marine dans le contenu) et « Démarrer le service » (bouton plein bleu marine dans le pied de page) ont exactement le même poids (09). Le design-bar demande une action dominante par écran.
Preuve : `09-apres-acceptation-suivi-1655.png`.
Recommandation : le chat devient une action secondaire, par exemple une icône bulle dans l'en-tête ou un bouton tonal « Écrire à Awa » dans la carte du client, en haut. Un seul bouton plein, dans le pied de page.

**J2. « Démarrer le service » est proposé 4 jours avant la date** (majeur)
Constat : la réservation est pour le 10. Le 6, juste après l'acceptation, le bouton principal invite à démarrer (09). Un tap par erreur fait passer la réservation en « En cours » chez le client.
Preuve : 09.
Cause : `_MarkInProgressBar` s'affiche dès le statut `accepted`, sans condition de date.
Recommandation : avant le jour J, le pied de page affiche une information et pas une action : « Prestation le jeu. 10 déc. à 10:00 », avec Itinéraire en action. Le bouton « Démarrer » n'apparaît que le jour même, par exemple à partir de 1 h avant le créneau.

**J3. Annulation en icône seule, à côté du signalement** (majeur)
Constat : après l'acceptation, une icône ⊗ apparaît dans l'en-tête, à côté du drapeau de signalement (08, 09). Deux actions sensibles, sans libellé et côte à côte : l'une annule la réservation.
Preuve : `08-acceptee-snackbar.png`, 09.
Recommandation : regrouper dans un menu « ... » de l'en-tête (« Annuler la réservation » en rouge, « Signaler »), ou placer « Annuler la réservation » en lien rouge en bas du contenu.

**J4. Hiérarchie de la carte client inversée** (mineur)
Constat : « Awa Diop », puis « Voir les avis » en texte simple, puis « ★ 4.1 7 avis » (07). Le lien est entre le nom et la donnée qu'il ouvre.
Preuve : 07.
Recommandation : nom, puis « ★ 4,1 (7 avis) » ; toute la carte ouvre le profil et les avis.

**J5. Séparateur décimal anglais** (mineur)
Constat : « 4.1 », « 3.6 » et « ~7.9 km » s'affichent avec un point (03, 05, 07). En français, on écrit « 4,1 » et « 7,9 km ».
Preuve : 03, 05, 07.
Recommandation : formater toutes les notes et distances avec `NumberFormat` et la locale active.

**J6. Pied de page et barre d'onglets empilés, puis barre réduite à une bulle** (mineur)
Constat : sur le détail (07), le pied Refuser/Accepter et la barre d'onglets complète occupent ensemble environ 20 % de l'écran. Après un défilement (09), la barre en verre se réduit à une bulle « Missions » en bas à gauche, sous « Démarrer le service ». Elle ressemble alors à un FAB égaré.
Preuve : 07, 09.
Recommandation : la réduction de la barre est le comportement natif iOS 26 voulu par le design-bar. Mais une page de détail avec une action fixe en pied devrait être poussée au-dessus du shell (navigateur racine), comme la feuille de réservation, pour que la barre d'onglets disparaisse. Une seule bande d'action en bas.

**J7. Le snackbar d'acceptation recouvre l'écran qui change** (mineur)
Constat : « Demande acceptée » (08) cache le pied de page et le bouton Itinéraire au moment où ils apparaissent.
Preuve : 08.
Recommandation : l'état « Acceptée » se voit déjà dans la page (suivi, nouvelles actions). Un retour haptique de succès et une courte animation de la pastille de statut remplacent bien le snackbar.

---

## Remise en question du design

### Typographie

- **Constat** : toute l'app utilise Inter via `google_fonts` (`app_theme.dart`). La police n'est pas embarquée dans les assets, et `GoogleFonts.config.allowRuntimeFetching` n'est pas désactivé : elle est téléchargée au premier lancement. Avec un réseau lent (cas fréquent au Sénégal) ou hors ligne, le texte s'affiche d'abord dans la police système puis change de police : un saut visible au premier contact. Pendant ce temps, les éléments natifs (barre d'onglets en verre, clavier, boîte d'autorisation, 01 prestataire) sont en SF Pro, si bien que deux familles cohabitent à l'écran.
- **Rendu** : aux tailles courantes (13 à 15 pt), Inter sans réglage d'approche paraît plus lâche que SF, qui applique un suivi optique selon la taille. On le voit sur les sous-titres et les textes secondaires (04, 11, 05 prestataire), qui semblent espacés et un peu « web ». Les grands titres (« Mes réservations », « Tableau de bord ») sont très gras et serrés : leur ton est plus affirmé que le « calme premium » visé.
- **Recommandation** : pour une app qui revendique le langage verre iOS 26, le choix le plus cohérent est **la police système** (SF Pro sur iOS, en ne fixant aucune famille sur cette plateforme), avec les styles de texte dynamiques iOS (Large Title 34, Title 3 20, Body 17, Subheadline 15, Footnote 13). On gagne la cohérence avec les composants natifs, le support du Dynamic Type et aucun téléchargement. Si Inter reste un choix de marque, alors l'embarquer en asset (avec la variante Display pour les grands titres), couper le téléchargement à l'exécution, appliquer un léger suivi négatif à partir de 20 pt et passer les grands titres de 700 à 600.
- **Hiérarchie** : sur les cartes, « Prévu : 6 déc., 13:00 » en sarcelle demi-gras rivalise avec le titre du service (28). Une seule information colorée par carte : le statut. La date passe en texte principal, en graisse normale.

### Images et photos

- **Décalage avec le marché** : les photos de démonstration sont des banques d'images occidentales. Une fillette blonde barbouillée de peinture illustre « Nounou à temps plein ». Un homme blanc en chemise sert de photo au prestataire « Moussa Ndiaye » (01, 03, 05). Pour une app destinée au Sénégal et à la France, ce décalage se voit tout de suite et nuit à la crédibilité, même en démonstration (captures d'App Store, tests utilisateurs).
- **Enfants identifiables** : utiliser le visage d'un enfant comme couverture d'un service de garde est sensible (consentement, image de marque). C'est en plus la photo la plus grande de l'app, en plein écran sur la fiche (03).
- **Trois styles d'avatar** : photo réelle (prestataire, 03), illustration de dessin animé (cliente, 07), pictogramme gris (carte prestataire, 06). Une même personne n'a pas le même visage selon l'écran.
- **Recommandation** : rédiger une courte charte d'images.
  1. Couvertures de service : photos de mains, d'outils et de lieux (pas de visages d'enfants), dans des scènes plausibles à Dakar comme à Paris, au même ratio (4:3), avec un scrim en haut pour la barre d'état.
  2. Couvertures par défaut, par catégorie, quand le prestataire n'a pas de photo : une série cohérente (illustrations ou photos retouchées dans une même palette), pas des photos libres de droits disparates.
  3. Avatars : la photo réelle quand elle existe, sinon des initiales sur une pastille de couleur dérivée du nom, le même partout. Abandonner l'avatar illustré et le pictogramme gris.
  4. Données de démonstration : des photos cohérentes avec les noms et les villes du jeu de test.

### Couleurs et thèmes

- **Deux identités selon le mode** : dans `OutalmaColors`, `primary` vaut bleu marine `#1B3A4B` en clair et menthe `#6FE8CC` en sombre ; `accent` fait l'inverse. Le même bouton change donc de couleur selon le mode : « Demander ce service » et « Continuer » sont menthe sur le client en sombre (03, 04), « Accepter » et « Démarrer le service » sont bleu marine sur le prestataire en clair (07, 09). En test côte à côte, on croirait deux produits.
- **Trois verts** : menthe `#6FE8CC` (marque), succès `#00A678` en clair et `#2DD17A` en sombre. En mode prestataire, l'onglet actif et « Disponible » sont verts, tandis que les actions sont bleu marine (05) : l'œil ne sait pas laquelle des deux couleurs est « la marque ».
- **Surfaces Material calculées** : `ColorScheme.fromSeed` génère des surfaces tonales que l'app ne maîtrise pas. La boîte du sélecteur de date en sombre est gris-vert (06), hors palette, et l'état sélectionné des puces est un gris-vert terne (10).
- **Gestion du thème** : techniquement cohérente. `themeMode` suit le réglage choisi, système par défaut, et la différence entre les deux simulateurs vient de leur réglage. Mais le sélecteur de thème n'existe que sur les pages de connexion et d'inscription (`sign_in_page.dart`, `sign_up_page.dart`) : une fois connecté, impossible de le retrouver. Il a sa place dans Profil > Apparence.
- **Recommandation** :
  1. **Une seule couleur de marque, la sarcelle, en primaire dans les deux modes.** En clair, une sarcelle profonde lisible sur blanc (de l'ordre de `#0E8C78`, à valider en contraste AA pour le texte blanc). En sombre, la menthe actuelle. Le bleu marine devient l'encre (texte, icônes) et la couleur des surfaces sombres, plus jamais celle des boutons.
  2. Le vert de succès se distingue nettement de la marque (plus jaune, ou réservé aux pastilles et coches).
  3. Définir explicitement `surfaceContainer*`, `datePickerTheme`, `chipTheme`, `snackBarTheme` et `switchTheme` dans les deux thèmes, pour que rien ne vienne de la graine.
  4. Le violet « En cours » est la seule teinte hors famille. Le garder si l'équipe le veut, mais l'ajouter à la palette documentée.

### Composants natifs ou Material

| Élément | Aujourd'hui | Problème | Proposition |
|---|---|---|---|
| Barre d'onglets | Verre natif iOS 26 | Bon choix, lisibilité sur photos (A1) | Garder, ajouter un fond dégradé sous elle |
| Sélecteur de date | Boîte de dialogue Material 3 | Ne montre pas la disponibilité, surface hors palette, 2 taps de plus | Ruban de jours intégré avec points de disponibilité (D1) |
| Créneaux | `ChoiceChip` dans un `Wrap` | Largeurs inégales, coche qui décale, sélection peu visible | Grille fixe de 4 colonnes, aplat primaire (D3) |
| Interrupteurs | `Switch` Material, 2 styles | Aspect Android, incohérent | `Switch.adaptive` / `CupertinoSwitch`, une seule couleur (H2) |
| Ajouter un service | FAB Material carré | Recouvre une commande (H1) | Bouton « + » dans l'en-tête à grand titre |
| Onglets internes | `TabBar` Material à soulignement | Acceptable, mais avec icônes chez le prestataire et texte seul chez le client | Contrôle segmenté iOS, ou le même `TabBar` texte seul dans les deux modes |
| Confirmations | `SnackBar` | Recouvre le contenu et les actions (F2, J7) | Confirmation contextuelle, bannière haute, retour haptique |
| Case CGU | `Checkbox` Material carrée | Aspect Android | Case ronde style iOS, ou interrupteur |
| Segment Texte/Vocal | Composant maison | Déjà très proche d'iOS, bon | Garder, c'est la référence pour les autres |
| Autorisation notifications | Boîte système | Demandée trop tôt (G1) | Pré-autorisation dans l'app, au bon moment |

Règle proposée : quand un composant a un équivalent iOS reconnaissable (date, interrupteur, segment, menu, feuille), utiliser la version adaptative ou Cupertino. Ne garder du Material que ce qui n'a pas d'équivalent, avec un thème explicite.

### Ton et textes

- Une phrase de sécurité de 5 lignes répétée 3 fois (B2) donne une impression de méfiance plutôt que de confiance. Mieux vaut la dire une fois, bien.
- Préférer des libellés d'action précis : « Écrire à Awa » plutôt que « Accéder au chat », « Envoyer » plutôt que « Envoyer la demande » dans une demi-largeur, « Souhaité le » plutôt que « Prévu » pour une demande en attente.
- Les erreurs n'apparaissent qu'après une action, et disent quoi faire plutôt que ce qui manque (E1).

---

## Top 10 priorisé

1. **Afficher l'heure locale partout, et le fuseau quand client et prestataire diffèrent** (D4, bloquant). Captures 29, 06, 07, 09 prestataire.
2. **Ne plus perdre le brouillon** : confirmation avant fermeture et brouillon conservé par service (E5, bloquant). Captures 16, 17.
3. **Pied de page de la feuille hors du défilement, et clavier qui se ferme sur ✓, au tap extérieur et après une suggestion**, conformément au design-bar (E2, bloquant). Captures 12, 15, 23.
4. **Ruban de jours avec disponibilité à la place de la boîte de date Material, et décision claire « créneau requis » ou « je suis flexible »** (D1, D2, majeur). Captures 06 à 08, 05.
5. **Une seule couleur de marque dans les deux thèmes** (sarcelle en primaire, bleu marine en encre), et thèmes de composants explicites (Couleurs, majeur). Captures 03 et 07, 05 et 10.
6. **Après l'envoi, écran de confirmation ou détail de la nouvelle demande, avec la pré-autorisation des notifications à cet endroit**, et l'onglet client renommé « À venir » (F1, F3, G1, majeur). Captures 28, 29, 01 prestataire.
7. **Côté prestataire, une seule action principale et pas de « Démarrer » avant le jour J ; annulation dans un menu libellé** (J1, J2, J3, majeur). Captures 08, 09.
8. **Carte de demande prestataire avec l'identité du client** (avatar, prénom, note libellée) et une seule affordance (I1, I2, majeur). Captures 06, 07.
9. **Formulaire d'adresse apaisé** : pas d'erreur avant saisie, suggestions qui disparaissent, clavier configuré pour une adresse, créneaux en grille fixe (E1, E3, E4, D3). Captures 11, 14, 23, 10.
10. **Charte d'images et typographie** : couvertures sans visages d'enfants et cohérentes avec le marché, avatars unifiés, police système (ou Inter embarquée), avertissement affiché une seule fois ; FAB remplacé par un « + » d'en-tête (Images, Typographie, B2, H1). Captures 01, 03, 05, 07.

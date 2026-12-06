# Audit UX, étape 3 : démarrage, fin du service et avis croisés

Date : 2026-12-06
Périmètre : le prestataire démarre le service, le client confirme la fin, puis chacun laisse un avis.
Appareils : client sur iPhone 17 Pro en mode sombre, prestataire sur iPhone 17 en mode clair.
Captures : dossier de test `flow/3-fin/` (préfixe c = client, p = prestataire), lues dans l'ordre des noms.
Code relu : `lib/src/features/booking/booking_detail_page.dart`, `lib/src/features/review/review_form_page.dart`, `lib/src/app/app_theme.dart`, `lib/src/app/app_shell.dart`, `lib/src/core/utils/date_utils.dart`.
Les étapes 1 et 2 sont couvertes par d'autres audits ; les points qui reviennent ici sont signalés comme récurrents.

## Verdict

Le cycle fonctionne de bout en bout, mais c'est le moment le plus émotionnel du parcours (le service a eu lieu, on se fait confiance ou non) et l'écran ne le traite pas comme tel. La page de détail reste une pile de cartes identique à l'étape 2 : le statut n'est lisible qu'en bas, dans un suivi sous la ligne de flottaison et décalé d'une heure ; l'action du moment n'est jamais l'action dominante (le chat reste le bouton plein, l'avis est secondaire) ; un geste irréversible part en un seul tapotement côté prestataire, puis le prestataire est laissé sans consigne. L'écran d'avis biaise la note (cinq étoiles cochées d'avance) et ne dit pas qui l'on note. Enfin le système de couleurs ne tient plus : cinq teintes porteuses de sens cohabitent sur un même écran, et la couleur de marque s'inverse entre clair et sombre. Deux bloquants, onze majeurs : pas prêt pour un lancement qui vise une sensation premium.

Point de cadrage important : la différence menthe (client) contre marine (prestataire) visible dans les captures ne vient pas du rôle mais du thème. `app_theme.dart` définit `primary` marine `#1B3A4B` en clair (ligne 124) et menthe `#6FE8CC` en sombre (ligne 158), avec `accent` inversé (ligne 160). Un même client en mode clair verrait donc le marine. La seule couleur liée au rôle est la teinte de la barre d'onglets : `accent = isProvider ? oc.success : oc.primary` (`app_shell.dart:147`), soit le vert succès pour le prestataire.

## Constats par écran

### 1. Détail prestataire, service accepté (p01)

**E3-01, majeur : le bouton WhatsApp ressemble au chat interne.**
Preuve : p01, p02, p09, p11. L'icône verte à droite du numéro est `Icons.chat_outlined` teintée `oc.success` (`booking_detail_page.dart:693`), juste au-dessus de « Accéder au chat » qui porte `Icons.chat_bubble_outline_rounded` (ligne 782). Deux bulles, deux destinations (application externe contre chat interne), aucune étiquette visible. Le tooltip n'existe pas au toucher sur iOS.
Recommandation : remplacer par deux actions étiquetées dans la ligne de contact (« Appeler », « WhatsApp ») sous forme de pastilles, ou un bouton unique « Contacter » qui ouvre une feuille d'actions native (Appeler, WhatsApp, Copier). Utiliser le glyphe officiel WhatsApp si la marque le permet, sinon un libellé.

**E3-02, mineur : numéros affichés bruts, bouton de partage sous-dimensionné.**
Preuve : p01. Les numéros de test s'affichent en un seul bloc de chiffres, sans groupement ; le bouton « Partager mon numéro (...) » utilise un texte à 13 pt en graisse normale (`booking_detail_page.dart:759-761`) alors que les autres boutons de la page sont à 16 pt demi-gras. Le numéro complet dans le libellé allonge le bouton jusqu'au bord.
Recommandation : formater en E.164 groupé (le paquet de saisie de téléphone le sait déjà), libellé court « Partager mon numéro » avec le numéro en sous-titre gris, même style que les autres boutons secondaires.

**E3-03, mineur : l'icône téléphone grise ne dit pas qu'elle appelle.**
Preuve : p01. Le rond gris clair à gauche du numéro est la seule affordance d'appel ; en clair, `primary.withValues(alpha: 0.08)` donne un gris presque neutre. Côté client (c03), le même rond s'affiche alors que le numéro n'est pas partagé : il paraît actif mais ne fait rien (`booking_detail_page.dart:512-525`).
Recommandation : rond plein teinté seulement quand l'action existe ; état non partagé avec une icône barrée ou atténuée et un texte explicatif.

### 2. Démarrage du service (p02)

**E3-04, bloquant : « Démarrer le service » part en un tapotement, sans confirmation ni retour possible.**
Preuve : p01 puis p02. `_MarkInProgressBar` appelle directement le cas d'usage (`booking_detail_page.dart:1265-1270`, bouton ligne 1310). La machine d'états n'a pas de transition `in_progress` vers `accepted` : un tapotement accidentel (le bouton est en bas, sous le pouce, juste au-dessus de la barre d'onglets) notifie le client et ne peut être défait que par une annulation.
Recommandation : confirmation native courte (feuille d'actions iOS : « Démarrer maintenant ? Le client sera prévenu. » avec « Démarrer » et « Pas encore »), ou un appui maintenu / glisser pour démarrer si l'on veut éviter une modale. Ajouter un retour haptique de succès.

**E3-05, majeur : après le démarrage, le prestataire n'a plus de consigne.**
Preuve : p02, p09. Le pied de page disparaît (`bottomBar` reste nul pour le prestataire en `inProgress`, lignes 138-143) ; le suivi n'affiche aucune étape future pour ce statut (seuls `requested` et `accepted` en ont une, lignes 886-890). Le prestataire ne sait pas que c'est au client de clore, ni quoi faire si le client oublie.
Recommandation : remplacer le pied de page par un état passif explicite, par exemple « Service en cours. Le client confirmera la fin. » avec une action secondaire « Écrire au client ». Ajouter au suivi une étape grisée « Fin confirmée par le client ». Plus tard (hors MVP) : relance automatique après N heures.

**E3-06, majeur : le snackbar « Service démarré » masque précisément l'information nouvelle.**
Preuve : p02. Le snackbar flottant se pose sur la ligne « Service en cours » du suivi, la seule qui vient de changer. Récurrent avec c05 (« Service terminé ! » posé sur le suivi et touchant la bulle d'onglets).
Recommandation : voir la section feedback. Ici, le changement d'état doit se lire dans l'écran lui-même (bandeau de statut en haut qui passe à « En cours »), avec un haptique ; pas de snackbar pour un succès de transition.

**E3-07, majeur (récurrent) : heures du suivi décalées d'une heure.**
Preuve : p02 et p09 affichent « Service en cours, 6 déc., 17:00 » alors que l'horloge indique 18:00. `formatAbsoluteDateTime` formate la date reçue sans `toLocal()` (`date_utils.dart:19-20`, appelé ligne 913). Cause racine déjà connue ; je la remonte parce qu'à cette étape elle devient visible par les deux parties au moment où elles vérifient ce qui s'est passé, ce qui touche directement la confiance.
Recommandation : convertir en heure locale dans l'utilitaire, et afficher un relatif (« il y a 2 min ») pour les événements du jour.

### 3. Détail client, service en cours (c03)

**E3-08, majeur : troisième couleur d'accent sur le bouton de fin.**
Preuve : c03. « Confirmer la fin du service » est en `oc.success` (`#2DD17A` en sombre, `booking_detail_page.dart:1609`), juste sous « Accéder au chat » en menthe `#6FE8CC`. Deux verts de luminance proche, côte à côte, sans raison sémantique lisible : le vert succès signifie « c'est fait », pas « faites ceci ».
Recommandation : le bouton de fin prend la couleur primaire, et devient la seule action pleine de l'écran (le chat passe en secondaire tant que la fin n'est pas confirmée). Le vert succès est réservé aux confirmations après coup (icône, état).

**E3-09, majeur : deux boutons pleins sur le même écran.**
Preuve : c03. Le chat (plein, dans le contenu) et la fin (plein, en pied de page) se disputent l'attention ; la règle « une action dominante par écran » n'est pas tenue.
Recommandation : un seul bouton plein par état. Tableau cible : accepté, prestataire = « Démarrer » ; en cours, client = « Confirmer la fin » ; terminé, chacun = « Noter X » ; terminé et noté = aucun bouton plein, le chat devient un lien.

**E3-10, majeur : la carte Contact juxtapose deux états contradictoires.**
Preuve : c03, c05, c08. « Numéro non encore partagé » en gris, puis « Votre numéro est partagé » en vert, dans la même carte. Le client lit d'abord « non partagé » et ne comprend pas de quel numéro il s'agit.
Recommandation : deux lignes nommées et symétriques, par exemple « Numéro de Moussa : pas encore partagé » et « Votre numéro : partagé avec Moussa » (prénoms d'exemple, ceux des fixtures de test), ou une seule ligne qui ne parle que de l'autre partie, l'état du sien passant dans un sous-texte.

**E3-11, mineur : action d'annulation en icône seule dans l'en-tête pendant le service.**
Preuve : c03, p01, p02. Le cercle barré (`Icons.cancel_outlined`, ligne 174) côtoie le drapeau de signalement ; deux icônes de gravité différente, sans libellé, de même poids. Elle disparaît après la fin (c05), ce qui est correct.
Recommandation : regrouper dans un menu « ... » natif (UIMenu / `PullDownButton`) avec « Annuler la réservation » en rouge et « Signaler » ; l'en-tête garde une seule icône.

**E3-12, mineur : distance avec un point décimal.**
Preuve : c03, p01. « ~7.9 km » au lieu de « 7,9 km » en français.
Recommandation : formater via `NumberFormat` de la locale.

### 4. Dialogue de confirmation de fin (c04)

**E3-13, majeur : dialogue sur mesure, ni natif ni cohérent avec les autres dialogues de la même page.**
Preuve : c04. Pastille icône verte, bouton plein vert, « Annuler » en texte menthe (`booking_detail_page.dart:1494-1560`). La même page utilise un `AlertDialog` Material pour l'annulation après acceptation (lignes 48-80) et un troisième dialogue sur mesure avec icône rouge pour l'annulation d'une demande (lignes 1351-1410). Trois grammaires de confirmation sur un seul écran ; aucune n'est une alerte iOS.
Recommandation : une fonction partagée de confirmation adaptative (alerte Cupertino ou feuille d'actions sur iOS), deux boutons, l'action principale en gras à droite, l'action destructive en rouge système. Aucune pastille d'icône.

**E3-14, majeur : « Annuler » est ambigu dans ce contexte.**
Preuve : c04. Sur une page où « annuler » signifie aussi « annuler la réservation », le bouton « Annuler » du dialogue de fin peut faire craindre une annulation du service.
Recommandation : « Pas encore » ou « Retour ». Titre plus concret : « Le service est terminé ? » ; corps : « Confirmez seulement si Moussa a bien réalisé la prestation. Vous pourrez ensuite le noter. »

**E3-15, mineur : texte du dialogue peu contrasté.**
Preuve : c04. Corps en `bodySmall` 13 pt gris secondaire centré sur fond sombre : lisible mais fatigant, et plus petit que le texte courant de la page.
Recommandation : réglé par le passage à l'alerte native (typographie système).

### 5. Détail après la fin (c05, p09)

**E3-16, majeur : emphase inversée au moment de noter.**
Preuve : c05, p09. « Laisser un avis » est un `OutlinedButton` (ligne 836) sous « Accéder au chat » plein. Au moment où l'avis est la seule chose utile, il est secondaire.
Recommandation : en état terminé non noté, une carte « Comment s'est passé le service avec Moussa ? » en haut de page avec avatar et cinq étoiles directement tapables (un tapotement ouvre la feuille d'avis avec la note déjà choisie). Le chat passe en lien secondaire.

**E3-17, majeur : « Partager mon numéro » toujours proposé après la fin.**
Preuve : p09, p11. La condition n'examine que `hasShared` (lignes 547-555), jamais le statut. Proposer de partager son numéro une fois la relation terminée n'a pas de sens et envoie un mauvais signal de confidentialité.
Recommandation : masquer le bouton en `done`. Le numéro déjà partagé par l'autre reste visible si la règle métier l'impose.

**E3-18, mineur : informations d'intervention devenues inutiles toujours en avant.**
Preuve : c05, c08, p09, p11. « Itinéraire », la distance et le bouton chat plein restent au même rang qu'avant le service.
Recommandation : divulgation progressive. En `done`, replier Adresse et Créneau dans un résumé (« Titre du service, jeu. 10 déc., Dakar »), garder le suivi et l'avis.

**E3-19, mineur : pas de mise en avant du nouvel état.**
Preuve : c05. Le seul signal de fin est le snackbar et une ligne de suivi hors champ. Pas d'haptique, pas de transition.
Recommandation : bandeau de statut en haut de page qui passe à « Terminé » avec une animation courte et `HapticFeedback.mediumImpact` (aucune occurrence d'haptique dans les deux fichiers relus).

### 6. Écran d'avis (c06, c07, p10)

**E3-20, bloquant : cinq étoiles cochées par défaut.**
Preuve : c06, p10. `int _rating = 5;` (`review_form_page.dart:97`). Il suffit d'appuyer sur « Envoyer » pour publier un 5/5. Les notes sont le signal de confiance central de la place de marché ; une valeur par défaut gonfle mécaniquement les moyennes et rend les notes moins utiles pour tout le monde.
Recommandation : aucune étoile sélectionnée, bouton d'envoi désactivé tant qu'aucune note n'est choisie, libellé dynamique sous les étoiles (« Décevant », « Moyen », « Bien », « Très bien », « Excellent ») et haptique de sélection.

**E3-21, majeur : on ne sait pas qui l'on note ni pour quel service.**
Preuve : c06, p10. Titre générique « Évaluez le prestataire » / « Évaluez le client », aucun nom, aucun avatar, aucun rappel du service ni de la date. La page de détail possède pourtant `UserAvatar` et les données nécessaires (lignes 314-465).
Recommandation : en-tête avec avatar, prénom et une ligne « Titre du service, jeu. 10 décembre ». Titre : « Comment s'est passé le service avec Moussa ? » côté client, « Comment s'est passée la prestation chez Awa ? » côté prestataire (prénoms d'exemple, ceux des fixtures de test).

**E3-22, majeur : page pleine au lieu d'une feuille, bouton au milieu du vide.**
Preuve : c06, p10. Une page poussée avec `AppBar` Material (`review_form_page.dart:145-150`), deux tiers d'écran vides, le bouton d'envoi flottant à mi-hauteur, la barre d'onglets disparue alors qu'elle était visible sur le détail.
Recommandation : feuille modale via `showAppSheet` (règle du projet), hauteur moyenne, pied de page fixe dans le corps comme l'impose `design-bar.md`. La feuille garde le contexte du détail derrière et se ferme naturellement.

**E3-23, mineur : sous-titre identique des deux côtés et redondant.**
Preuve : c06, p10. « Votre avis aide la communauté à faire confiance. » s'affiche au client comme au prestataire ; le titre de navigation « Laisser un avis » répète le titre de contenu.
Recommandation : supprimer le titre de navigation dans la feuille ; sous-titre spécifique (client : « Votre note aide d'autres clients à choisir. » ; prestataire : « Votre note aide les prestataires à savoir à qui ils ouvrent leur porte. ») et une mention de visibilité (« Visible sur le profil de Moussa »).

**E3-24, mineur : étoiles petites, alignées à gauche, contour vide à peine visible.**
Preuve : c07. Étoiles de 40 pt alignées à gauche avec 8 pt d'écart ; l'étoile vide utilise `oc.border` (`review_form_page.dart:252`), presque invisible en sombre.
Recommandation : rangée centrée, cibles de 48 pt, contour vide en `secondaryText` à 40 %, glissement du doigt sur la rangée pour noter.

**E3-25, mineur : aucune aide pour le commentaire, aucune limite.**
Preuve : c06. « Partagez votre expérience… » sans compteur ni limite (`maxLines: 6`, pas de `maxLength`).
Recommandation : quelques pastilles de suggestions selon la note (« Ponctuel », « Soigneux », « Bonne communication »), limite et compteur discrets.

### 7. Après l'envoi de l'avis (c08, p11)

**E3-26, majeur : l'avis donné n'est pas restitué.**
Preuve : c08, p11. Un bandeau « Avis envoyé, merci ! » remplace le bouton (lignes 805-834) ; ni la note ni le commentaire ne sont rappelés, rien n'indique si l'autre a noté. La feuille d'avis se ferme par un simple `pop` sans retour propre (`review_form_page.dart:122`).
Recommandation : carte « Votre avis » avec les étoiles données et l'extrait du commentaire, et une ligne d'état sur l'avis de l'autre (« Moussa ne vous a pas encore noté »). Si l'avis est modifiable pendant une fenêtre, un lien « Modifier ».

**E3-27, mineur : le bandeau de succès change de couleur selon le thème.**
Preuve : c08 (vert vif sur fond vert foncé) contre p11 (texte vert sur fond menthe pâle). Même composant, deux impressions très différentes, et le texte vert sur teinte claire en clair est sous le seuil AA, défaut déjà documenté pour les badges de confiance dans `app_theme.dart` (lignes 108-117) mais non appliqué ici.
Recommandation : réglé par la carte « Votre avis » (E3-26). À défaut, utiliser `trustVerifiedText` pour le texte en clair.

### 8. Transverse à la page de détail

**E3-28, majeur : le statut vit en bas de page.**
Preuve : toutes les captures du détail. Le seul endroit qui dit où en est la réservation est la carte « Suivi », dernière de la liste, sous la ligne de flottaison dès que le contact et le chat sont affichés.
Recommandation : un bandeau de statut en tête de page (pastille d'état, phrase d'action : « En cours. Confirmez la fin quand Moussa a terminé. ») qui porte aussi l'action dominante. Le suivi détaillé reste en bas.

**E3-29, majeur : la bulle d'onglets chevauche le suivi.**
Preuve : c05, c08, p02, p09, p11. La liste se termine avec un padding fixe de 32 pt (`booking_detail_page.dart:189`) au lieu d'ajouter `MediaQuery.paddingOf(context).bottom`, contrairement à la règle de `design-bar.md` ; la bulle repliée recouvre une pastille et une date du suivi.
Recommandation : appliquer la règle (padding bas dynamique) ; vérifier aussi le cas où le pied de page disparaît après une transition.

**E3-30, mineur : pied de page plein, non verre.**
Preuve : c03, p01. Le pied de page est un bloc `cardSurface` avec une bordure supérieure (lignes 1300-1306, 1600-1606), posé au-dessus de la barre d'onglets en verre : deux matériaux empilés.
Recommandation : bouton flottant sur fond transparent avec un léger dégradé de lisibilité, ou matériau verre identique à la barre système.

**E3-31, mineur (à vérifier) : badge prestataire inchangé.**
Preuve : p01 à p11, le badge de la bulle prestataire reste à 6 après démarrage, fin et avis, alors que celui du client passe de 6 à 5 (c03 puis c05). Peut être correct si d'autres missions sont comptées ; à confirmer contre la définition de `providerInboxCount`.

**E3-32, mineur : libellés de chat incohérents.**
Preuve : c03 (« Accéder au chat ») contre la boîte de réception prestataire (« Ouvrir le chat », `inboxOpenChat` dans `app_fr.arb`). Même action, deux verbes.
Recommandation : un seul libellé, idéalement nominatif : « Message » ou « Écrire à Moussa ».

## Remise en question du design

### Système de couleurs : trop d'accents, et une marque qui s'inverse

Sur la seule page de détail en étape 3, on compte en sombre : menthe primaire, vert succès, ambre des étoiles (écran d'avis), rouge des badges, et le marine qui devient « accent » ; en clair : marine primaire, vert succès sur l'icône WhatsApp, le bandeau et la barre d'onglets prestataire, ambre, rouge, plus le violet `statusInProgress` ailleurs dans les listes. Cela fait cinq teintes porteuses de sens, dont deux verts. Le vert succès sert à la fois d'appel à l'action (bouton de fin), d'état (numéro partagé, avis envoyé), d'identité de rôle (teinte des onglets prestataire, `app_shell.dart:147`) et de marque tierce (WhatsApp). Une couleur qui veut tout dire ne dit plus rien.

Plus fondamental : la couleur primaire n'est pas stable. Marine en clair, menthe en sombre, avec `accent` inversé. Un utilisateur qui bascule d'apparence change de marque. Les captures donnent l'impression d'une distinction client contre prestataire qui n'existe pas dans le code, et la vraie distinction de rôle (teinte d'onglets verte) est quasi invisible.

Proposition :
- Une seule couleur de marque, déclinée par thème pour le contraste : par exemple une sarcelle profonde en clair (assez sombre pour porter du texte blanc) et la menthe en sombre. Même teinte, deux luminances.
- Le marine devient l'encre neutre (titres, texte principal), jamais un bouton.
- Le vert succès est réservé aux états terminés (icône de coche, pastille « Terminé ») et n'est jamais le fond d'un bouton.
- L'ambre reste exclusif aux étoiles. Le rouge reste exclusif au destructif et aux badges.
- Le rôle se signale par le badge de mode existant (`mode_badge.dart`) et le contenu, pas par une teinte différente de la barre système.
- Règle écrite dans `design-bar.md` : au plus une couleur d'action par écran, plus les couleurs d'état.

### Hiérarchie typographique

Inter via Google Fonts partout, 14 pt pour le texte courant, 13 pt pour les étiquettes de section en gris demi-gras, 16 pt demi-gras pour les boutons, 20 pt gras pour les titres de contenu. Conséquences visibles :
- Les libellés de boutons sont plus gros et plus gras que le contenu ; la page se lit par ses boutons, pas par ses informations.
- Les étiquettes de section grises (« Créneau », « Adresse », « Contact », « Suivi ») ont toutes le même poids : rien ne guide l'œil vers l'information qui compte à cette étape.
- L'écran d'avis répète son titre (barre de navigation et titre de contenu) et met le sous-titre en 13 pt gris, donc la seule phrase qui donne du sens est la moins lisible.
- Inter aux petites tailles paraît plus large et plus « web » que la police système iOS ; avec des composants Material, cela renforce l'impression d'application multiplateforme.

Proposition : une échelle courte et écrite (titre de page, titre de section, corps 15 à 16 pt, légende 13 pt), texte courant à 15 pt minimum, libellés de boutons au même corps que le texte (graisse seule pour l'emphase). Soit adopter la police système sur iOS pour la sensation native, soit garder Inter pour la marque mais avec un interlettrage resserré sur les titres. Le titre de contenu porte la phrase utile (le nom de la personne, le statut), la barre de navigation reste neutre ou vide.

### Retours d'action : snackbars, bandeaux et dialogues

À cette seule étape on trouve : snackbar de succès (« Service démarré », « Service terminé ! »), snackbar d'information (« Numéro copié »), snackbar d'erreur rouge, bandeau en ligne (« Avis envoyé, merci ! »), dialogue sur mesure à icône (fin), dialogue Material (annulation après acceptation), dialogue sur mesure à icône rouge (annulation de demande), et une fermeture silencieuse (envoi d'avis). Rayons : 10 pt pour les snackbars, 12 pour les boutons, 16 pour les cartes, 20 pour les dialogues.

Règle proposée :
- Geste irréversible : confirmation native iOS (alerte ou feuille d'actions), toujours la même fonction partagée.
- Succès d'une transition d'état : l'écran change lui-même (bandeau de statut, nouvelle action dominante) avec un haptique. Pas de snackbar.
- Snackbar : uniquement pour une information passagère sans changement d'état (copié) et pour les erreurs, avec « Réessayer ». Positionné au-dessus du pied de page et de la barre d'onglets, jamais sur le contenu modifié.
- Bandeau en ligne : uniquement pour un état durable qui demande attention (notifications coupées, par exemple), pas pour un remerciement.
- Deux rayons dans tout le système (petits éléments, conteneurs), pas quatre.

### Sensation native

La barre d'onglets est la vraie barre iOS 26 en verre, et la page de détail l'entoure de composants Material : `AppBar` Material centrée, `ElevatedButton` et `OutlinedButton` Material, `Dialog` et `AlertDialog` Material, `SnackBar` Material, icônes Material Icons à côté des symboles SF de la barre. Aucun composant Cupertino ou adaptatif n'est utilisé dans les écrans relus (une seule occurrence dans tout `lib/src`). Le contraste entre la barre système et le reste fait ressortir le côté générique, que `design-bar.md` demande justement d'éviter.

Les cartes bordées empilées (fond, carte blanche ou gris foncé, bordure grise) ajoutent un double repère que le style « liste groupée en retrait » d'iOS n'a pas : en sombre, la bordure est quasi invisible et la carte ressemble à un bloc flottant ; en clair, la bordure et l'ombre de couleur se cumulent.

Proposition, par ordre de rendement :
1. Confirmations et menus en natif (alerte, feuille d'actions, menu déroulant de l'en-tête).
2. Écran d'avis en feuille via `showAppSheet`.
3. Détail en liste groupée : une carte « Détails » (service, créneau, adresse), une carte « Contact », une carte « Suivi », sans bordure, séparateurs fins.
4. Icônes : un seul jeu (symboles SF via le paquet déjà utilisé pour la barre, ou un jeu de contour unique), pas de mélange contour / plein.
5. Haptiques sur les trois transitions (démarrer, confirmer, noter).

### Clair contre sombre

Le sombre est le plus abouti visuellement (contrastes justes, menthe lumineuse), mais il souffre de la proximité menthe / vert succès. Le clair est plus terne : marine sur gris bleuté, vert succès sur blanc, l'ensemble manque d'une couleur qui « respire ». Unifier la marque (ci-dessus) règle les deux à la fois. Point de vigilance : chaque nouveau composant doit être vérifié dans les deux thèmes, car les variantes AA prévues pour le clair (`trustVerifiedText` et voisines) ne sont pas réutilisées hors des badges de confiance.

### Ton et rédaction

Le ton oscille entre administratif (« Confirmer la fin ? », « En confirmant, le service sera marqué comme terminé ») et enthousiaste (« Service terminé ! », « Avis envoyé, merci ! »), sans jamais nommer la personne. Pour un service à domicile entre particuliers, le nom de l'autre est le meilleur vecteur de confiance. Proposition : phrases courtes, à la deuxième personne, avec le prénom, peu de points d'exclamation (« Service terminé. Notez Moussa. »), verbes d'action sur les boutons (« Démarrer », « Confirmer la fin », « Noter Moussa », « Écrire à Moussa »).

## Top 10 priorisé

1. **E3-20** (bloquant) : supprimer la note par défaut, envoi désactivé sans note, libellés de note. Petit changement, gros enjeu de confiance.
2. **E3-04** (bloquant) : confirmation native avant « Démarrer le service », plus haptique.
3. **E3-05 + E3-28** (majeur) : bandeau de statut en tête de page avec la phrase d'action pour chaque rôle et chaque état ; le prestataire en cours voit « Le client confirmera la fin ».
4. **E3-08 + E3-09 + E3-16** (majeur) : une seule action pleine par état ; « Confirmer la fin » puis « Noter X » deviennent dominants, le chat redevient secondaire ; plus de vert succès sur un bouton.
5. **E3-21 + E3-22** (majeur) : avis en feuille `showAppSheet` avec avatar, prénom et rappel du service, étoiles tapables depuis le détail.
6. **E3-13 + E3-14** (majeur) : une fonction de confirmation adaptative unique pour les trois dialogues de la page ; « Pas encore » au lieu d' « Annuler ».
7. **Système de couleurs** : une couleur de marque stable entre clair et sombre, vert réservé aux états, rôle signalé par le badge de mode ; règle ajoutée à `design-bar.md`.
8. **E3-06 + feedback** : retirer les snackbars de succès de transition, garder snackbar pour copier et erreurs, placés au-dessus des barres.
9. **E3-29 + E3-07** (majeur) : padding bas dynamique sous la barre d'onglets, heures du suivi en local.
10. **E3-01 + E3-17 + E3-26** (majeur) : actions de contact étiquetées (Appeler, WhatsApp), masquer le partage de numéro après la fin, restituer l'avis donné et l'état de l'avis de l'autre.

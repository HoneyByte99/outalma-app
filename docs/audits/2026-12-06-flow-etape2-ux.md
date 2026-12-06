# Audit UX, flux de réservation, étape 2 : détail accepté, partage du numéro, chat

Date : 2026-12-06. Test de bout en bout sur deux simulateurs : client sur iPhone 17 Pro en mode sombre (Awa Diop), prestataire sur iPhone 17 en mode clair (Moussa Ndiaye). Les deux ouvrent le détail de la réservation acceptée puis le chat ; le client partage son numéro ; échange « salut » / « ok » en temps réel.

Captures : `scratchpad/flow/2-chat/` (préfixe c = client, p = prestataire) et `1-reservation-prestataire/09-apres-acceptation-suivi-1655.png` (noté « 09 » ci-dessous). Les causes citées ont été vérifiées dans le code (`lib/src/features/chat/chat_page.dart`, `lib/src/features/booking/booking_detail_page.dart`, `lib/src/core/utils/date_utils.dart`, `lib/src/data/firestore/firestore_serialization.dart`, `lib/src/app/app_theme.dart`).

## Verdict

Le temps réel fonctionne (message reçu en moins d'une seconde, accusé de lecture, badge « Acceptée » mis à jour en direct), mais l'expérience ne tient pas encore la barre « calme, premium, une action dominante ». Trois problèmes cassent la confiance : les heures affichées sont fausses d'une heure, le chat s'ouvre vide et sans aucun lien avec la réservation, et le bloc Contact partage un numéro en un seul tap avec des libellés ambigus. Autour, l'écran de détail empile deux boutons primaires et une barre d'onglets réduite qui recouvre le contenu, et le chat diffère d'un côté à l'autre (en-tête, couleur d'accent, avatar photo contre illustration). Rien de tout cela n'est profond : la plupart des corrections tiennent en quelques lignes, et la refonte proposée réutilise les composants existants.

## Constats par écran

Échelle : **bloquant** (casse la confiance ou induit une erreur), **majeur** (incohérence visible qui dégrade la perception de qualité), **mineur** (finition).

### A. Liste « Mes réservations » côté client

**A1. Badge de statut peu sémantique** (mineur). Preuve : c02-liste-acceptee.png.
Le badge « Acceptée » a le même habillage (contour et texte menthe) que la puce de filtre « jeu. 10 déc. », le bouton « Mois » et le sélecteur « Client ». Un statut devrait se lire comme un statut, pas comme un contrôle.
Recommandation : badge plein et discret (fond teinté, sans contour), couleur propre à chaque statut (en attente, acceptée, en cours, terminée), jamais réutilisée par un contrôle.

Point positif : le passage à « Acceptée » s'est fait en direct, sans rafraîchir.

### B. Détail de la réservation (deux côtés)

**B1. Deux actions primaires sur le même écran** (majeur). Preuves : c04-detail-client-contact.png, 09.
« Accéder au chat » est un `ElevatedButton` pleine largeur au milieu du contenu (`_ChatButton`). Côté prestataire, « Démarrer le service » est aussi un `ElevatedButton` dans la barre du bas (`_MarkInProgressBar`). Même style, même poids : l'œil ne sait pas lequel est l'action du moment. Côté client, le seul primaire est « Accéder au chat », placé entre Contact et Suivi, donc sous la ligne de flottaison.
Recommandation : un seul primaire par état, toujours au même endroit (pied d'écran). Client, réservation acceptée : « Écrire à Moussa » en pied. Prestataire avant le jour J : « Écrire à Awa » en pied, « Démarrer le service » n'apparaît que le jour du créneau (voir B6). Le chat dans le contenu devient une action secondaire dans la ligne de la personne (icône bulle), à côté de l'appel quand le numéro est partagé.

**B2. La barre d'onglets réduite recouvre le contenu** (majeur). Preuves : c03-detail-client-itineraire.png, c04, c05-numero-partage-sans-confirmation.png, 09.
En défilant, la barre d'onglets passe en bulle unique en bas à gauche (comportement natif iOS 26). Sur c04 et c05, la bulle masque le troisième jalon « Service à venir » du Suivi ; sur c03 la barre déployée passe au-dessus du bloc Contact. Côté prestataire (09), la bulle est empilée sous la barre « Démarrer le service » : deux étages fixes en bas d'un écran poussé. Causes : la `ListView` du détail finit par un padding fixe de 32 au lieu d'ajouter `MediaQuery.paddingOf(context).bottom` (règle explicite de design-bar.md), et l'écran est poussé à l'intérieur du shell à onglets alors qu'il porte sa propre barre d'action (`bottomNavigationBar`).
Recommandation : pousser le détail (et le chat) au-dessus du shell, sans barre d'onglets, comme toute vue de détail iOS ; à défaut, ajouter le padding du bas et ne jamais combiner barre d'action et barre d'onglets.

**B3. Itinéraire et distance montrés au client** (majeur). Preuves : c03, c04, c05.
C'est le prestataire qui se déplace, pourtant le client voit « Distance estimée : ~7.9 km » et un gros bouton « Itinéraire » vers sa propre adresse. Cause : `_AddressSection` ne regarde que le statut (`canShowDirections`), jamais le rôle, et la distance est calculée entre l'adresse et la zone de service la plus proche du prestataire, une donnée sans sens pour le client. Le nombre est en plus formaté avec un point décimal (`toStringAsFixed`), alors que le français attend « 7,9 km ».
Recommandation : côté client, afficher seulement l'adresse (avec « Modifier » tant que c'est possible) ; côté prestataire, distance et itinéraire. Formater la distance avec `NumberFormat` selon la locale.

**B4. Bloc Contact ambigu, partage sans confirmation** (bloquant). Preuves : c04, c05, 09.
- « Numéro non encore partagé » ne dit pas de qui il s'agit : c'est le numéro de l'autre partie, mais rien ne le nomme.
- Après partage (c05), on lit « Numéro non encore partagé » juste au-dessus de « Votre numéro est partagé » : deux phrases qui semblent se contredire.
- Le partage part au premier tap (`_SharePhoneButton._share` appelle directement le dépôt), sans confirmation, sans aperçu de ce que l'autre verra, sans moyen de revenir en arrière. Pour une donnée personnelle, c'est le seul geste de l'écran qui mériterait une confirmation.
- Le libellé du bouton expose le numéro complet au format E.164 brut, sans espaces, en 13 pt (plus petit que le reste de la carte) : lisible par-dessus l'épaule, illisible pour soi.
- Côté prestataire après partage (observation du testeur, pas de capture dans le lot) : le numéro du client s'affiche en couleur d'accent avec, à droite, une icône bulle verte. Dans le code, cette icône est `Icons.chat_outlined` en couleur succès et ouvre WhatsApp (`_CallablePhone._whatsapp`), sans libellé visible : elle se lit comme « SMS » ou comme le chat interne, et fait concurrence au chat de l'app juste en dessous.
Recommandation : titrer la carte « Coordonnées » et nommer chaque ligne (« Numéro de Moussa : pas encore partagé », « Votre numéro : partagé avec Moussa »). Bouton « Partager mon numéro avec Moussa » sans le numéro dans le libellé ; au tap, feuille `showAppSheet` qui montre le numéro formaté (« +221 77 XXX XX XX »), explique qui le verra et quand il disparaît, avec « Partager » et « Annuler ». Ajouter « Ne plus partager ». Afficher les numéros formatés pour la lecture. Pour l'autre partie : deux actions étiquetées « Appeler » et « WhatsApp » (logo ou libellé), le chat interne restant l'action principale.

**B5. Annulation cachée derrière une icône ambiguë** (majeur). Preuves : c03, 09.
L'en-tête porte deux icônes nues : ⊗ (annuler la réservation, `Icons.cancel_outlined`) et un drapeau (signaler). Le ⊗ se lit comme « fermer » ; à côté du chevron retour, l'utilisateur peut le toucher en pensant quitter l'écran. Une action destructive et rare ne doit pas occuper la place la plus visible de l'en-tête.
Recommandation : un seul bouton « ••• » qui ouvre un menu avec « Annuler la réservation » (en rouge, avec la feuille de motif existante) et « Signaler ».

**B6. « Démarrer le service » disponible quatre jours avant le créneau, sans confirmation** (majeur). Preuve : 09 (capture à 17:56 le 6 déc., créneau le jeu. 10 déc. à 09:00).
Le bouton est actif dès l'acceptation, déclenche la transition au premier tap et le serveur (`markInProgress` dans `functions/src/index.ts`) ne vérifie que le statut, pas la date. Un tap distrait fait passer la réservation « en cours » quatre jours trop tôt.
Recommandation : avant le jour J, remplacer le bouton par une ligne d'information (« Le service commence jeu. 10 déc. à 09:00 ») ; le jour même, bouton actif avec confirmation courte. Garde côté serveur à aligner (fenêtre autour de `scheduledAt`), à décider avec le produit.

**B7. Le statut n'apparaît pas en tête du détail** (majeur). Preuves : c03, c04.
Le détail ouvre sur la carte de la personne, puis Service, Message, Créneau, Adresse ; le statut « Acceptée » n'existe qu'implicitement dans le Suivi, tout en bas. Le test « hiérarchie évidente en 3 secondes » échoue : on ne sait pas d'un coup d'œil où en est la réservation ni quand elle a lieu.
Recommandation : carte de tête unique : badge de statut, service, créneau en gros (« Jeu. 10 déc., 09:00 », avec « dans 4 jours »), puis la personne. Voir la refonte plus bas.

**B8. Le message de la demande en gris secondaire** (mineur). Preuve : c03.
Le texte de la demande, contenu principal de la carte, est en `secondaryText`, alors que les titres de section (« Service », « Message ») ont presque la même valeur. Le contraste hiérarchique est inversé.
Recommandation : corps du message en couleur de texte principale ; titres de section en petites capitales ou en gris plus clair, plus petits.

**B9. Heures du Suivi décalées d'une heure** (bloquant, récurrent depuis l'étape 1). Preuves : c04, c05, 09.
« Demande envoyée 6 déc., 16:55 » et « Demande acceptée 16:56 » alors que l'appareil affichait 17:55 à 17:56. Même cause que dans le chat (voir C5).

**B10. Pictogramme de genre illisible** (mineur). Preuves : c03, c06.
La petite silhouette grise à droite du nom ressemble à une épingle ou à une icône d'information. Sa fonction (indiquer le genre) n'est pas lisible et n'aide pas la décision à ce stade.
Recommandation : la retirer de l'en-tête du chat et de la carte personne ; si elle doit rester, la placer dans le profil avec un libellé.

### C. Chat

**C1. Le chat s'ouvre vide, sans contexte ni lien vers la réservation** (bloquant). Preuves : c06-chat-client-vide.png, p01-chat-vide-sans-contexte.png.
Les deux côtés voient « Démarrez la conversation / Coordonnez les détails du service ici. » sur un écran vide. Le message initial de la demande, le créneau et l'adresse, qui existent déjà, ne sont pas repris ; aucun rappel du service, aucun accès au détail. Le chat connaît pourtant sa réservation (`chat.bookingId`, déjà lu dans `ChatPage.build` pour verrouiller le composeur).
Recommandation :
- Carte de réservation épinglée sous l'en-tête (service, créneau, statut), qui ouvre le détail au tap ; elle se replie au défilement comme les autres éléments épinglés (`ScrollFold`).
- Le message de la demande affiché comme premier message du client (avec la mention « Message de la demande »), suivi d'un message système « Demande acceptée le 6 déc. à 17:56 ». La conversation commence alors avec du contenu réel.
- Si l'écran reste vide malgré tout, un état vide orienté action (deux ou trois suggestions tapables, par exemple « Confirmer l'adresse », « Préciser l'heure d'arrivée ») au lieu d'une icône décorative.

**C2. En-tête différent selon le côté** (majeur). Preuves : c06 contre p01.
Côté client : avatar, nom, pictogramme de genre et chevron, le tout tappable vers le profil du prestataire. Côté prestataire : le nom seul, sans avatar ni chevron. Cause : `otherIsProvider` dans `ChatPage.build`, seule branche qui construit l'avatar ; l'autre branche est un simple `Text(chatTitle)`.
Recommandation : même en-tête des deux côtés : avatar, nom, et en sous-titre le service et la date (« Nounou à temps plein · jeu. 10 déc. »). Le tap ouvre le profil public du prestataire, ou côté prestataire une feuille résumé du client (la carte `_ClientSummary` existe déjà dans le détail).

**C3. En-tête et composeur sur bandeaux teintés** (majeur). Preuves : c06, p01, comparées à c03 et 09.
L'`AppBar` du chat force `backgroundColor: oc.surface`, alors que le thème place les en-têtes sur le fond de page (règle iOS 26 de design-bar.md, appliquée sur le détail). Résultat : bandeau gris bleuté en sombre, blanc sur fond gris clair en clair, avec une rupture nette entre l'en-tête et la liste. Le composeur répète l'effet (`cardSurface` plus un filet en haut). L'écran paraît « encadré », loin du verre natif.
Recommandation : en-tête sur le fond de page avec `SoftTopEdge` pour le contenu qui défile dessous ; composeur flottant en capsule au-dessus du clavier, sans bandeau ni filet.

**C4. Deux icônes de modération en vedette dans l'en-tête** (mineur). Preuves : c06, p01.
Bloquer (⊘) et signaler (drapeau) occupent l'en-tête en permanence, pour des gestes rares. Le blocage demande bien une confirmation (bon point), mais l'en-tête transmet un message de méfiance dès le premier échange.
Recommandation : un menu « ••• » (Voir la réservation, Bloquer, Signaler).

**C5. Heures des messages fausses d'une heure** (bloquant). Preuves : c09-salut-envoye-1658.png (16:58 affiché à 17:59), c14-ok-recu.png, p10-salut-recu.png, p13-ok-envoye.png.
Cause confirmée : `dateTimeFromFirestore` renvoie `raw.toDate().toUtc()` et `formatTime` fait `DateFormat('HH:mm').format(dt)` sans `toLocal()`. Même défaut pour le séparateur de jour (`isDifferentDay`, `formatChatDaySeparator`) : autour de minuit, un message peut tomber sous le mauvais « Aujourd'hui / Hier ». Au Sénégal (UTC+0) le défaut est invisible, en France il est systématique. Dans une app où l'on convient d'horaires, une heure fausse est une rupture de confiance.
Recommandation : convertir en heure locale à l'affichage dans les helpers de `date_utils.dart` (un seul endroit), et ajouter un test qui fixe un fuseau non nul.

**C6. Pas de majuscule automatique** (mineur). Preuves : c08-salut-sans-majuscule.png, p12-ok-saisi.png.
Le clavier démarre en minuscules ; tous les messages du test commencent par une minuscule. Cause : le `TextField` du `_InputBar` n'a pas `textCapitalization: TextCapitalization.sentences`.
Recommandation : l'ajouter (et vérifier les autres champs de texte libre de l'app, dont le message de demande).

**C7. Le micro qui devient « envoyer » décale la barre** (mineur). Preuves : c07-clavier.png contre c08.
Le micro vit dans un emplacement de 56 × 56, le bouton d'envoi fait 48 × 48. Au premier caractère, le champ s'élargit de 8 points, l'icône appareil photo saute vers la droite et le centre du bouton se déplace. Petit, mais visible à chaque message.
Recommandation : même emplacement fixe pour les deux états, transition en fondu et échelle (`AnimatedSwitcher`), aucun déplacement du champ.

**C8. Le micro est l'élément le plus fort de l'écran** (mineur). Preuves : c06, p01.
Un disque plein couleur d'accent de 56 points pour un enregistrement vocal à maintenir, alors que l'usage dominant ici est le texte. Le geste « maintenir pour enregistrer » n'est pas annoncé ; un tap simple ne fait rien de visible.
Recommandation : micro en simple icône à l'intérieur du champ (comme Messages) ; flèche d'envoi pleine qui n'apparaît qu'avec du texte ; au tap court sur le micro, une info-bulle « Maintenez pour enregistrer ».

**C9. Pièces jointes réparties des deux côtés du champ** (mineur). Preuves : c06, p01.
Galerie à gauche hors du champ, appareil photo à droite dans le champ. Deux points d'entrée pour la même intention.
Recommandation : un seul bouton « + » à gauche qui propose Photo, Galerie (et plus tard Document, Position).

**C10. Bulles décentrées et peu lisibles** (mineur). Preuves : c09, c14, p13.
- Les bulles envoyées s'arrêtent 36 points avant la marge droite (`SizedBox(width: 36)` ajouté « pour aligner l'heure »), alors que les bulles reçues collent à l'avatar à gauche : la colonne de droite flotte et ne s'aligne ni sur le composeur ni sur le bouton.
- Bulle reçue en sombre : fond `surface` presque identique au fond de page, plus un contour ; contraste faible (c14).
- L'avatar est aligné sur le bas de la ligne bulle plus heure : il chevauche l'heure au lieu de s'aligner sur la bulle, et il est répété à chaque message au lieu d'un par groupe.
- Heure en 10 points et couleur `icons` : sous le minimum lisible d'iOS (11 points) et contraste faible.
Recommandation : marges symétriques (16 points des deux côtés), bulle reçue pleine sans contour, avatar une fois par groupe aligné sur la dernière bulle, heure en 11 points minimum, affichée par groupe.

**C11. Accusé de lecture peu distinct en clair** (mineur). Preuves : p13 contre c09.
Le double trait « lu » prend la couleur primaire : menthe en sombre (lisible), bleu marine en clair, à peine différent du gris « envoyé ».
Recommandation : couleur d'accent unique et lisible dans les deux thèmes (voir la remise en question des couleurs).

## Remise en question du design (chat et détail)

### Typographie

L'app utilise Inter via `GoogleFonts.inter` partout. Seuls deux styles fixent un interlettrage (titres, -0,3 et -0,2) ; les styles de corps et de libellé ne le fixent pas, et l'interlettrage positif de la typographie Material par défaut semble s'appliquer : les captures montrent un texte courant visiblement espacé (« Coordonnez les détails du service ici. », « Service », « Message », « Créneau »). Ce tracking large est la signature d'une app Material, pas d'une app iOS 26. L'état vide du chat titre en 13 points (`titleSmall`), plus petit que le corps des messages.

Proposition : sur iOS, la police système (SF Pro) donne immédiatement le rendu natif, le Dynamic Type et les bons interlettrages optiques ; Inter peut rester pour la marque (titres larges, écrans marketing). Si Inter reste partout, fixer un interlettrage nul ou légèrement négatif sur tous les styles et caler les tailles sur l'échelle iOS (17 corps, 15 sous-titre, 13 note, 11 légende).

### Avatars et images

Le client a une illustration dessinée (catalogue `assets/avatars`), le prestataire une photo réaliste de type portrait. Côte à côte dans le même fil, les deux registres se contredisent : l'un dit « app de jeu », l'autre « annuaire professionnel ». L'illustration est en plus recadrée serré sur un disque gris clair (p10), avec la tête coupée, alors que la photo remplit son cercle.

Proposition :
- Prestataires : photo réelle attendue (c'est un signal de confiance pour un service à domicile), avec une invitation claire à l'ajouter pendant l'onboarding.
- Clients sans photo : monogramme (initiales) sur une teinte de marque, plutôt qu'une illustration. Le monogramme est neutre, lisible à 28 points et cohérent avec une photo voisine.
- Si les illustrations restent : même cadrage (tête entière, marge interne constante), même fond teinté pour toutes, et jamais mélangées dans une même vue avec des photos sans ce cadre commun.

### Couleurs des bulles et accent selon le thème

La couleur primaire change d'identité selon le thème : bleu pétrole `#1B3A4B` en clair, menthe `#6FE8CC` en sombre. Conséquence : en clair, bulle envoyée, micro et boutons primaires sont bleu marine ; en sombre, tout est menthe. Le même produit a deux marques. Côté prestataire en clair, la bulle d'onglet réduite affiche en plus une icône verte (09), une troisième couleur d'accent.

Proposition :
- Une seule teinte d'accent dans les deux thèmes (la menthe ou un sarcelle), ajustée en luminance : sarcelle profond avec texte blanc en clair, menthe avec texte encre en sombre. Le bleu pétrole devient la couleur d'encre (titres, texte), pas l'accent.
- Bulles envoyées : accent plein. Bulles reçues : gris neutre plein, sans contour (équivalent `systemGray6` en clair, `systemGray5` en sombre). Rayon 18 à 20 points, coins continus, queue discrète sur la dernière bulle d'un groupe seulement.
- Vérifier le contraste des heures et des accusés dans les deux thèmes (4,5:1 pour le texte, 3:1 pour les icônes).

### Sensation native

- En-têtes sur le fond de page, contenu qui glisse dessous avec `SoftTopEdge` ; aucun bandeau teinté (chat) alors que le détail respecte déjà la règle.
- Composeur iOS 26 : capsule de verre flottante au-dessus du clavier, « + » à gauche, flèche d'envoi dans le champ, micro discret.
- Écrans poussés (détail, chat) sans barre d'onglets.
- Actions rares (annuler, bloquer, signaler) regroupées dans un menu « ••• » natif.
- Pied d'écran unique pour l'action principale, en verre, avec le padding de zone sûre.

### Refonte proposée du détail accepté

1. Carte de tête : badge « Acceptée », titre du service, créneau en grand avec compte à rebours, adresse (itinéraire seulement pour le prestataire).
2. Ligne personne : avatar, nom, note, puis deux icônes « Message » et « Appeler » (la seconde active seulement quand le numéro est partagé).
3. Carte Coordonnées libellée (voir B4), avec partage confirmé.
4. Demande initiale repliable (« Voir la demande »).
5. Suivi.
6. Pied d'écran : une seule action, selon le rôle et le moment (B1, B6).

## Top 10 priorisé

1. **Heures en local** (C5, B9) : convertir à l'affichage dans `date_utils.dart`, test avec fuseau non nul. Bloquant, correction d'une ligne par helper.
2. **Partage du numéro confirmé et libellé** (B4) : feuille de confirmation, lignes nommées, numéro formaté, « Ne plus partager », actions « Appeler » et « WhatsApp » étiquetées.
3. **Contexte de réservation dans le chat** (C1) : carte épinglée qui ouvre le détail, message de la demande en premier message, message système d'acceptation.
4. **Une seule action primaire par état** (B1) : chat en action secondaire dans la ligne personne, primaire unique en pied d'écran.
5. **Détail et chat poussés sans barre d'onglets** (B2) : plus de bulle qui recouvre le Suivi, plus de double barre en bas.
6. **« Démarrer le service » le jour J seulement, avec confirmation** (B6), et garde serveur à décider.
7. **En-tête de chat identique des deux côtés, sur le fond de page** (C2, C3, C4) : avatar, nom, sous-titre service et date, menu « ••• » pour bloquer et signaler.
8. **Un seul accent de marque dans les deux thèmes, bulles reçues neutres et pleines** (remise en question des couleurs, C10, C11).
9. **Itinéraire et distance réservés au prestataire, distance au format français** (B3) ; statut et créneau en tête du détail (B7).
10. **Finitions du composeur** (C6, C7, C8, C9) : majuscule automatique, emplacement fixe micro et envoi, micro discret avec aide au maintien, bouton « + » unique.

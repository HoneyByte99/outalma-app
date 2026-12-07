# Outalma sur Android : du compte développeur au test interne Google Play

Le test interne de Google Play est l'équivalent de TestFlight : jusqu'à 100 testeurs invités par e-mail installent l'app depuis le Play Store, quelques minutes après l'envoi d'un build, sans examen complet.

État de l'app au 2026-12-07 :

- Identifiant Android : `com.honeybyte.outalma_app` (définitif dès le premier envoi sur Play ; il diffère de l'identifiant iOS `com.honeybyte.outalmaApp`, ce qui ne pose pas de problème).
- Firebase Android déjà enregistré (`android/app/google-services.json`).
- Pas encore de clé de signature : sans `android/key.properties`, le build release est signé avec la clé de debug, que Play refuse.
- Permissions déclarées : localisation (premier plan seulement), caméra, micro, notifications.
- Connexion par téléphone (Firebase Phone Auth), Google Maps, notifications push (FCM), vérification d'identité (photos de pièce, visage).

## Étape 1 : créer le compte développeur (toi seul)

1. Choisir le type de compte :
   - **Organisation** si HoneyByte est une société immatriculée. Il faut un numéro **D-U-N-S** (gratuit, demandé sur le site de Dun & Bradstreet, compter de quelques jours à deux semaines), le nom légal et l'adresse exacts de la société, un site web. L'app apparaît sous le nom de la société.
   - **Personnel** sinon. Plus rapide, mais un compte personnel récent doit faire un **test fermé avec au moins 12 testeurs pendant 14 jours d'affilée** avant de pouvoir publier en production. Le test interne n'est pas concerné.
2. Aller sur play.google.com/console avec le compte Google qui possédera l'app (de préférence un compte dédié, pas un compte personnel du quotidien).
3. Payer les frais d'inscription uniques (25 USD par carte).
4. Vérifier son identité (pièce d'identité), son téléphone et son e-mail de contact. Google peut aussi demander de confirmer l'accès à un appareil Android via l'app Play Console.
5. Attendre la validation : de quelques heures à quelques jours.

## Étape 2 : la clé de signature (je peux la préparer)

1. Générer la clé d'envoi (upload key) : un fichier `.jks` hors du dépôt et `android/key.properties` (déjà ignoré par git) qui pointe dessus.
2. Faire échouer le build release s'il n'y a pas de clé, au lieu de signer en debug sans prévenir.
3. **Toi** : sauvegarder le `.jks` et ses mots de passe dans ton gestionnaire de mots de passe. Google garde la clé finale de l'app (Play App Signing, activé par défaut) ; si la clé d'envoi est perdue, on demande sa réinitialisation au support, ce qui prend quelques jours.

## Étape 3 : créer l'app dans la Play Console (toi, je fournis les textes)

1. « Créer une application » : nom Outalma, langue par défaut français (France), application, gratuite.
2. Accepter les déclarations (règles du programme, lois d'exportation américaines).

## Étape 4 : remplir « Configurer votre application »

Ces formulaires sont demandés avant la production ; une partie l'est dès le test interne. Je peux préparer toutes les réponses à partir du code.

- **Politique de confidentialité** : une URL publique. Le texte existe déjà (`docs/legal/privacy-policy.md`), il faut le publier sur le site Firebase Hosting.
- **Accès à l'application** : un compte de test (client et prestataire) pour l'équipe d'examen de Google, avec la marche à suivre pour le code SMS.
- **Annonces** : non.
- **Classification du contenu** : questionnaire IARC (place de marché de services, messagerie entre utilisateurs).
- **Public cible** : 18 ans et plus.
- **Sécurité des données** : localisation approximative et précise, nom, numéro de téléphone, photos, enregistrements audio (messages vocaux), messages, pièce d'identité et photo du visage (vérification prestataire), identifiants d'appareil (notifications). Données chiffrées en transit. Suppression du compte possible dans l'app, et Google exige aussi une **URL web** où demander la suppression : à ajouter sur le site.
- **Applications gouvernementales, fonctionnalités financières, santé** : non.
- **Fiche Play Store** : description courte (80 caractères), description complète (4000), icône 512 x 512, image de présentation 1024 x 500, au moins 2 captures d'écran de téléphone. Je peux produire les captures depuis l'émulateur Android.

## Étape 5 : relier Firebase et Google Maps à la clé (moi, après l'étape 3)

1. Relever dans la Play Console (Tester et publier, Intégrité de l'application) les empreintes SHA-1 et SHA-256 de la clé d'envoi et de la clé de signature de Google.
2. Les ajouter à l'app Android dans Firebase, puis récupérer le nouveau `google-services.json`. Sans elles, la connexion par SMS échoue sur les builds installés depuis Play.
3. Activer l'API Play Integrity dans Google Cloud (utilisée par Phone Auth).
4. Ajouter la SHA-1 de la clé Google à la restriction Android de la clé Google Maps, sinon la carte reste grise.

## Étape 6 : premier envoi en test interne (moi, puis toi pour les testeurs)

1. Vérifier l'app sur un émulateur Android (parcours client et prestataire, carte, SMS, notifications, caméra) et la version Android cible exigée par Play.
2. Construire le bundle : `flutter build appbundle --release` (fichier `.aab`).
3. Dans la Play Console : Tester et publier, Tests, Test interne, créer une version, déposer le `.aab`, notes de version.
4. **Toi** : créer la liste de testeurs (adresses e-mail Gmail ou un groupe Google), puis envoyer le lien d'inscription. Les testeurs acceptent l'invitation et installent l'app depuis le Play Store.

Le premier envoi peut demander quelques heures de traitement ; les suivants sont disponibles en quelques minutes.

## Ensuite

- Test fermé (obligatoire avec 12 testeurs pendant 14 jours si le compte est personnel), puis production avec examen de Google.
- App Check avec Play Integrity, déjà noté comme à faire dans `docs/release-readiness.md`.

## Qui fait quoi

| Toi seul | Moi |
|---|---|
| Créer et payer le compte, vérifier ton identité, D-U-N-S si organisation | Clé d'envoi, `key.properties`, build release qui refuse la clé de debug |
| Créer l'app dans la Play Console et accepter les déclarations | Réponses aux formulaires, textes de la fiche, captures d'écran |
| Sauvegarder la clé et ses mots de passe | Empreintes dans Firebase, Play Integrity, restriction Maps |
| Inviter les testeurs | Tests sur émulateur, bundle `.aab`, envoi en test interne |

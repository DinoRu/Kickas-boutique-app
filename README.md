# Kickas — application mobile (Flutter)

Application Android / iOS de la boutique Kickas. Elle utilise la même API que le site
(`/api/v1`, dépôt `gocab-225-backend`) et les mêmes chemins (`/boutique/...`), donc un lien du site
ou une notification ouvre le même écran.

## Lancer

```bash
flutter pub get
flutter run --dart-define-from-file=env/dev.json          # simulateur iOS (API sur localhost:8000)
flutter run --dart-define-from-file=env/dev.android.json  # émulateur Android (10.0.2.2:8000)
flutter test
flutter analyze
```

Production : copier `env/prod.example.json` en `env/prod.json` (URL HTTPS de l'API), puis
`flutter build appbundle --dart-define-from-file=env/prod.json` / `flutter build ipa ...`.
Aucun secret dans ces fichiers : tout ce qui est compilé est lisible dans l'application.

## Architecture

Organisation **par fonctionnalité**, en trois couches. Une couche ne dépend que de celle du dessous ;
le domaine ne dépend de rien (ni Flutter, ni Dio).

```
lib/
├─ main.dart, bootstrap.dart   démarrage (locale fr, observateur BLoC, injection)
├─ app/                        app.dart (BLoC globaux), router/ (go_router + garde), shell/ (onglets), theme/
├─ core/                       config/env, di/ (get_it), network/ (Dio, intercepteur JWT, erreurs),
│                              storage/ (jetons en stockage sécurisé), bloc/ (statuts, transformeurs), utils/
├─ shared/widgets/             widgets réutilisables (image réseau, états vide/erreur, stepper…)
└─ features/
   ├─ auth/        connexion, inscription, session (AuthBloc)
   ├─ catalogue/   accueil, recherche paginée, fiche produit
   ├─ cart/        panier (CartBloc global), validation de commande
   ├─ orders/      liste, suivi, paiement Mobile Money, réception, annulation
   ├─ messaging/   discussion avec le vendeur, non-lus
   └─ account/     profil, mon garage, statut du compte pro
```

Chaque fonctionnalité :

| Dossier | Contenu | Règle |
|---|---|---|
| `domain/entities` | classes métier immuables (`Equatable`) | aucun JSON, aucun import Flutter |
| `domain/repositories` | interfaces (`abstract interface class`) | seul contrat connu de la présentation |
| `data/datasources` | appels HTTP via `ApiClient` | seule couche qui connaît les routes |
| `data/models` | JSON → entités | seule couche qui connaît le JSON |
| `data/repositories` | implémentations (cache éventuel) | lèvent uniquement des `AppException` |
| `presentation/bloc` | BLoC / Cubit | appellent les dépôts, jamais Dio |
| `presentation/pages` | écrans | `BlocProvider(create: (_) => XBloc(sl()))` |

### State management : BLoC

- **Bloc** (événements) quand l'ordre ou la concurrence compte : `AuthBloc`, `CartBloc` (`sequential`),
  `ProductSearchBloc` (anti-rebond + `restartable` pour la saisie, `droppable` pour la page suivante),
  `OrdersListBloc`.
- **Cubit** pour les écrans simples : fiche produit, commande, discussion, compte.
- **Globaux** (fournis dans `app.dart`) : `AuthBloc`, `CartBloc`, `UnreadCubit`. Tout le reste vit
  le temps de son écran.
- Messages ponctuels (snackbar, ouverture du paiement) : champs `notice` / `payment` de l'état,
  consommés par un `BlocListener`.

### Réseau et session

- `AuthInterceptor` : ajoute le jeton, et sur un 401 lance **un seul** `/auth/refresh` à la fois
  puis rejoue la requête. Le refresh token change à chaque renouvellement : le nouveau est toujours enregistré.
- Échec du renouvellement → `SessionEvents.expired` → `AuthBloc` → retour à l'accueil en visiteur, avec un message
  « Se connecter ».
- Jetons dans le trousseau iOS / Keystore Android (`flutter_secure_storage`).
- Erreurs : l'API renvoie `{"detail": "…"}` ; le message est affiché tel quel.

### Visite sans compte

- Accueil, catalogue, recherche, pièces, vidéos, statuts, panier et réglages s'ouvrent sans compte
  (`Routes.guestAllowed`). Messages et Compte affichent une invitation à se connecter (`SignedInOnly`).
- Commander, acheter, écrire à l'équipe ou aimer une vidéo passe par `ensureSignedIn` / `pushSignedIn`
  (`features/auth/presentation/guest.dart`) : la connexion s'ouvre par-dessus l'écran, puis on y revient.
- Panier du visiteur : pièces et quantités sur le téléphone (`GuestCartStore`), prix et stock calculés par
  `POST /shop/cart/preview`. À la connexion il rejoint celui du compte (`/shop/cart/merge`) ; si le compte
  contenait déjà d'autres pièces, le client revoit le panier avant de commander.
- Le routeur ne se rafraîchit qu'à la fin du démarrage, pas à la connexion : un rafraîchissement recrée
  les pages empilées et leur `push` ne rend plus la main.

### Présentation et connexion

- **Premier lancement sans session** : présentation en 4 écrans (`/bienvenue`, `features/onboarding`) sur le
  fond sombre de la marque (lueur dont la teinte suit l'écran, trame de points, disque de frein en filigrane),
  barre de progression segmentée cliquable, bouton principal en bas dans la zone du pouce —
  pièces compatibles avec le véhicule, neuf/occasion et prix en FCFA, Mobile Money (Orange, MTN, Moov, Wave)
  ou espèces, livraison/retrait et demande de pièce sur WhatsApp. « Passer » mène au dernier écran ;
  « Déjà client ? Se connecter » est sur chaque écran. Vue une fois par téléphone
  (`OnboardingStore`, clé `onboarding_seen_v1`), aussi marquée vue dès qu'une session existe.
- « Commencer » ouvre la boutique sans compte. Un lien partagé ouvert avant est gardé (`?from=`).
- **Connexion et inscription par numéro + code** (`/login`, `/inscription` : même écran,
  `PhoneAuthPage` + `PhoneAuthCubit`), sans mot de passe. En-tête sur le fond de la présentation
  (`BrandBackdrop`), formulaire sur une feuille blanche, bouton principal en bas au-dessus du clavier,
  aide WhatsApp en haut à droite :
  1. numéro ivoirien à 10 chiffres (07 Orange, 05 MTN, 01 Moov, vérifié dans l'app et par l'API),
     code reçu par SMS ou WhatsApp ;
  2. code à 6 chiffres (remplissage auto iOS/Android, validation dès le 6e chiffre), renvoi après
     45 s, bascule SMS ↔ WhatsApp, aide WhatsApp au service client ;
  3. numéro inconnu → nom et profil (particulier, mécanicien, revendeur) puis création du compte
     client ; numéro connu (compte ou fiche client existante) → connexion directe.
- API : `POST /auth/otp/request`, `/auth/otp/verify`, `/auth/otp/signup`. Code valable 5 min,
  5 essais, 5 envois par heure et par numéro. **Tant qu'aucun fournisseur SMS n'est branché,
  l'API ne fonctionne qu'en `DEBUG` et renvoie le code** : l'app l'affiche dans un bandeau « Mode test ».
- Les illustrations sont dessinées avec des widgets (aucune image à télécharger) et ne suivent pas
  la taille de texte du téléphone ; sur petit écran, l'écran défile au lieu d'écraser l'illustration.

### Accueil

- En-tête (`HomeHeader`) : lieu de livraison et cloche en haut ; au défilement, seule la barre de
  recherche reste épinglée sous la barre d'état.
- Lieu de livraison (`features/location`, `LocationCubit` global) : position du téléphone (commune
  d'Abidjan la plus proche, sans service de géocodage), adresse du compte ou commune choisie ; gardé
  sur le téléphone (`shared_preferences`).
- Notifications (`features/notifications`) : boîte alimentée par le serveur à chaque notification push
  (`/shop/notifications`), pastille globale `NotificationBadgeCubit`.
- Catégories façon petites annonces (`CategoryStrip`) : deux rangées qui défilent ensemble, photo d'une
  pièce de la catégorie (`category_cards` des facettes).
- Marques : toutes, les mieux fournies d'abord (sans pièce : estompées) ; logo seul (logo de l'API, sinon logo intégré `assets/brands`, Bestune → logo FAW comme sur le site, sinon le nom) ; « Tout voir » ouvre le catalogue.
- Bannières, « Mon véhicule », commande en cours, pièces compatibles, puis flux infini des pièces en stock.
- Hauteurs des bannières, marques et cartes produit calculées selon la taille de police du téléphone.

### Vidéos (`features/videos`)

- Fil vertical (`VideoFeedPage`, `/boutique/videos` et `/boutique/videos/:id`, mêmes adresses que le site), ouvert depuis
  « En vidéo » sur l'accueil : toucher = pause, deux fois = j'aime, glisser = suivante
- L'API classe le fil : non vues d'abord, puis déjà vues ; `since` fige l'ordre d'une page à l'autre
- Trois lecteurs au plus en mémoire ; la vidéo suivante n'est préparée que si « Lecture des vidéos » l'autorise
- Vue comptée après 2 s à l'écran

### Statuts (`features/statuses`)

- Bulles en haut de l'accueil (`StatusStrip`), masquées s'il n'y en a aucune. Anneau orange : pas encore vu.
- Lecteur plein écran (`StatusViewerPage`, `/boutique/statuts/:id`, même adresse que le site) : photo 6 s, vidéo
  jusqu'à sa fin, toucher à droite/gauche pour changer, appui long pour la pause, glisser vers le bas pour fermer.
- `StatusesCubit` (global) : partagé par les bulles et le lecteur, envoie vues, clics et partages.
- Réglage « Lecture des vidéos » (`VideoAutoplayController`) : toujours, Wi-Fi seulement ou jamais.

### Catalogue (onglet)

Parcours en trois étapes, avec un fil d'étapes (`BrowseSteps`) qui permet de revenir en arrière :

1. `/boutique/catalogue` — toutes les marques, comme sur le site (logos ; sans pièce : estompées), raccourcis « Mon véhicule » (garage)
   et « Pièces universelles » (`?universel=1`).
2. `/boutique/catalogue/:marque` — tous les modèles de la marque, avec photo (sans pièce : « Bientôt disponible »).
3. `/boutique/catalogue/:marque/:modele` — photo du modèle (crédit Wikimedia affiché, licence CC),
   catégories du modèle (`GET /shop/models/{id}/categories`), filtres, recherche dans les pièces du
   modèle, grille infinie (`ProductSearchBloc`).

La recherche libre (`/boutique/recherche`) reste dans le même onglet.

### Recherche et filtres

- Barre de l'accueil : la zone texte ouvre la recherche ; le bouton orange ouvre le panneau de filtres
  (marque → modèle → année, pièces universelles, catégorie, état, en stock) qui affiche le nombre de
  pièces correspondantes, puis la liste filtrée.
- Écran de recherche, avant toute saisie : pas de liste du catalogue (data économisée). À la place :
  « Pièces pour ma … » (véhicule par défaut du garage), recherches récentes (gardées sur le téléphone,
  `RecentSearches`), catégories avec leur nombre de pièces, et « Vous ne trouvez pas ? » (WhatsApp avec
  message pré-rempli, ou messagerie).
- Pendant la saisie : suggestions (rechercher le texte, véhicule reconnu dans le texte, ex. « plaquette
  corolla » → « plaquette » pour Toyota Corolla, catégories, 5 pièces du serveur). Les résultats ne
  s'affichent qu'à la validation. Aucun résultat : proposition WhatsApp avec la pièce et le véhicule.
- `/boutique/recherche` s'ouvre en plein écran par-dessus l'onglet courant (le retour y ramène).
  Paramètres : `q`, `categorie`, `marque`, `modele`, `annee`, `etat`, `stock=1`, `universel=1`
  (`Routes.searchFor` / `Routes.queryFrom`). Bouton « Filtres » sur l'écran de résultats.

### Compte

- `/boutique/compte` : profil (photo modifiable), commandes, messages, notifications, informations
  personnelles, garage, adresses, mot de passe, service client (appel, WhatsApp : `SUPPORT_PHONE`),
  conditions et confidentialité (`SITE_URL/conditions`, `SITE_URL/confidentialite`), version.
- Sous-pages : `informations`, `garage`, `adresses`, `securite`, `supprimer` (mêmes chemins que le site).
- Suppression du compte (exigée par l'App Store et Google Play) : `POST /shop/profile/delete` avec le
  mot de passe. Identifiant, photo, garage, adresses, panier et notifications supprimés ; commandes et
  factures conservées ; refusée tant qu'une commande est en cours.
- Formulaires : `ActionCubit` (un envoi à la fois, message d'erreur du serveur affiché en tête).

### Fiche produit

- En-tête repliable (`ProductHeader`) : la photo passe sous la barre d'état, le nom de la pièce est posé
  en bas de la photo puis remonte dans la barre blanche au défilement. Photo plein écran avec zoom.
- La carte de la liste est passée en `extra` : prix et photo s'affichent avant la réponse réseau (animation Hero).
- Sections secondaires (avis, compatibilité avec le véhicule du garage, pièces similaires) chargées après la fiche ;
  en cas d'échec elles sont masquées sans bloquer l'achat.
- « Acheter maintenant » : `/boutique/produits/:id/acheter?qte=N` → `CheckoutPage(buyNow: …)` → `POST /shop/buy-now`.
  La commande ne contient que cette pièce ; le panier n'est pas modifié.
- `SITE_URL` (env) sert aux liens de partage.

### Ajouter une fonctionnalité

1. `features/<nom>/domain` : entités + interface du dépôt.
2. `features/<nom>/data` : source de données, mappers, implémentation.
3. Une ligne `_feature<NomRepository, NomRemoteDataSource>(...)` dans `core/di/injection.dart`.
4. `presentation` : BLoC/Cubit + écrans, puis la route dans `app/router/app_router.dart` (chemin du site).
5. Tests du BLoC avec `bloc_test` + `mocktail` (voir `test/features`).

## Prochaines étapes

- Notifications push FCM (`POST /devices`, routes déjà prêtes côté API, voir `docs/mobile.md` du backend).
- Demande de compte pro dans l'application (carte, photos du local, pièce d'identité).
- Photos dans la discussion, scanner de carte grise / VIN, adresses et véhicules modifiables.
- Cache hors ligne (catalogue, panier), flavors natifs dev/prod, CI.

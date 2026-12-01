# Cantine

Application Flutter unique pour les trois rôles de la cantine. Après
connexion, l'écran dépend du rôle du compte :

- `MEAL_MANAGER` / `ADMIN` → l'espace Meal Manager (dashboard, repas,
  petit-déjeuner, avocat, employés, rapports).
- `EMPLOYEE` → l'accueil Employé (repas du jour, ses commandes).

## État du projet

`flutter analyze`, `dart format --set-exit-if-changed` et `flutter test`
passent tous les trois sans rien à signaler. Au-delà de l'analyse statique,
`integration_test/app_test.dart` fait tourner l'app pour de vrai (iOS
Simulator) contre un backend réellement démarré : connexion Employee et
Meal Manager, navigation dans les onglets Budget et Avocat, erreur
d'identifiants invalides. C'est ce test qui a permis de détecter — et
corriger — un dépassement de layout sur les tuiles du dashboard, un
anti-pattern `ListTile` dans un `Container` décoré (voir `CardContainer`),
et un `IndexedStack` qui construisait tous les onglets (et donc lançait tous
leurs appels réseau) dès l'ouverture de l'écran — remplacé par
`LazyIndexedStack`, qui ne construit un onglet qu'à la première visite.
Aucun de ces trois défauts n'était visible à l'analyse statique seule.

### Première installation

```bash
cd mobile-meal-manager

# Génère android/, ios/, etc. sans toucher à lib/ ni pubspec.yaml
# (flutter create ne réécrit jamais un fichier déjà présent, sauf --overwrite).
flutter create . --platforms=android,ios --org com.cantine --project-name meal_manager

flutter pub get
flutter analyze   # à corriger avant de lancer l'app
```

Si `flutter pub get` bloque sur un conflit de version pour `intl` (imposée par
`flutter_localizations` selon votre version de Flutter), lancez
`flutter pub add intl` : il recalcule automatiquement la contrainte exacte
attendue par votre SDK.

Ajoutez ensuite `web`, `macos`, `windows` ou `linux` à `--platforms` si besoin.

## Lancer l'app

L'API tourne par défaut sur `http://localhost:8000` (voir `backend/`). Selon
la cible :

```bash
# Émulateur Android (10.0.2.2 est l'alias vers l'hôte, déjà la valeur par défaut)
flutter run

# Simulateur iOS ou Chrome (localhost fonctionne directement)
flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1

# Appareil physique sur le même réseau
flutter run --dart-define=API_BASE_URL=http://<IP_DE_VOTRE_MACHINE>:8000/api/v1
```

### Comptes de test

Le script `backend/app/seed.py` crée un compte par rôle :

- Meal Manager — **email** : `manager@example.com` · **mot de passe** : `Manager123!`
- Employé — **email** : `employee@example.com` · **mot de passe** : `Employee123!`

Le compte Employé de test (`User`) a été aligné par email sur la fiche
employé EMP-001 / Latisha Mvano (`Employee`) via `PATCH /employees/1`
(`email: employee@example.com`) — ces deux entités ne sont pas reliées par
clé étrangère dans le schéma (voir plus bas), et sans cet alignement
`/me/budget-status` n'a aucune fiche à retrouver pour ce compte. Si vous
reseedez la base depuis zéro, refaites ce `PATCH` (ou mettez à jour
`SEED_EMPLOYEES` dans `seed.py`) pour que la fiche Employé de test reste
utilisable depuis l'app.

### Tests

```bash
flutter test                                            # unitaire / widget
flutter test integration_test/app_test.dart -d <device> \
  --dart-define=API_BASE_URL=http://localhost:8000/api/v1 # contre un vrai backend
```

Le test d'intégration a besoin d'un backend démarré et accessible, et d'un
device/simulateur Flutter peut cibler (`flutter devices`).

## Espace Meal Manager

- **Dashboard** (« Aujourd'hui ») : employés, petits-déjeuners/avocats
  commandés aujourd'hui, déjeuners déjà servis, commandes à confirmer,
  consommations du jour. Composé côté client à partir de `/employees`,
  `/orders` et `/reports/daily` — `/reports/dashboard` est réservé à l'ADMIN
  côté API.
- **Rapports** (2ᵉ sous-onglet du Dashboard, avec sélecteur de date) : le
  suivi quotidien (employés ayant / n'ayant pas consommé, repas distribués,
  montant total) et les rapports opérationnels (commandes, avocats demandés,
  consommation par repas et par produit) — via `/reports/daily`, `/orders`
  et `/employees`. Les rapports mensuels et de déduction (`/reports/monthly`,
  `/reports/deductions`), plus administratifs, restent volontairement hors
  de cette app.
- **Repas** : créer / modifier / publier un menu du midi (`DailyMeal`),
  composer les produits qui le constituent, et activer/désactiver la
  disponibilité des produits.
- **Petit-déjeuner** : commandes du jour (confirmer, marquer distribué),
  et répartition par produit des consommations déjà enregistrées, avec un
  formulaire pour en enregistrer de nouvelles.
- **Avocat** : mêmes actions sur les commandes (confirmer, marquer
  distribué), employés ayant commandé, quantité nécessaire, commandes
  annulées.
- **Employés** : recherche et fiche en lecture seule (statut, coordonnées,
  consommation du jour, commandes récentes) — pas de création ni de
  suppression, ça reste une responsabilité de l'Admin. Une action
  « Identifier » (icône empreinte) permet de retrouver un employé au
  comptoir sans connaître son nom.
- **Enregistrement de consommation** : accessible depuis le Petit-déjeuner et
  depuis la fiche employé, avec deux façons d'identifier la personne —
  scanner une empreinte (`POST /identifications`, le lecteur « tape » le
  code dans le champ comme le font la plupart des lecteurs USB) ou, en
  secours si le lecteur est indisponible, une recherche manuelle.

## Espace Employé

Navigation par 5 onglets ; deux d'entre eux (Commandes, Finances) sont
eux-mêmes des `TabBar` à deux sous-onglets, même principe que « Repas » côté
Meal Manager (Menus / Produits) — pensé pour que l'ajout de fonctionnalités
n'allonge pas indéfiniment la barre de navigation.

- **Accueil** : en haut, deux icônes — **Notifications** et **Mon profil**
  (la déconnexion se trouve désormais dans le profil). Salutation (prénom
  déduit de l'email, `UserResponse` n'en
  porte pas d'autre), et un aperçu — en lecture seule, chaque tuile renvoie
  vers l'écran dédié pour agir : repas du midi du jour, statut de la
  commande de petit-déjeuner et d'avocat, restant de budget.
- **Repas** : le menu du midi publié par le Meal Manager, produits groupés
  par catégorie avec leur prix — l'employé ne crée ni ne modifie rien ici.
- **Commandes** (Petit-déjeuner / Avocat, même écran générique
  `EmployeeOrderTab` paramétré par type) : produits disponibles avec leur
  prix, commander (choix des produits + quantité, avec un montant estimé —
  l'`Order` ne stocke qu'une quantité et une note libres, donc ce montant
  est une estimation côté client, pas une donnée persistée), modifier ou
  annuler tant que la commande est `PENDING`, historique. Une fois
  confirmée, l'annulation redevient impossible (règle déjà appliquée par
  l'API : `PENDING → CONFIRMED → COMPLETED`, jamais `CONFIRMED →
  CANCELLED`).
- **Finances** :
  - *Budget* : utilisé / plafond / restant pour petit-déjeuner, déjeuner et
    avocat, plus le plafond global si l'entreprise en définit un, avec une
    alerte à partir de 80 % d'un plafond (`GET /me/budget-status`).
  - *Déductions* : répartition du mois par ligne budgétaire et montant
    prévu pour la déduction salariale (`GET /me/debt/monthly`), plus la
    consommation du jour même (`GET /me/debt/daily`). Navigable mois par
    mois (`MonthNavigator`) — l'API ne renvoie que des totaux déjà arrêtés
    par mois, donc parcourir les mois tient lieu d'historique des
    déductions, sans endpoint dédié supplémentaire.
- **Profil** (depuis l'accueil) : matricule, département, téléphone, email
  issus de la fiche employé (`GET /me/employee`, nouvelle route), et les
  données du compte de connexion (email, rôle, statut). Déconnexion avec
  confirmation. *Modifier le mot de passe* apparaît mais reste désactivé :
  l'API n'expose pas encore de changement de mot de passe. Pas de
  préférences ni de paramètres réels pour l'instant — rien n'est inventé.
- **Notifications** (depuis l'accueil) : **ce n'est pas encore un système
  de notifications.** C'est un fil d'activité calculé à la volée depuis les
  endpoints existants — menu du jour publié, commandes confirmées ou
  annulées, commande en attente de confirmation, plafond dépassé ou
  presque atteint (80 %), montant de déduction prévu. Rien n'est persisté,
  rien n'est poussé, et il n'y a pas d'état lu / non lu. Les vraies
  notifications (à l'événement, push, rappels) demandent un chantier backend
  distinct, que vous avez classé « plus tard ».
- **Historique** : commandes, repas publiés et montants consommés
  jour par jour, filtrables sur Aujourd'hui / Cette semaine / Ce mois /
  Mois précédent. `/orders` n'a pas de filtre par plage de dates : la liste
  est récupérée en un lot puis filtrée côté client par date ;
  `/daily-meals` et `/me/debt/daily` acceptent directement
  `date_from`/`date_to`.

## Écart connu avec le backend

La suppression d'un repas (`DELETE /daily-meals/{id}`) est réservée à
l'ADMIN côté API (`require_admin`), alors que la demande initiale prévoyait
que le Meal Manager puisse « supprimer un repas avant publication ». L'app
respecte donc la règle réelle du backend : le bouton Supprimer n'apparaît
que pour un compte ADMIN. Si le Meal Manager doit réellement pouvoir
supprimer ses brouillons, il faut élargir `require_admin` à
`require_meal_manager` sur cette route côté backend.

De même, seul le prix et la création de produits restent réservés à l'ADMIN
(`ProductUpdateRequest` / `POST /products`) : le Meal Manager ne peut agir
que sur la disponibilité (`PATCH /products/{id}/availability`), ce que l'app
propose dans l'onglet Produits.

À l'inverse, le backend autorise en réalité le Meal Manager à créer,
modifier et désactiver des employés (`POST/PATCH /employees`, tout le
routeur `employees.py` n'est protégé que par `require_meal_manager`, sans
restriction ADMIN sur une route en particulier). L'app ne propose
volontairement aucun de ces écrans, conformément à la consigne « ça reste
une responsabilité de l'Admin » — mais sachez que rien ne l'empêche
techniquement côté API si vous changez d'avis plus tard.

Enfin, une fiche employé (table `employees`, utilisée pour les empreintes et
les consommations) n'est reliée par aucune clé étrangère au compte de
connexion qui passe les commandes (table `users`) : ce sont deux identités
distinctes dans ce schéma. L'onglet Employés rapproche les deux au mieux par
égalité d'email (`GET /users?search=`) pour afficher les « commandes
récentes » ; si l'email diffère ou est absent, l'app l'indique plutôt que de
deviner.

Le « suivi quotidien » compare les employés ayant consommé (`employee_count`
du rapport journalier) au nombre d'employés **actifs** (`GET /employees`),
faute de mieux : le déjeuner n'a pas de mécanique de pré-commande côté
backend (contrairement au petit-déjeuner et à l'avocat), donc il n'existe
aucun effectif « attendu » à comparer plus précisément. C'est une
approximation raisonnable, pas un chiffre garanti exact.

### Débloqué : routes self-service `/me/*` (nouvelles, backend)

« Montant consommé », « Budget restant », « Dette actuelle » et « Déduction
prévue » étaient irréalisables tels quels côté API : `/budgets/*` et
`/debts/*` sont réservés au Meal Manager (`require_meal_manager` sur tout le
routeur) et s'interrogent par `employee_id`, alors que l'app est connectée
en tant que `User` — et les deux ne sont reliés par aucune clé étrangère
(voir plus haut).

Plutôt qu'inventer des montants, j'ai ajouté trois routes self-service
minimales et additives, `backend/app/api/v1/me.py` — même patron pour les
trois : ouvertes à `require_employee` (tous les rôles), résolvent l'employé
du compte connecté par égalité d'email (`Employee.email ==
current_user.email`), puis appellent exactement la même logique que leur
équivalent Meal Manager. Un compte sans fiche employé correspondante reçoit
un 404 explicite plutôt qu'un résultat vide ou inventé. Rien d'existant n'a
changé : `/budgets/*` et `/debts/*` gardent leurs permissions et leur
comportement réservés au Meal Manager, à l'identique.

- `GET /me/budget-status` ← `budget_service.get_status` (idem `/budgets/status`)
- `GET /me/debt/monthly` ← `debt_service.monthly_debt` (idem `/debts/monthly`)
- `GET /me/debt/daily` ← `debt_service.daily_debt` (idem `/debts/daily`)
- `GET /me/employee` ← fiche employé du compte (matricule, département, coordonnées)

C'est un correctif ciblé (égalité d'email), pas une vraie solution : si deux
comptes partagent un email, ou si l'email d'un employé change sans que son
compte de connexion suive, la résolution casse silencieusement. Un vrai lien
`employee_id` sur `User` réglerait ça pour de bon — et profiterait aussi à
l'onglet Employés du Meal Manager (ses « commandes récentes », voir plus
haut) — mais c'est une migration de schéma, plus structurante, que je n'ai
pas faite sans que vous me le demandiez explicitement.

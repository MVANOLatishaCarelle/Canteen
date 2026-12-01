# Cantine — Console Admin

Application web React (Vite + TypeScript + Tailwind v4) réservée aux comptes **ADMIN**. Les employés et Meal Managers utiliseront l'app mobile Flutter (à venir).

## Lancer en développement

Le backend FastAPI doit tourner sur `http://localhost:8000` (CORS déjà configuré pour `http://localhost:5173`).

```bash
cd "backend" && ./.venv/bin/uvicorn app.main:app --reload
```

Puis, dans un second terminal :

```bash
cd "admin-web"
npm install   # première fois seulement
npm run dev
```

→ http://localhost:5173/connexion

Comptes de démo (créés par `backend/app/seed.py`) :

| Email | Mot de passe | Rôle |
|---|---|---|
| `admin@example.com` | `Admin123!` | ADMIN — seul rôle admis ici |

## Structure

```
src/
  api/          Client HTTP (axios) + fonctions par ressource (auth, users, dashboard)
  context/      AuthContext (session), ToastContext (notifications)
  components/
    ui/         Primitives (Button, Card, Modal, StatCard, ConfirmDialog, …)
    layout/     Sidebar, Topbar, AdminLayout
    charts/     Tooltip Recharts personnalisé
    users/      Formulaire de création/édition d'un compte
  pages/        LoginPage, DashboardPage, UsersPage
  lib/          Formatage (montants, dates), libellés de rôles, couleurs des graphiques
```

## Variables d'environnement

`.env` :
```
VITE_API_URL=http://localhost:8000/api/v1
```

## Ce qui est branché pour l'instant

- **Dashboard** : effectifs, repas/consommations/commandes du jour, dettes du mois, tendance mensuelle et répartition par catégorie (`GET /api/v1/reports/dashboard`, ADMIN uniquement).
- **Utilisateurs** : créer / modifier (email, rôle) / consulter / activer / désactiver / rechercher / filtrer, pour les trois rôles (onglets Employés, Meal Managers, Administrateurs).

Les entrées de menu "Produits", "Repas du jour", "Commandes", "Budgets", "Dettes" et "Rapports" apparaissent dans la barre latérale comme aperçu de la suite, marquées "Bientôt" — l'API les expose déjà, l'interface reste à construire.

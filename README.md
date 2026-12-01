<div align="center">

# 📚 Yalla Nakraw

### Étudie mieux, ensemble : chronomètre, défis, salles de révision et progression

![.NET](https://img.shields.io/badge/.NET-8-512BD4?logo=dotnet&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)
![SignalR](https://img.shields.io/badge/SignalR-temps%20réel-0078D4)
![Flutter](https://img.shields.io/badge/Flutter-Mobile-02569B?logo=flutter&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-ready-2496ED?logo=docker&logoColor=white)

</div>

---

## 📌 Présentation

**Yalla Nakraw** (« allez, on révise ») est une application mobile qui aide les étudiants à rester réguliers dans leurs révisions. On lance un chronomètre sur une matière, on suit sa progression, on gagne de l'XP et des badges, et on se motive entre amis grâce aux défis, aux classements et aux salles de révision en direct.

Le projet se compose d'une **API REST .NET 8** (PostgreSQL, JWT, SignalR) et d'une **application Flutter**.

## ✨ Fonctionnalités

| | Fonctionnalité | Description |
| :---: | :--- | :--- |
| ⏱️ | **Sessions de révision** | Démarrer, mettre en pause, reprendre et arrêter un chronomètre par matière |
| 📘 | **Matières** | Créer et gérer ses propres matières |
| 📊 | **Statistiques** | Tableau de bord, temps par matière, historique et export des données |
| 🏆 | **Gamification** | XP, niveaux, badges à débloquer, séries de jours consécutifs (10 min/jour minimum) |
| 🥇 | **Classement** | Leaderboard hebdomadaire |
| 🎯 | **Défis** | Créer un défi, le rejoindre (par identifiant ou code) et suivre le classement |
| 👥 | **Amis** | Recherche, invitations, fil d'activité et réactions aux sessions |
| 🏠 | **Salles d'étude** | Salles avec code d'invitation et chat en temps réel (SignalR) |
| 🗓️ | **Planificateur** | Planifier ses sessions et suivre leur statut |
| 🔔 | **Notifications** | Notifications locales sur le téléphone |
| 👤 | **Profil** | Inscription, connexion sécurisée, modification et suppression du compte |

## 🏗️ Architecture

```text
┌─────────────────────┐   HTTPS / REST (JWT)    ┌──────────────────────────┐
│  Application Flutter│ ──────────────────────► │  API ASP.NET Core 8      │
│  (Android / Web)    │ ◄────────────────────── │  Controllers + Services  │
└─────────────────────┘   SignalR /hubs/studyroom└────────────┬─────────────┘
                                                              │ EF Core (Npgsql)
                                                              ▼
                                                    ┌──────────────────┐
                                                    │  PostgreSQL 16   │
                                                    └──────────────────┘
```

## 🗂️ Organisation du projet

```text
yalla-nakraw/
├── backend/
│   └── StudyApp.Api/
│       ├── Controllers/     Auth, Sessions, Subjects, Statistics, Challenges,
│       │                    Friends, Rooms, Planner, Users, Gamification
│       ├── Models/          Entités (User, StudySession, Challenge, Achievement...)
│       ├── Dtos/            Objets d'échange avec le mobile
│       ├── Services/        TokenService (JWT), GamificationService (XP, badges)
│       ├── Hubs/            StudyRoomHub (chat temps réel)
│       ├── Data/            AppDbContext
│       └── Migrations/      Migrations EF Core
├── mobile/                  Application Flutter
│   └── lib/
│       ├── screens/         Écrans (timer, stats, défis, amis, salles, planner...)
│       └── services/        api.dart, signalr_service.dart, notifications.dart
├── tests/StudyApp.Tests/    Tests unitaires xUnit
├── deploy/                  Compose de déploiement
├── docker-compose.yml       API + PostgreSQL pour le développement
└── .github/workflows/       CI GitHub Actions
```

## 🚀 Démarrage rapide

### Prérequis

- [.NET SDK 8](https://dotnet.microsoft.com/download)
- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- PostgreSQL 16 **ou** Docker

### 1. Base de données

Avec Docker (le plus simple) :

```bash
docker compose up -d db
```

### 2. API

```bash
cd backend/StudyApp.Api
dotnet tool install --global dotnet-ef     # une seule fois
dotnet ef database update                  # crée les tables
dotnet run
```

L'API écoute sur **http://localhost:5147** et la documentation interactive **Swagger** est disponible en mode Development sur `/swagger`.

### 3. Application mobile

```bash
cd mobile
flutter pub get
flutter run
```

L'adresse de l'API est définie dans `mobile/lib/services/api.dart` :

- émulateur Android : `http://10.0.2.2:5147`
- Web / Windows : `http://localhost:5147`
- téléphone réel : remplacer par l'IP de votre PC sur le réseau local

### 4. Tout lancer avec Docker (API + base)

```bash
docker compose up --build
```

## 🧪 Tests et intégration continue

```bash
dotnet test StudyApp.sln
cd mobile && flutter analyze
```

Le workflow GitHub Actions compile le backend, exécute les tests xUnit et analyse le code Flutter à chaque push et pull request.

## 🛠️ Dépannage

| Problème | Piste |
| :--- | :--- |
| `relation ... does not exist` | Appliquer les migrations : `dotnet ef database update` |
| Le mobile n'atteint pas l'API | Vérifier l'URL dans `api.dart` (10.0.2.2 pour l'émulateur, IP du PC pour un vrai téléphone) |
| Erreur 401 | Se reconnecter : le token JWT a expiré (24 h) |
| Chat des salles déconnecté | Vérifier que l'API tourne et que le token est bien transmis au hub `/hubs/studyroom` |

## 🔐 Sécurité

La clé JWT et les mots de passe de base présents dans les fichiers de configuration sont **uniquement des valeurs de développement**. En production, les définir par variables d'environnement (`Jwt__Key`, `ConnectionStrings__Default`) et ne jamais les versionner.

## 🗺️ Pistes d'amélioration

- [ ] Notifications push
- [ ] Mode sombre
- [ ] Rappels de révision automatiques
- [ ] Objectifs hebdomadaires personnalisés
- [ ] Déploiement de l'API en ligne

---

<div align="center">

*Yalla Nakraw, parce qu'on révise mieux ensemble.* 💪

</div>

# Voxora

**See Your Voice. Shape Your Sound.**

Voxora is a voice training and visualization app built with Flutter and Serverpod.

## Live Links

| Deployment | Link |
|---|---|
| Serverpod Cloud: dark navy UI with blue-purple gradients | https://voxora-roshani.serverpod.space/ |
| Web app: pastel scrapbook UI in lavender and pink | https://voxora-17fac.web.app |

> **Current status:** this is a frontend prototype with a Serverpod backend. The app is not yet connected to the backend API. In the dark UI, voice input is simulated and progress figures are sample data.

## Pastel Scrapbook UI

Live at https://voxora-17fac.web.app. It has a dotted paper background, cards with zigzag edges and tape strips, rounded and handwritten-style fonts, and a bottom navigation bar. Home, Studio and Learn are lavender; Play is cream and pink.

| Screen | What you see |
|---|---|
| **Home** | Greeting, "Surprise me!" button, shortcut cards, voice tip and progress |
| **Echo Studio** | Painting canvas with pitch readout, Dots, Ribbon and Sparkle brushes, colours and brush size |
| **Learn Mode** | Match the Pitch, Steady Tone and Breath Control exercises with progress |
| **Play** | Voice Painting, Pitch Training and Steady Breath games |

## Features (dark UI)

| Section | What it does |
|---|---|
| **Home** | Pitch, volume, stability, sessions, minutes, streak, learning progress and recent sessions (sample data) |
| **Studio** | Voice painting with Wave, Glow and Pulse brushes, four colours and live meters (demo audio) |
| **Learn** | Steady Note, Pitch Glide and Wave Pattern practice (demo voice) |
| **Play** | Breath Hold game with timer and score (demo timer) |
| **Analyze** | Free Talk, Presentation and Interview modes (microphone not connected yet) |

The backend provides email and anonymous sign-in setup, JWT token refresh, a greeting endpoint, database migrations, cloud storage setup and web routes that serve the Flutter app.

## Tech Stack

- **Frontend:** Flutter and Dart
- **Backend:** Serverpod 4.2.0, Dart ^3.12.2
- **Tooling:** Docker Compose, Serverpod Cloud, GitHub

## Project Structure

```
voxora/
├── .github/workflows/    # Analyze, format, test and deploy workflows
├── voxora_client/        # Generated Serverpod client
├── voxora_flutter/       # Flutter app
│   ├── assets/
│   ├── lib/voxora/       # Theme, app shell and screens
│   └── test/
├── voxora_server/        # Serverpod backend
│   ├── bin/main.dart     # Entry point
│   ├── config/           # Environment configuration
│   ├── lib/server.dart   # Server setup and routes
│   ├── lib/src/          # auth, greetings, web, generated
│   ├── migrations/       # Database migrations
│   ├── test/integration/
│   ├── web/              # Static pages and the built Flutter app
│   ├── docker-compose.yaml
│   └── Dockerfile
└── pubspec.yaml
```

## Backend Folder Structure

The backend code is in two folders: `voxora_engine` (audio logic) and `voxora/voxora_server` (Serverpod server).

### Voxora Engine

```
voxora_engine/
├── lib/
│   ├── dtw.dart              # Dynamic time warping
│   ├── pitch_tracker.dart    # Pitch tracking
│   └── voxora_engine.dart
├── test/
│   ├── dtw_test.dart
│   ├── pitch_tracker_test.dart
│   └── voxora_engine_test.dart
├── analysis_options.yaml
├── CHANGELOG.md
├── pubspec.yaml
└── README.md
```

### Voxora Server

```
voxora_server/
├── bin/
│   └── main.dart
├── config/
│   ├── development.yaml
│   ├── generator.yaml
│   ├── production.yaml
│   ├── staging.yaml
│   └── test.yaml
├── lib/
│   ├── server.dart
│   └── src/
│       ├── auth/
│       │   ├── email_idp_endpoint.dart
│       │   └── jwt_refresh_endpoint.dart
│       ├── generated/
│       ├── greetings/
│       │   ├── greeting.spy.yaml
│       │   └── greeting_endpoint.dart
│       ├── web/
│       │   ├── routes/
│       │   │   ├── app_config_route.dart
│       │   │   └── root.dart
│       │   └── widgets/
│       │       └── built_with_serverpod_page.dart
│       ├── cache_busting.dart
│       └── practice_attempt.spy.yaml
├── migrations/
├── test/integration/
├── web/
│   ├── pages/
│   ├── static/
│   └── templates/
├── docker-compose.yaml
├── Dockerfile
├── dart_test.yaml
└── pubspec.yaml
```

## Getting Started

You need the Flutter SDK (with Dart 3.12.2 or later), Git, and Docker Desktop for the local database.

```bash
git clone https://github.com/roshani553/VoiceTrail.git
cd VoiceTrail/voxora
dart pub get
```

If the app code is on the `frontend` branch, run `git checkout frontend` after cloning.

### Run the app

```bash
cd voxora_flutter
flutter run -d chrome
```

### Run the backend

From the `voxora` folder:

```bash
cd voxora_server
docker compose up -d
dart run bin/main.dart --apply-migrations
```

Stop the server with `Ctrl + C`, then run `docker compose down`.

### Test the backend

```bash
dart test
```

## Deployment (Serverpod Cloud)

`voxora_server/.gitignore` contains a `web/app` line. **Remove it before deploying**, otherwise the built app is not uploaded.

From the `voxora` folder:

```bash
cd voxora_flutter
flutter build web --base-href / --no-web-resources-cdn -o ../voxora_server/web/app
cd ..
scloud deploy --project voxora-roshani
```

After deploying, add the `web/app` line back so build files are not committed. You need access to the Serverpod Cloud project to deploy.

## Troubleshooting

| Problem | What to check |
|---|---|
| White screen after deploy | Build with `--base-href /` and make sure `web/app` was not ignored |
| Database connection error | Docker Desktop is running and the config is correct |
| Missing dependencies | Run `dart pub get` from the `voxora` folder |

## Development Guidelines

- Do not edit generated Serverpod files by hand.
- Make database schema changes through migrations.
- Keep passwords and API keys out of GitHub.

## Design (dark UI)

Dark navy theme with blue-to-purple gradients and cyan accents. The Play screen uses a cream and pink card.

## Roadmap

- [x] Frontend screens and navigation
- [x] Deployed to Serverpod Cloud
- [ ] Microphone input in the dark UI
- [ ] ML audio analysis and speech scores
- [ ] Connect frontend to backend
- [ ] Save progress and artwork

## Team

| Role | Responsibility |
|---|---|
| Frontend | Flutter UI |
| Backend | Serverpod server and database |
| ML and Audio | Pitch and volume analysis |

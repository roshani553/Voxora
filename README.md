# 🎙️ Voxora

**See Your Voice. Shape Your Sound.**

Voxora is a voice training and visualization app built with Flutter and Serverpod. Sing, hum or speak, and watch your voice become digital art.

> **Project status:** Early prototype. The Studio uses real microphone input, but live device testing is still pending. The voice games are in development, and several screens still show demo or sample data.

## ✨ Features

| Section | What it does | Status |
|---|---|---|
| 🎨 **Studio** | Paint with your voice using real-time pitch and volume | 🟡 Built, live testing pending |
| 🎮 **Play** | Voice-controlled games: Voice Bird and Magic Voice | 🚧 In development |
| 📚 **Learn** | Steady Note, Pitch Glide and Wave Pattern practice | 🧪 Demo voice |
| 📊 **Analyze** | Free Talk, Presentation and Interview modes with a recording screen | 🧪 Microphone not connected |
| 🏠 **Home** | Pitch, volume, stability, streak, progress and recent sessions | 🧪 Sample data |

## 🎨 Voice Painting Studio

Turn live microphone input into artwork.

- **Brushes:** Wave, Glow and Pulse
- **Colours:** Custom colour selection
- **Live analysis:** Pitch, volume and voice steadiness
- **Canvas:** Clear and start again at any time

### How the audio engine works

```mermaid
flowchart LR
    A[Microphone] --> B[Mono PCM audio]
    B --> C{Valid voice?}
    C -- No --> D[Ignore frame]
    C -- Yes --> E[Pitch F0 and RMS volume]
    E --> F[Smoothing and steadiness]
    F --> G[Canvas drawing]
```

- Detects the fundamental frequency (F0) and smooths pitch tracking
- Measures volume using RMS
- Calculates voice steadiness
- Ignores silence, background noise and unclear frames
- Releases the microphone when recording stops

## 🎮 Voice Games (in development)

Both games are designed to reuse the Studio's pitch detection engine, with pitch calibration and silence detection. Gameplay with a live microphone has not been verified yet.

### 🐦 Voice Bird: Fly with Your Voice

Guide a bird through obstacles using your pitch.

- **High pitch** moves the bird up
- **Low pitch** moves the bird down
- Score a point for each obstacle you pass
- Restart after game over

### ✨ Magic Voice: Cast Spells with Your Voice

Hit targets by matching their pitch category.

| Your pitch | Spell |
|---|---|
| Low | 🔵 Blue |
| Medium | 🟣 Purple |
| High | 🟡 Golden |

Each successful hit earns points.

## 🛠️ Tech Stack

- **Frontend:** Flutter and Dart
- **Backend:** Serverpod (not yet connected to the frontend)

## 🚀 Getting Started

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) and a microphone.

```bash
cd voxora/voxora_flutter
flutter pub get
flutter run -d chrome
```

Allow microphone access when your browser asks.

## 🧪 Testing

```bash
cd voxora/voxora_flutter
flutter analyze
flutter test
```

| Check | Result |
|---|---|
| Audio engine tests | ✅ 23 passed |
| Flutter analysis | ✅ No errors (3 deprecation notices) |
| Live microphone and device testing | ⏳ Pending |

The audio engine has been tested for pitch changes, silence detection, background-noise rejection, resumed speech and volume response.

## 📁 Project Structure

```
voxora/
├── .github/workflows/   # Analyze, format, test and deploy workflows
├── voxora_client/       # Generated Serverpod client
├── voxora_flutter/      # Flutter app
│   ├── assets/
│   ├── lib/
│   │   └── voxora/      # Theme, app shell and screens
│   ├── test/
│   └── android/ ios/ web/ windows/ macos/ linux/
├── voxora_server/       # Serverpod backend
│   ├── bin/
│   ├── config/
│   ├── lib/
│   ├── migrations/
│   ├── test/
│   └── docker-compose.yaml
└── pubspec.yaml
```

## 🎨 Design

A dark navy theme with blue-to-purple gradients and cyan accents. The Play screen uses a cream and pink card.

## 🗺️ Roadmap

- [x] Frontend screens and navigation
- [x] Microphone input and pitch/volume analysis in Studio
- [ ] Live microphone and device testing
- [ ] Voice Bird and Magic Voice
- [ ] Real voice input for Learn and Analyze
- [ ] ML audio analysis and speech scores
- [ ] Connect frontend to backend
- [ ] Save progress and artwork

## 👥 Team

| Role | Responsibility |
|---|---|
| Frontend | Flutter UI |
| Backend | Serverpod server and database |
| ML and Audio | Pitch and volume analysis |

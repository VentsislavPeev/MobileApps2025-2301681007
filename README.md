# EcoEcho — Ambient Soundscape Mixer

A Flutter app for creating and playing personalised ambient soundscapes. Layer rain, ocean waves, birdsong, and café noise into custom mixes, then activate **Deep Focus Mode** by simply placing your phone face-down.

---

## Features

### Soundscape Mixer
- Combine any of the built-in ambient sounds into a custom mix
- Set individual volumes per track (0 – 100 %)
- Live preview while building — hear changes in real time
- Save mixes locally; they persist across sessions

### Built-in Presets
| Preset | Sounds |
|---|---|
| Rainy Café | Rain 70 % · Café 50 % |
| Seaside Morning | Waves 80 % · Birds 40 % |
| Forest Retreat | Birds 70 % · Rain 30 % |
| Cozy Study | Café 70 % · Rain 40 % · Birds 20 % |

Tap a preset to play it, or long-press to open it in the Mixer and customise it.

### Deep Focus Mode
Sensor-driven, no button required:

- **Place phone face-down** → Focus activates, your chosen soundscape starts playing, and Android notifications are silenced (requires Do Not Disturb permission)
- **Flip phone face-up** → Focus deactivates, notifications are restored, playback stops

The UI dims during a focus session to reduce visual stimulation.

### Custom Sounds
- Pick any `.mp3` or `.wav` file from device storage
- Assign a name and icon
- Custom sounds appear alongside built-ins in every mix
- Delete them at any time (built-in sounds are protected)

---

## Tech Stack

| Layer | Technology |
|---|---|
| UI & state | Flutter · Material 3 · Provider |
| Audio | audioplayers |
| Database | sqflite (SQLite) |
| Sensors | sensors_plus (accelerometer) |
| Do Not Disturb | Custom `MethodChannel` → Android `NotificationManager` |
| File picker | file_picker |

---

## Architecture

The project follows a strict four-layer **MVVM + Repository** pattern:

```
UI  →  ViewModel  →  Repository (abstract)  →  DatabaseHelper
```

```
lib/
├── data/
│   ├── audio/          # AudioPlayerService (one player per sound id)
│   ├── focus/          # DndFocusService (Android DND via MethodChannel)
│   ├── local/          # DatabaseHelper — SQLite, version 3
│   ├── models/         # Sound, SoundMix
│   └── repositories/   # Concrete MixRepository, SoundRepository
├── domain/
│   ├── presets/        # MixPresets — asset-path → volume definitions
│   ├── repositories/   # Abstract contracts
│   └── services/       # Abstract AudioService, FocusService
└── presentation/
    ├── screens/        # DashboardScreen, MixerScreen
    ├── viewmodels/     # DashboardViewModel, MixerViewModel
    └── sound_icons.dart
```

All `sqflite` / `Map<String, dynamic>` usage is confined to the data layer. Domain and UI layers depend only on abstract contracts.

---

## Getting Started

### Prerequisites
- Flutter SDK (Dart ≥ 3.0)
- Android device or emulator (recommended — Deep Focus / DND is Android-only)

### Install & Run

```bash
flutter pub get
flutter run
```

### Run Tests

```bash
flutter test
```

Tests inject fakes for all platform services (SQLite, audio, DND) so they run without a device.

---

## Android Permissions

| Permission | Purpose |
|---|---|
| `ACCESS_NOTIFICATION_POLICY` | Toggle Do Not Disturb for Deep Focus Mode |

The app will prompt the user to grant "Do Not Disturb access" the first time Deep Focus is used. Deep Focus still plays audio if access is denied; only notification silencing is skipped.

---

## Built-in Sound Catalog

| File | Description |
|---|---|
| `rain.mp3` | Gentle rain |
| `rain_heavy.mp3` | Heavy rain |
| `cafe.mp3` | Café ambience |
| `waves.mp3` | Ocean waves |
| `birds.mp3` | Birdsong |
| `birds_2.mp3` | Birdsong (alternate) |

Audio files live in `assets/audio/`. Adding a file to that folder requires no `pubspec.yaml` change (the whole folder is globbed). To make it appear in the catalog, either seed it in `DatabaseHelper._seedBuiltInSounds` or add it at runtime via the Mixer's "Add a sound" sheet.

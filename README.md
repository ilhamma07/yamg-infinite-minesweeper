# Infinite Minesweeper

A procedurally generated, infinitely scrolling take on Minesweeper built with
Flutter. There's no fixed board: the grid is generated on demand from a seed as
you pan, so you can keep clearing outward forever. Mine density rises the
further you travel from the origin, so distance is the difficulty curve.

## Gameplay

- **Infinite board** — cells are generated deterministically from a seed and
  coordinates, so the same seed always produces the same world without storing
  the grid.
- **Safe start** — your first tap centers a guaranteed mine-free 3x3 zone and
  flood-fills the open area around it.
- **Scaling difficulty** — mine density grows with distance from origin, with
  localized "hotspot" clusters at range.
- **Scoring** — points scale with speed combos, distance, and per-cell risk;
  correctly flagging a mine awards a bonus.
- **Power-ups** — revealed cells occasionally yield double-score, extra hints,
  or extra lives.
- **Extra lives** — in classic mode, a life absorbs a mine hit instead of
  ending the run. One rewarded-ad revive is allowed per run.
- **Daily challenge** — everyone plays the same seed each UTC day; no lives, no
  revive, one shot for the leaderboard.
- **Two control schemes** — tap-to-reveal with long-press-to-flag, or the
  inverse, toggleable in settings.

## Controls

The reveal/flag mapping is configurable in Settings under **Controls**:

- **Reveal on tap**: tap reveals, long-press flags.
- **Flag on tap** (default): tap flags, long-press reveals.

Both schemes are symmetric — tap is the primary action, long-press is the
inverse.

Tapping a revealed number with the correct count of adjacent flags chord-reveals
its remaining neighbors. Large open areas that hit the per-batch reveal cap
continue opening automatically across frames — no re-tap needed.

## Architecture

Feature-first layout under `lib/features/`, each feature split into
`domain` / `application` / `presentation`:

- `game` — board generation, reveal/flag/chord logic, scoring, save/restore.
- `daily` — daily-challenge seed, history, and completion tracking.
- `leaderboard` — global and daily score submission (Cloud Firestore).
- `account` — anonymous-by-default auth with Google sign-in linking.
- `profile`, `settings`, `shop`, `ads`, `home` — supporting features.

Shared building blocks live in `lib/core/` (`constants.dart`, `theme.dart`,
`prefs_provider.dart`, environment config).

State management is [Riverpod](https://riverpod.dev). Persistence uses
`shared_preferences` locally with best-effort Cloud Firestore sync so progress
survives reinstall. World generation is a hash-based procedural generator
(`lib/features/game/domain/world_generator.dart`) — no board is ever stored.

## Getting started

Requires the Flutter SDK (Dart `^3.12.2`).

```bash
flutter pub get
flutter run
```

This project uses `build_runner` for `envied` (environment config) and Firebase.
If you change environment or generated files, regenerate them:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Firebase (Auth, Firestore, Crashlytics) and AdMob require your own project
credentials; without them, cloud sync, leaderboards, and ads are inactive but
the core game still runs.

## Testing

```bash
flutter test
flutter analyze
```

Game logic tests live in `test/reveal_test.dart` (safe-zone reveal, flood-fill
cap, flagging, chord reveal, revive, and power-up collection).

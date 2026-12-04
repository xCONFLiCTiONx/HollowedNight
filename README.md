# HollowedNight — 2D Dark Gothic Sci-Fi Space RPG

**HollowedNight** is an original, single-player, PvE-only 2D dark gothic sci-fi space RPG built in **Godot 4.7.2-stable** (`GL Compatibility`, strictly flat 2D `CanvasItem` workflow) for Android landscape (`832×384` / `2340×1080` Galaxy S23 FE) and Desktop.

---

## Gameplay Features

- **10-Layer Parallax Space Sectors**: Pilot **Nocturne-IV** across 5 interconnected sectors (**Sanctuary Reach**, **Ashen Belt**, **Shattered Viaduct**, **Umbral Basin**, and **The Pale Crown**).
- **Real-Time 2D Space Combat**: Fire multi-barrel Lance Arrays (`Auto-Fire` toggleable), dodge incoming salvos with **Drift** Ion Dash, restore shields and clear enemy bolts with **Ward** Aegis Pulse, and confront the multi-phase **Archon Sovereign** boss.
- **Asteroid Mining & Void Relic Scanning**: Fracture drifting obsidian/masonry asteroids into **Aether Ore**, **Pale Quartz**, **Spire Fragments**, and **Void Pearls**, and pulse **Scan** to decode hidden **Void Relics** and surge tractor pickups.
- **Sanctuary Dock (Refit, Market & Contracts)**: Dock at Sanctuary Spire IX or Observatory IV to repair armor, trade commodities at sector-specific market rates, accept/claim contracts, and upgrade 5 ship systems across 4 tiers (`Lance Array`, `Aegis Ward`, `Carapace Hull`, `Ion Thruster`, `Astrolabe Array`).
- **Accessible Mobile & Desktop HUD**:
  - Live circular astrolabe **Mini-Radar**, world-locked target reticle, and boss health bar.
  - Built-in **Display & Controls Settings** (`Settings Gear` / `Esc`) with persistent **HUD Zoom (`85%`–`200%`, default `130%`)**, `HUD Overlay` toggle, `Auto-Fire` toggle, and procedural `Sound FX` toggle (`user://settings.cfg` + `user://savegame.json`).

---

## Controls

- **Desktop**: `WASD` / Arrow keys to steer & thrust, `Left-Click` / `Space` to fire (or `Auto-Fire` on locked target), `Right-Click` to lock target, `Shift` Drift Dash, `Q` Ward Pulse, `E` Scan Pulse, `F` Dock at Station, `M` Sector Star Chart, `Esc` Display Settings, `H` Toggle HUD.
- **Android Touch**: Drag left side of screen for the virtual astrolabe thumbstick; tap right-hand command crests (`FIRE`, `DRIFT`, `WARD`, `SCAN`, `DOCK`, `MAP`, and the `Settings` gear).

---

## Running & Testing

```powershell
# Launch playable HollowedNight (defaults to 1664x768)
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight"

# Test at phone logical landscape resolution (832x384 / 384x832)
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight" --resolution 832x384

# Run headless gameplay & economy test suite
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "E:\HollowedNight" --script res://tools/test_gameplay.gd

# Launch original static visual showcase or isolated asset gallery
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight" -- --showcase
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight" -- --gallery
```

---

## Android Export & Deployment (`.build.ps1`)

1. Copy `export_presets.cfg.example` to `export_presets.cfg` and configure your Android keystore path/credentials (`export_presets.cfg` is gitignored).
2. Run `.build.ps1` from PowerShell:

```powershell
# Build signed Release APK (build/HollowedNight-Release.apk)
.\.build.ps1

# Build, install, and launch on connected Android device
.\.build.ps1 -Run
```

---

## Documentation

- [docs/STYLE_GUIDE.md](docs/STYLE_GUIDE.md) — Palette, typography, and HUD Zoom design spec
- [docs/ASSET_INVENTORY.md](docs/ASSET_INVENTORY.md) — Source masters & exported 2D asset inventory
- [docs/S23_FE_PERFORMANCE.md](docs/S23_FE_PERFORMANCE.md) — Mobile VRAM, overdraw, and S23 FE notes
- [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) — Font & engine licenses

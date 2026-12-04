# HollowedNight — Visual-First 2D Showcase

**HollowedNight** is an original, single-player, PvE-only 2D dark gothic sci-fi space RPG. Following a visual-first milestone approach, this repository establishes the complete hand-painted 2D art direction, layered parallax architecture, restrained lighting, and mobile HUD design **before gameplay implementation begins**.

---

## Visual Direction Summary

- **Strictly Flat 2D (`CanvasItem` only)**: Zero 3D models, zero perspective cameras, zero 3D-rendered assets.
- **10-Plane Layered Parallax Showcase** (`scenes/showcase/VisualShowcase.tscn`):
  - **Sky & Nebulae**: `bg_void_sky.png` (`star_twinkle.gdshader`), `bg_nebula_far.png`, drifting `bg_nebula_mid.png`.
  - **Celestial Scale**: Crescent-lit `moon_great_pale.png`, sweeping `orbital_ring_arc.png`, `moon_secondary.png`, and `moon_distant_tiny.png`.
  - **Distant World**: Floating gothic ruin monoliths (`ruin_far_monolith_01..02.png`) and traversing distant vessels (`ship_distant_01..02.png`).
  - **Orbital Architecture**: `station_sanctuary_spire.png` with pre-baked additive `station_sanctuary_glow.png`.
  - **Midground Debris**: Five independently floating gothic masonry and obsidian asteroid shards (`debris_shard_01..05.png`).
  - **Hero Vessel**: `ship_nocturne_hero.png` (`Nocturne-IV`) silhouetted against the sunlit lunar terminator with pulsing reactor glow and triple `Line2D` ion contrails (`engine_trail.gdshader`).
  - **Foreground Proscenium**: Ink-black `fg_left_viaduct_cliff.png` and `fg_right_outcrop.png` with root-pinned swaying bioluminescent spore clusters (`flora_spore_01..03.png`, `flora_sway.gdshader`).
  - **Mobile HUD Mockup & Display Settings**: Safe-area-aware `Cinzel` & `Exo 2` HUD (`hud_vessel_crest.png` with live `VesselGaugeOverlay` arcs, target bracket over the Sanctuary Spire, passive command crests, and a top-right **Display Settings** gear button with persistent **HUD Zoom** `85%–200%`, default `130%`, saved in `user://settings.cfg`).
- **Reusable Asset Verification** (`scenes/showcase/AssetGallery.tscn`): Displays every isolated sprite and background layer independently on a clean inspection grid.

---

## Running & Inspecting

### Desktop (Godot 4.7.2-stable)
Open `E:\HollowedNight\project.godot` in Godot 4.7.2 and press **F5** (or run from CLI):

```powershell
# Run Visual Showcase (defaults to 1664x768)
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight"

# Test at phone logical resolution (832x384 landscape / 384x832 portrait)
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight" --resolution 832x384

# Test at Galaxy S23 FE physical resolution (2340x1080)
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight" --resolution 2340x1080

# View isolated Asset Gallery
& "C:\Users\Michael\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe" --path "E:\HollowedNight" -- --gallery
```

Keyboard preview shortcuts on desktop:
- `Esc`: Open / close Display Settings (HUD Zoom `85%–200%`, HUD Overlay toggle)
- `H`: Toggle HUD mockup visibility
- `Space`: Pause / resume ambient camera drift

Optional CLI preview flags:
- `--hud-zoom=1.75`: Preview a specific HUD zoom scale without altering saved settings
- `--open-settings`: Launch straight into the Display Settings modal

---

## Android Export & Deployment (`.build.ps1`)

1. Copy `export_presets.cfg.example` to `export_presets.cfg` and configure your Android keystore path/credentials (`export_presets.cfg` is gitignored).
2. Ensure Godot 4.7.2 export templates and Android SDK/JDK paths are configured in Godot Editor Settings.
3. Run `.build.ps1` from PowerShell:

```powershell
# Build Release APK (default: build/HollowedNight-Release.apk)
.\.build.ps1

# Build Release APK, install via adb, and launch on connected device
.\.build.ps1 -Run

# Target a specific adb device serial
.\.build.ps1 -Run -Device R5CW91DR12B
```

---

## Project Documentation

- [docs/STYLE_GUIDE.md](docs/STYLE_GUIDE.md) — Palette, value hierarchy, typography, and HUD spec
- [docs/ASSET_INVENTORY.md](docs/ASSET_INVENTORY.md) — Complete inventory of all source masters & exported runtime assets
- [docs/S23_FE_PERFORMANCE.md](docs/S23_FE_PERFORMANCE.md) — Mobile VRAM budget, overdraw notes, and S23 FE resolution validation
- [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) — Font & engine licenses

---

## Milestone Status (Stop Condition)

This milestone delivers **only** the visual showcase, reusable 2D asset pipeline, documentation, and Android build/deploy setup. **No gameplay systems** (combat, ship fitting, missions, economy, inventory, or AI) are implemented until the visual direction is explicitly approved.

# HollowedNight — Palette, Typography & HUD Style Guide

## 1. Visual Philosophy

**HollowedNight** pairs the atmospheric depth, ink-crisp silhouettes, and restrained luminescence of hand-painted 2D dark-fantasy worlds with an original gothic-astronomical sci-fi universe. Every plane is strictly flat 2D (`CanvasItem` only — zero 3D geometry, zero perspective cameras).

- **Negative space is sacred**: Keep ≥40% of the upper/central void calm and uncluttered so focal silhouettes (`Nocturne-IV` and the `Sanctuary Spire`) read instantaneously at phone scale.
- **Silhouette contrast first**: Dark obsidian shapes (`#05070E`–`#121B33`) cross luminous moons and nebulae; bright accents (`#F5F2E8`, `#8EC8FF`) mark only engines, ancient stained glass, bioluminescent flora, and core UI telemetry.
- **Restrained glow**: Additive lighting is reserved for focal hotspots and kept subtle (`0.13`–`0.44` alpha multipliers) to preserve moody mystery without neon washout.

---

## 2. Color Palette

| Role | Name | Hex | Linear / Godot Color | Usage |
| :--- | :--- | :--- | :--- | :--- |
| Deepest Void / Ink | Abyssal Ink | `#05070E` | `(0.020, 0.027, 0.055)` | Clear color, foreground viaduct/cliffs, ink outlines |
| Sky Base | Midnight Navy | `#0A1020` | `(0.039, 0.063, 0.125)` | Deep starfield base, HUD pill panels |
| Structure Shadow | Obsidian Slate | `#121B33` | `(0.071, 0.106, 0.200)` | Sanctuary hull, ship armor plates, debris dark planes |
| Midtone Cloud / Stone | Slate Indigo | `#263254` | `(0.149, 0.196, 0.329)` | Distant ruins, rock facets, nebula shadow layers |
| Atmospheric Mist | Dusty Violet | `#56557E` | `(0.337, 0.333, 0.494)` | Far nebula billows, secondary moon shading |
| Rim Catchlight | Silver Periwinkle | `#9CB0D4` | `(0.612, 0.690, 0.831)` | Moonlit hull edges, viaduct cliff ledges, UI borders |
| Primary Warm Accent | Moonlit Ivory | `#F5F2E8` | `(0.961, 0.949, 0.910)` | Lit lunar limb, sanctuary windows, spore bulbs, titles |
| Primary Cool Accent | Pale Ice-Cyan | `#8EC8FF` | `(0.557, 0.784, 1.000)` | Interceptor reactor core, ion contrails, Aegis telemetry |

---

## 3. Typography

| Role | Font Family | Source License | Sizing (1664×768 Base / 832×384 Phone) | Styling |
| :--- | :--- | :--- | :--- | :--- |
| Display / Title / Vessel | `Cinzel` (`Cinzel-Variable.ttf`) | SIL OFL-1.1 | `22px` (`11px` @ 832×384) Game Title, `18px` (`9px`) Vessel Name | `spacing_glyph = 5`, `#F7F5EB`, `shadow_offset_y = 2`, subtle dark `#050712` outline (`2–3px`) |
| Telemetry / Labels / Commands | `Exo 2` (`Exo2-Variable.ttf`) | SIL OFL-1.1 | `12–13px` (`6–6.5px` physical @ 832×384, `17–18px` @ 2340×1080) | `spacing_glyph = 3`, `#F5F2E8` primary & `#9ED1FF` accent |

---

## 4. HUD Composition & Safe-Area Rules

- **Canvas Footprint**: HUD elements remain anchored strictly to outer margins and one subtle world-locked target reticle, leaving **>85% of the viewport** open for artwork.
- **Safe-Area Awareness**: `ShowcaseDirector._apply_safe_area_margins()` queries `DisplayServer.get_display_safe_area()` on startup and viewport resize so punch-hole cameras and rounded S23 FE corners never clip HUD panels.
- **Top-Left (`LeftVesselBlock`)**: `hud_vessel_crest.png` (`76×76` logical) housing `VesselGaugeOverlay` anti-aliased radial arcs (`Aegis` outer cyan arc, `Hull` inner ivory arc), paired with `NOCTURNE-IV`, status readout, and 4 resonance pips.
- **Top-Center (`CenterSectorBlock`)**: `HOLLOWEDNIGHT` title, tapered `hud_frame_divider.png` hairline, and `SANCTUARY REACH · SPIRE IX`.
- **Top-Right (`RightCluster`)**: Translucent `#0A0E1C` telemetry pill (`VOID CALM · ORBIT 412 KM`) paired with a chamfered `SettingsBtn` housing a procedurally drawn 8-tooth astrolabe gear (`SettingsGearIcon`).
- **HUD Zoom & Display Settings (`SettingsOverlay`)**:
  - Layout-aware **HUD Zoom** scales fonts, crest sizes, arc stroke widths, dividers, and button dimensions natively from **`85%` to `200%`** (default **`130%`**, quick presets `100%` / `125%` / `150%` / `175%` / `200%`, persisted via `ConfigFile` at `user://settings.cfg`).
  - Centered translucent-backdrop **Display Settings** modal (`580px` wide) lets players preview live HUD zoom changes in real time across all screen corners and toggle HUD visibility (revealing a subtle top-right `RestoreSettingsBtn` when hidden).
- **World-Anchored Target (`TargetReticle`)**: Gently breathing `hud_target_bracket.png` (`410×370`) framing the Orbital Sanctuary with caption `SANCTUARY SPIRE · 2.4 KM`.
- **Bottom-Right (`CommandBar`)**: Four `62×62` chamfered `hud_command_crest.png` medallions (`DRIFT`, `SCAN`, `WARD`, `DOCK`) demonstrating mobile HUD craftsmanship (non-interactive in this visual milestone).

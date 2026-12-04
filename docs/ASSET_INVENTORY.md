# HollowedNight — Asset Inventory

All runtime textures live in `assets/` as independently exported, transparent-where-appropriate PNGs processed from full-resolution masters in `art_source/` via `tools/process_assets.py`. Non-runtime folders (`art_source/`, `Reference_Images/`, `tools/`, `screenshots/`, `build/`) contain `.gdignore` so they are excluded from Godot imports and Android APK packaging.

## 1. Backgrounds (`assets/backgrounds/`)

| Asset File | Dimensions | Alpha / Format | Parallax Factor | Purpose & Animation |
| :--- | :--- | :--- | :--- | :--- |
| `bg_void_sky.png` | `1376 × 768` | Opaque RGBA | `0.03` | Abyssal ink-navy sky with sparse painterly stars; `star_twinkle.gdshader` subtle star shimmer |
| `bg_nebula_far.png` | `1376 × 768` | Luma-keyed RGBA (feathered edges) | `0.08` | Billowing indigo, dusty violet, and backlit ivory nebula horizon clouds |
| `bg_nebula_mid.png` | `1280 × 714` | Luma-keyed RGBA (elliptical feather) | `0.08` | Mid-distance drifting cosmic mist wisps (`NebulaMidA` slow X-drift + `NebulaMidB` accent) |

## 2. Celestial Bodies (`assets/sprites/celestial/`)

| Asset File | Dimensions | Alpha / Format | Parallax Factor | Purpose & Animation |
| :--- | :--- | :--- | :--- | :--- |
| `moon_great_pale.png` | `937 × 936` | Smooth circular disc RGBA | `0.14` | Primary crescent-lit cratered moon; forms high-contrast backdrop behind hero ship |
| `moon_secondary.png` | `512 × 511` | Smooth circular disc RGBA | `0.19` | Lower-right shadowed violet-indigo moon with thin upper-left ivory rim |
| `moon_distant_tiny.png` | `144 × 144` | Smooth circular disc RGBA | `0.19` | Upper-right distant dark moonlet adding cosmic scale |
| `orbital_ring_arc.png` | `1234 × 645` | Luma-keyed RGBA | `0.19` | Sweeping concentric ice-blue and pale-silver planetary ring arc behind Sanctuary |

## 3. Architecture & Distant Ruins (`assets/sprites/structures/`)

| Asset File | Dimensions | Alpha / Format | Parallax Factor | Purpose & Animation |
| :--- | :--- | :--- | :--- | :--- |
| `station_sanctuary_spire.png` | `993 × 1024` | Chroma-keyed + despilled RGBA | `0.40` | Hero gothic-sci-fi orbital sanctuary with elliptical docking ring & diamond-astrolabe arch |
| `station_sanctuary_glow.png` | `993 × 1024` | Additive bloom overlay RGBA | `0.40` | Extracted warm-ivory window & emblem glow; `ambient_pulse.gdshader` gentle breathing |
| `ruin_far_monolith_01.png` | `300 × 420` | 4× supersampled ink RGBA | `0.26` | Distant floating gothic spire-citadel monolith silhouette |
| `ruin_far_monolith_02.png` | `320 × 300` | 4× supersampled ink RGBA | `0.26` | Distant floating fractured viaduct arch monolith silhouette |

## 4. Vessels (`assets/sprites/ships/`)

| Asset File | Dimensions | Alpha / Format | Parallax Factor | Purpose & Animation |
| :--- | :--- | :--- | :--- | :--- |
| `ship_nocturne_hero.png` | `768 × 296` | Chroma-keyed + despilled RGBA | `0.72` | Hero interceptor `Nocturne-IV` in flat 2D side profile facing right |
| `ship_nocturne_glow.png` | `768 × 296` | Additive bloom overlay RGBA | `0.72` | Extracted aft reactor core glow; `ambient_pulse.gdshader` + hover/banking + triple `Line2D` contrails |
| `ship_distant_01.png` | `280 × 64` | Chroma-keyed + despilled RGBA | `0.26` | Distant needle-frigate silhouette slow horizontal cosmic transit |
| `ship_distant_02.png` | `280 × 212` | Chroma-keyed + despilled RGBA | `0.26` | Distant crescent-prow pilgrim barge (horizontally oriented left) slow transit |

## 5. Midground Debris (`assets/sprites/debris/`)

| Asset File | Dimensions | Alpha / Format | Parallax Factor | Purpose & Animation |
| :--- | :--- | :--- | :--- | :--- |
| `debris_shard_01.png` | `287 × 290` | Chroma-keyed + despilled RGBA | `0.58` | Angular obsidian crystal asteroid cluster; slow sinusoidal bob & tilt |
| `debris_shard_02.png` | `291 × 290` | Chroma-keyed + despilled RGBA | `0.58` | Fluted broken gothic monolith pedestal; slow bob & tilt |
| `debris_shard_03.png` | `369 × 303` | Chroma-keyed + despilled RGBA | `0.58` | Shattered masonry and obsidian rubble chunk; slow bob & tilt |
| `debris_shard_04.png` | `420 × 358` | Chroma-keyed + despilled RGBA | `0.58` | Drifting ruined gothic lancet-window arch island; slow bob & tilt |
| `debris_shard_05.png` | `420 × 342` | Chroma-keyed + despilled RGBA | `0.58` | Fractured gothic watchtower & crystal cluster; slow bob & tilt |

## 6. Foreground Proscenium & Bioluminescent Flora (`assets/sprites/foreground/`)

| Asset File | Dimensions | Alpha / Format | Parallax Factor | Purpose & Animation |
| :--- | :--- | :--- | :--- | :--- |
| `fg_left_viaduct_cliff.png` | `765 × 1024` | Chroma-keyed + despilled RGBA | `1.00` | Left-edge ink-black gothic viaduct overhang, arched windows, vines, and stepped cliff |
| `fg_right_outcrop.png` | `1024 × 765` | Chroma-keyed + despilled RGBA | `1.00` | Bottom-right jagged obsidian ridge and broken skeletal arch silhouette |
| `flora_spore_01.png` + `_glow.png` | `340 × 340` | 4× supersampled RGBA + bloom | `1.12` | Hero 6-stem sinuous spore tendril cluster; `flora_sway.gdshader` root-pinned sway |
| `flora_spore_02.png` + `_glow.png` | `340 × 340` | 4× supersampled RGBA + bloom | `1.12` | Weeping asymmetrical spore tendril cluster on right ridge; `flora_sway.gdshader` |
| `flora_spore_03.png` + `_glow.png` | `340 × 340` | 4× supersampled RGBA + bloom | `1.12` | Low spreading cliff-shelf spore spray; `flora_sway.gdshader` |

## 7. VFX, UI & Icons (`assets/vfx/`, `assets/ui/`, `assets/icons/`)

| Asset File | Dimensions | Purpose |
| :--- | :--- | :--- |
| `vfx_soft_glow.png` | `256 × 256` | Dithered radial additive glow pool (moon limb, sanctuary arch, spore light pools, engine core) |
| `vfx_mote_spark.png` | `64 × 64` | Particle sprite for `IonTrailMotes` (`16` particles) and `AmbientDustMotes` (`26` particles) |
| `vfx_mist_ribbon.png` | `1024 × 256` | Seamless horizontal foreground atmospheric valley mist veil (`0.13` alpha) |
| `vfx_vignette.png` | `1024 × 512` | Restrained dark peripheral vignette |
| `hud_vessel_crest.png` | `512 × 511` | Gothic-astronomical astrolabe filigree ring framing `VesselGaugeOverlay` |
| `hud_frame_divider.png` | `640 × 32` | Tapered hairline divider with central diamond node beneath game title |
| `hud_target_bracket.png` | `256 × 256` | World-anchored Sanctuary Spire targeting reticle corners |
| `hud_command_crest.png` | `160 × 160` | Chamfered dark gothic medallion frame for bottom-right command mockup |
| `hollowednight_icon.png` | `512 × 512` | Android launcher icon & boot splash artwork |

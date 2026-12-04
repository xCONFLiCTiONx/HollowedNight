# HollowedNight — Samsung Galaxy S23 FE (`SM-S711U1`) Performance & Resolution Notes

## 1. Target Display & Aspect-Ratio Mapping

- **User target logical resolution**: `384 × 832` (portrait) → **`832 × 384`** in landscape (`19.5:9` aspect ratio).
- **Physical Samsung Galaxy S23 FE (`SM-S711U1`) panel**: `1080 × 2340` (portrait) → **`2340 × 1080`** in landscape (`19.5:9` exact match, ~6.4" AMOLED 120 Hz).
- **Project Base Viewport**: `1664 × 768` (`2.0×` of `832 × 384`) using `display/window/stretch/mode="canvas_items"` and `aspect="expand"`, with `handheld/orientation=4` (sensor landscape) and `screen/immersive_mode=true`.
- **Safe Area Handling**: `ShowcaseDirector._apply_safe_area_margins()` adapts `HUDRoot` `MarginContainer` padding dynamically from `DisplayServer.get_display_safe_area()` to keep HUD labels clear of the centered front camera cutout and rounded display corners.

---

## 2. Renderer & Mobile Optimization Strategy

- **Renderer**: `gl_compatibility` (OpenGL ES 3.0 on Adreno/Xclipse mobile GPUs) — lowest driver overhead, broad Android compatibility, zero Vulkan shader-compilation stutter on 2D scenes.
- **Texture Compression**: `rendering/textures/vram_compression/import_etc2_astc=true` enabled in `project.godot`.
- **Texture Size Discipline**:
  - Background layers capped at `1376 × 768` (`bg_void_sky`, `bg_nebula_far`) and `1280 × 714` (`bg_nebula_mid`).
  - Hero focal pieces capped at `≤1024 px` max side (`moon_great_pale` 937×936, `station_sanctuary_spire` 993×1024, `ship_nocturne_hero` 768×296).
  - Uncompressed RGBA8 size of all 35 runtime textures combined is **~27 MB**; with ETC2/ASTC VRAM compression on mobile, total GPU texture memory stays well under **12–16 MB**.
- **Low-Cost Effects & Minimal Overdraw**:
  - **Zero full-screen post-processing render passes** (no Godot `WorldEnvironment` 2D bloom pass, no screen-reading blur shaders, no shadow casters/light2D buffers).
  - Emissive glows use pre-baked additive bloom sprites (`station_sanctuary_glow`, `ship_nocturne_glow`, `flora_spore_01..03_glow`) and one shared `256 × 256` `vfx_soft_glow.png` texture.
  - Only **42 total `CPUParticles2D`** across the entire scene (`16` ion sparks + `26` ambient dust motes) and **3 lightweight `Line2D` ribbons** (`22` vertices each).
  - All 4 `CanvasItem` shaders (`star_twinkle`, `flora_sway`, `engine_trail`, `ambient_pulse`) are single-texture, branch-free arithmetic shaders with minimal ALU cost.

---

## 3. Verified Target Checks

- Desktop `gl_compatibility` verified via automated GPU renders at `832×384`, `1664×768`, and `2340×1080` with **zero runtime errors or warnings**.
- Built signed Release APK (`build/HollowedNight-Release.apk` with `arm64-v8a`, `armeabi-v7a`, and `x86_64`) and verified live Android landscape deployment & screenshot capture via `adb` (`emulator-5554`), ready to deploy onto the physical Samsung Galaxy S23 FE (`SM-S711U1`) via `.\.build.ps1 -Run` when connected.

# AGENT BRIEF — xConflict Visual-First Build

You are building **xConflict**, an original Android game. Follow this brief as the source of truth.

## Non-negotiable product direction

- Genre: single-player, PvE-only 2D sci-fi space RPG.
- Visual priority: exceptionally polished, mysterious, hand-painted 2D art.
- The game must be completely flat 2D. No 3D models, no 3D scene composition, no perspective camera, and no 3D-rendered assets.
- The user wants the visual quality and atmosphere to be established **before gameplay**. Do not rush into mechanics.
- Broad inspiration: the atmospheric hand-painted presentation of Hollow Knight, translated into an original sci-fi universe. This means strong silhouettes, layered illustrated environments, restrained glow, moody color, beautiful composition and cohesive art direction. It does NOT mean copying Hollow Knight characters, locations, shapes, logos, UI or assets.
- Broad gameplay inspiration: the space RPG/sandbox structure associated with EVE Echoes, reinterpreted as a 2D single-player PvE game. No PvP and no forced multiplayer.

## Engine and platform

- Godot 4.x.
- GDScript.
- Godot 2D / CanvasItem workflow only.
- Android landscape.
- Start with Compatibility renderer.
- Optimize for a Samsung Galaxy S23 FE, with smooth scrolling and animation.
- Do not use Unity, Unreal, a custom Kotlin/OpenGL renderer, or a 3D Godot project.

## Required first task: art direction and visual showcase

Read `README.md` and inspect `Reference_Images/xConflict_Visual_Direction.png`.

Treat the image as a visual mood/composition reference only. It is not a usable flattened game background and must not be sliced into fake assets. Rebuild the scene as separately authored original 2D layers.

Create a polished, non-interactive showcase scene containing:
1. Deep-space background layers with parallax-ready separation.
2. A large detailed planet/moon with restrained atmospheric illumination.
3. An original, ornate orbital station / ancient space structure.
4. Foreground silhouettes, midground structures and distant debris.
5. One hero spaceship with a distinctive, readable silhouette.
6. Subtle engine glow and restrained idle animation.
7. A small number of distant silhouettes for scale.
8. Sparse ambient particles and subtle environmental movement.
9. A carefully composed sci-fi HUD mockup showing the intended UI quality.

## Art direction

- Palette: ink black, midnight navy, indigo, muted violet, moonlit blue-white, restrained pale cyan.
- Contrast: strong silhouettes against luminous focal areas; preserve dark negative space.
- Shapes: elegant, distinctive, illustrated, slightly gothic/ancient without becoming fantasy-medieval.
- Surface treatment: hand-painted texture, controlled edge detail, subtle grain only where it improves the art.
- Effects: subtle glow, drifting motes, engine trails; no overwhelming neon, bloom or screen clutter.
- UI: premium, restrained, legible at phone size. The HUD must feel designed for the world, not like a generic sci-fi template.
- Compose for a landscape phone display and test at the S23 FE's actual display resolution/aspect ratio.

## Quality gates

- No placeholder art in the showcase.
- No default Godot icon or primitive shapes presented as finished assets.
- No unrelated asset-pack mashup.
- No low-resolution pixel-art direction.
- No 3D elements or 3D-looking rendered models.
- No gameplay implementation in this milestone.
- Use separate layers and reusable source assets, not one flattened illustration.
- Keep effects and transparent overdraw efficient for mobile.
- All external assets must have documented licenses and attribution.

## Deliverables

1. Complete Godot project that opens and runs.
2. Showcase scene and all source assets.
3. Export-ready transparent sprites and background layers.
4. Palette, typography and HUD style guide.
5. Asset inventory (file, dimensions, purpose, animation details).
6. README with run and Android export instructions.
7. Brief S23 FE performance notes.

## Stop condition

Stop after delivering the visual showcase. Present screenshots and the project structure for review. Do not build combat, ship fitting, missions, progression, economy, NPC behavior, or other gameplay until the user explicitly approves the visual direction.

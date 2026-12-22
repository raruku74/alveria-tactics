# Alveria Tactics — Project Progress (`PROGRESS.md`)

Last Updated: `2026-12-23`

## Current phase — Phase 1, playable Chapter 1 prototype

### Completed
- [x] PC hardware & storage verified (`i7-6700K / 24GB RAM / GTX 960`, `D:` drive 612 GB free)
- [x] Free official tools verified & installed:
  - Godot Engine `4.8-stable` (MIT License, Free) -> `D:\tools\godot-4.8\Godot_v4.8-stable_win64.exe`
  - Git `2.55.0` (Free)
  - Python `3.13.14` + `Pillow 12.3.0` + `NumPy 2.5.5` (Free)
- [x] Workspace created at `D:\alveria-tactics` with `.gitignore`, `AGENTS.md`, `SPEC.md`, `PROGRESS.md`, and `.gitkeep` folder placeholders
- [x] Agent Skill installed: `.agents/skills/nb3-pixel-character-craft` (CC0 / Free)
- [x] HD-2D reference pipeline cloned: `reference/hd2d-nano-banana-3-pipeline`
- [x] Official Alveria Continent v4 master map backed up to `assets_raw/maps/alveria_world_map_v4_master.jpg`
- [x] Opened `D:\alveria-tactics` as the active Antigravity workspace
- [x] Verified `reference/hd2d-nano-banana-3-pipeline/godot_project` in Godot `4.8.stable` (`gl_compatibility`, OpenGL 3.3.0 / NVIDIA GeForce GTX 960 — zero shader/script errors)
- [x] Created Tripo 3D prototype prompt & low-poly settings guide: `docs/tripo3d_prototype_guide.md`
- [x] Added Mobile Remote Workflow rules to `AGENTS.md` (prompts pasted directly in chat + images always shown visibly)
- [x] Generated 2 Image-to-3D prototype reference illustrations (`assets_raw/tripo_3d/refs/ref_lantern_post_01.jpg`, `ref_wooden_barricade_01.jpg`)
- [x] Configured Git (`raruku74`) and created initial commit on `main`
- [x] Inspected first 2 Tripo 3D `.glb` props (`prop_lantern_post_01.glb` 418 KB / 3,756 tris; `prop_wooden_barricade_01.glb` 483 KB / 3,806 tris) in Godot 4.8 (`gl_compatibility`, `prop_inspection_lab.tscn`) with twilight `OmniLight3D` & pixel hero scale check — passed grounding, orientation, and HD-2D harmony checks
- [x] Generated HD model benchmark reference illustration: `assets_raw/tripo_3d/refs/ref_treasure_chest_01.jpg`
- [x] Benchmarked Tripo 3D H3.0 chest (`prop_treasure_chest_01_hd.glb`: 1.25 MB / 3,890 tris / full 3-map PBR `BaseColor+MR+Normal`) in Godot 4.8 — confirmed optimal split (**Standard Quad** for 80–85% general map props, **H3.0 + Godot matte override** `metallic=0, roughness=0.86, normal=0.55` for 15–20% hero props & landmarks)
- [x] Locked official Tripo 3D production standard & HD-2D matte material override rules in `AGENTS.md` (Section 3 Rule #7)
- [x] Created 60-prop Alveria Continent Tripo 3D Master List (`docs/alveria_prop_master_list.md`: 47 Standard Quad + 13 H3.0 covering Ch.1 + 7 nations + Mizunagi Autonomous Territory + Free City Lagseria)
- [x] Generated Chapter 1 Batch 2 Image-to-3D reference illustrations (`#04` Fortress Gate H3.0, `#05` Iron Brazier, `#06` Wooden Ladder, `#07` Stone Rubble Pillar) in `assets_raw/tripo_3d/refs/`
- [x] Configured `godot_project/project.godot` for Galaxy S26 Ultra landscape (`stretch/aspect="expand"`, `handheld/orientation=4`, `import_etc2_astc=true`), scaffolded Phase 1 folders (`scripts/core/`, `data/`), and wrote `docs/android_apk_setup_and_phase1_handoff.md`
- [x] Added Image-to-3D Reference Art Standard (no thin lattices + 35–45° oblique angle) & unified `H3.0 (30 cr)` production rule to `AGENTS.md`, plus reusable `tools/inspect_glb.py`
- [x] Imported & visually verified Chapter 1 Batch 2 (`#04` Fortress Gate v2 542 KB / 8,776 tris, `#05` Iron Brazier 475 KB / 6,422 tris, `#06` Wooden Ladder 443 KB / 5,372 tris, `#07` Stone Rubble Pillar 422 KB / 5,502 tris) in Godot 4.8 7-prop twilight diorama (`7 / 60` props done)
- [x] Built reusable HD-2D prop texture tone-fix & pixelizer pipeline (`tools/pixelize_prop_textures.py`) + Sharp-Bilinear spatial shader (`godot_project/shaders/hd2d_prop_pixel.gdshader`), fixed `#07` moss/stone into antique tones, and rendered Smooth vs HD-2D Pixel comparison in Godot 4.8
- [x] **HD2D-PhaseA (Approved)**: Completed full renderer/camera/texel-density/polygon/FPS audit; locked `gl_compatibility`, PC 60 FPS / Mobile 60 FPS (30 FPS power-saving allowed), deferred 32px vs 40px decision to Phase C mini-sample
- [x] **HD2D-PhaseB (Superseded by PhaseB2 below)**: Ported renderer-independent screen-space HD-2D post-processor (`hd2d_post_process.gdshader` + Inspector-exposed `HD2DPostProcessor` with Tilt-Shift DoF, Warm Bloom, Vignette, Color Grading, Low-Spec toggle, Space A/B compare)
- [x] **HD2D-PhaseB2 (Approved by Director 2026-12-22, commit `765b5e7`)** — 270p PixelGrid is the official look: Reworked the HD-2D look around a **pixel-grid world viewport** (`prop_inspection_lab.tscn`)
  - World renders at ~270 lines, exact integer upscale (4x on 1080p, 5x on 1440p); backdrop, bloom, lamp glow, DoF, grade and HUD composite on top at full resolution. Compared against 360p and HD-native; `G` cycles all three
  - `hd2d_sprite_pixel.gdshader`: characters snapped so 1 sprite texel = 1 world pixel (opaque cutout, no `ALPHA`; separate shadow-only card)
  - `hd2d_band_light.gdshaderinc`: shared 3-step light ramp + near-lamp attenuation knee (fixes lantern pillar white-out); `hd2d_terrain_pixel.gdshader`: world-aligned 64 texel/m tiles (`tools/generate_terrain_pixel_tiles.py`), no more stretched bricks
  - Painted twilight backdrop on its own layer (only the far distance and the bottom lip blur), valley mist, pixel flame + sparks, 1 px ink contour, low curtain wall
  - GTX 960 at 1920x1061, uncapped: 270p 1.74 ms, 270p Low-Spec 1.57 ms, HD-native 3.92 ms. **Not yet run on Galaxy S26 Ultra**
  - Before/After: `docs/screenshots/hd2d_rework/`. Re-shoot with `-- --capture=<dir>`, measure with `-- --bench`
  - Known limits: hero is still a placeholder loaded from `reference/` (absent in APK builds); pixel shimmer under camera pan is not evaluated yet; mouse/touch ray-picking must go through `HD2DPostProcessor.screen_to_world_viewport()` (written, not yet exercised)
- [x] Upgraded `docs/alveria_prop_master_list.md` to v2: 80 new props (S 18 / A 14 / B 48 = 2,400 cr) + ~16 retake/bonus slots, sized for the 270p grid; replaces the 60-prop list
- [x] **Chapter 1 3D Diorama (`2026-12-23`, awaiting Director review)** — `godot_project/scenes/ch01_diorama/ch01_diorama.tscn` (launch by path; `project.godot` main scene unchanged)
  - Terrain, 17 GLB types / 28 placements and tile data are built from `data/maps/ch01_twilight_bridge.json` at load (read-only). Screenshots: `docs/screenshots/ch01_diorama/`
  - **(a) Foreground layer**: `diorama_foreground.gd` renders `#16` dead branch in its own small world, lens-blurred by `HD2DPostProcessor`. It must stay a separate world: shadowed omni lights blank out secondary viewports that share the world in `gl_compatibility`
  - **(b) Shimmer**: camera snaps to whole world pixels, the sub-pixel remainder is scrolled at full resolution (`scroll_px`). Strongly flickering pixels in a slow pan: 4.89% -> 0.21% (horizontal), 8.76% -> 0.84% (vertical)
  - **(c) Tile picking**: `(x, y)`, terrain, tier and height difference on the HUD. Synthetic mouse/touch events over 4 views: 0 wrong at 1920x1080 (1,983 points), 1600x900 (1,984), 1872x864 (2,199); 13% of points are really behind higher ground and select that tile
  - GTX 960, 1920x1080, uncapped: 5.1-6.0 ms (168-196 fps), Low-Spec 2.1-2.4 ms (424-470 fps). S26 Ultra ratio checked in a PC window only, **not yet run on the device**
  - Re-run with `-- --capture=<dir>`, `--bench`, `--shimmer=<dir>`, `--picktest`. Keys: 1-4 views, L low-spec, K pixel snap, Space post on/off, H HUD
  - Presentation-only offsets from the JSON (`LAYOUT_FIX` in `diorama_prop_placer.gd`): the gate stands on the wall row (z 3.62, elev 1.0) instead of tile row 2 / elev 2, where it hid the boss tile and covered (6,2)/(8,2); bridge arches lowered below the deck; parapets and lanterns moved onto kerbs outside the 3 walkable tiles; small nudges to turrets, buttresses, ladder, braziers, banners, cart, boulders, cliffs
  - Known limits: hero is still the placeholder from `reference/`; no enemies/units yet; no sound

### Next Up (Phase 0 Remaining)
- [ ] Run Godot 4.8 built-in Android SDK Manager (install `java-sdk-17`, `android-sdk`, `debug.keystore` + `4.8.stable` export templates) and verify `prop_inspection_lab.tscn` APK on Galaxy S26 Ultra
- [ ] Connect GitHub Private repo remote (`origin`) and push `main`
- [ ] **Tripo 3D Pro Asset Sprint (Pro 3,000 cr by `2027-01-17`)**:
  - Continue through `docs/alveria_prop_master_list.md` (v2 numbering: `#08`–`#87`, 80 props remaining; start with the priority S batch `#08`–`#25`) using unified `H3.0 (30 cr)` mode & 35–45° oblique reference art

### Phase 1 — Chapter 1 battle prototype (2026-12-23)
- [x] Implemented typed, scene-independent GDScript under `godot_project/scripts/core/`. The read-only Chapter 1 map supplies the grid, objectives, spawns, squad links and boss rules. New JSON catalogs supply the provisional unit stats, equipment, skills and tuning.
- [x] Added weighted A*, movement and threat ranges, height and terrain effects, Canto, combat forecasts, 2RN, Break, three shields, telegraphed boss attacks, durability, healing, squad AI, losses, Convoy recovery, three deterministic rewinds and a single auto-suspend slot.
- [x] Launch `res://scenes/battle_prototype/battle_prototype.tscn` directly. The [prototype guide](godot_project/scenes/battle_prototype/README.md) covers mouse and landscape touch controls, tests and the logical tile signals for the diorama. The project main scene and presentation files are unchanged.
- [x] Godot 4.8 console headless run passed 47 cases and 1,989 checks. [Replay inputs](godot_project/tests/chapter_route.gd) cleared the unmodified chapter on turn 5 with six survivors and no rewinds. The route destroys the barricade, collects the east chest, cancels the ultimate and defeats the boss. A separate defeat path verifies immediate rewind.
- [x] GTX 960 compatibility renderer checked at 1600×900 and 1872×864 with simulated mouse and touch input. The harness uses a schematic board. The Galaxy S26 Ultra device and 3D integration remain untested.
- [ ] Review provisional balance and chest reward with the Director, connect the diorama via `pick_tile(x, y)` and verify the combined scene on the Galaxy S26 Ultra.

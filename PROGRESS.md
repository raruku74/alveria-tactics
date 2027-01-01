# Alveria Tactics — Project Progress (`PROGRESS.md`)

Last Updated: `2027-01-01`

## Current phase — Phase 2 Mobile Standard Locked on Real Galaxy S26 Ultra (120 FPS Verified) -> Ready for Playable True-HD-2D Chapter 1 Integration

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
- [x] Upgraded `docs/alveria_prop_master_list.md` to v2.1: 80 new props (S 18 / A 14 / B 48 = 2,400 cr) audited against all 10 Alveria regions (added Nervika granary/shelter/sled, wooden pier, salt mound, Altan waterhole stone by replacing 6 redundant props) + ~16 retake/bonus slots, sized for the 270p grid
- [x] **Class Tree v2 Approved & Synced (`2026-12-22`)**: Locked classic FE promotion timing (Advanced `Lv15-20`, Master `Lv30+`), `64x64px` 14 base motion sets, Ice adopted / Earth rejected / Light & Dark mutually exclusive, and full Class Tree v2 (`docs/alveria_class_tree_v2.png`) across Notion Master Note and `SPEC.md`
- [x] **Design Step 3 (Weapons, Tomes, Staves & Accessories) Approved & Synced (`2026-12-22`)**: Locked 5+1 slots, no forging, hybrid breakage (general items destroyed at 0; personal/S-rank broken+repairable), capped Engineer field repair, Conquest-style Javelin/Brave/Tactical Staff balance, FE3H-style initiation-2x Gauntlets, and full weapon/accessory roster across Notion Master Note and `SPEC.md`
- [x] **Design Step 7 (Difficulty, Permadeath & Rewind) Approved & Synced (`2026-12-22`)**: Locked single primary high-difficulty focus, flat 3 rewinds/chapter (1-action granularity, fixed RNG), auto-Convoy item recovery on permadeath, Injured Retreat for story-critical allies, 1-slot auto-suspend save, and zero same-turn reinforcements across Notion Master Note and `SPEC.md`
- [x] **Design Step 8 (Enemy AI & Map Gimmicks) Approved & Synced (`2026-12-22`)**: Locked 5 inspectable AI archetypes (incl. Conquest squad-link & debuff/status-first turn order), mid/late-game enemy siege tome & status-staff bait-and-drain play, dialogue-telegraphed (no red-marker) next-turn reinforcements, Alveria elemental/engineer/tide gimmicks, and 1–2 limited Fog of War maps across Notion Master Note and `SPEC.md`
- [x] **Design Step 6 (Base Hub, Shops, Gold & Convoy) Approved & Synced (`2026-12-22`)**: Locked Path-of-Radiance menu hub over 5-layer HD-2D backdrop, Conquest-style limited shop stock, 4 controlled gold sources + Secret Shops (Member Card), and Protagonist-adjacent in-battle Convoy access across Notion Master Note and `SPEC.md` — **All story-independent core game system pillars (Steps 1, 2-1, 3, 6, 7, 8) are now 100% locked!**
- [x] **Design Step 9 (Chapter 1 Tactical Map v1) Approved & Synced (`2026-12-23`)**: Locked 15×12 3-tier map blueprint (`docs/ch01_tactical_map_v1.png`) and shared master JSON (`godot_project/data/maps/ch01_twilight_bridge.json`) mapping all 17 ready GLB props + 11 provisional enemies + Boss 3-shield layout, enabling conflict-free parallel execution by Claude Code (3D diorama) and Codex (Phase 1 core battle engine)
- [x] **Story Presentation & Art Unification Rules Approved & Synced (`2026-12-23`)**: Locked 3-layer JSON dialogue flow (antique map narration, backdrop+portrait conversations, in-map 3D camera-zoom dialogue), peaceful-vs-battlefield backdrop split (+ Alveria Gallery), 3-tier portrait scope with Antigravity style unification over ChatGPT references, and 14-set palette-swap sprite economy across Notion Master Note and `SPEC.md`
- [x] **Chapter 1 3D Diorama (`2026-12-23`, awaiting Director review)** — `godot_project/scenes/ch01_diorama/ch01_diorama.tscn` (launch by path; `project.godot` main scene unchanged)
  - Terrain, 17 GLB types / 28 placements and tile data are built from `data/maps/ch01_twilight_bridge.json` at load (read-only). Screenshots: `docs/screenshots/ch01_diorama/`
  - **(a) Foreground layer**: `diorama_foreground.gd` renders `#16` dead branch in its own small world, lens-blurred by `HD2DPostProcessor`. It must stay a separate world: shadowed omni lights blank out secondary viewports that share the world in `gl_compatibility`
  - **(b) Shimmer**: camera snaps to whole world pixels, the sub-pixel remainder is scrolled at full resolution (`scroll_px`). Strongly flickering pixels in a slow pan: 4.89% -> 0.21% (horizontal), 8.76% -> 0.84% (vertical)
  - **(c) Tile picking**: `(x, y)`, terrain, tier and height difference on the HUD. Synthetic mouse/touch events over 4 views: 0 wrong at 1920x1080 (1,983 points), 1600x900 (1,984), 1872x864 (2,199); 13% of points are really behind higher ground and select that tile
  - GTX 960, 1920x1080, uncapped: 5.1-6.0 ms (168-196 fps), Low-Spec 2.1-2.4 ms (424-470 fps). S26 Ultra ratio checked in a PC window only, **not yet run on the device**
  - Re-run with `-- --capture=<dir>`, `--bench`, `--shimmer=<dir>`, `--picktest`. Keys: 1-4 views, L low-spec, K pixel snap, Space post on/off, H HUD
  - Presentation-only offsets from the JSON (`LAYOUT_FIX` in `diorama_prop_placer.gd`): the gate stands on the wall row (z 3.62, elev 1.0) instead of tile row 2 / elev 2, where it hid the boss tile and covered (6,2)/(8,2); bridge arches lowered below the deck; parapets and lanterns moved onto kerbs outside the 3 walkable tiles; small nudges to turrets, buttresses, ladder, braziers, banners, cart, boulders, cliffs
  - Known limits: hero is still the placeholder from `reference/`; no enemies/units yet; no sound

- [x] **Tripo 3D Generic Props Batch 2 (B案) — All 15 Props (`GEN-13`–`27`) Approved & Deployed (`2026-12-29`, 52 GLBs total in `godot_project/assets/props/`)**:
  - Produced all 15 Batch 2 props (`prop_wash_tub_01`, `prop_anvil_hammer_01`, `prop_tent_roll_01`, `prop_censer_01`, `prop_grindstone_01`, `prop_wax_candles_01`, `prop_pannier_pair_01`, `prop_signal_horn_01`, `prop_cheese_board_01`, `prop_hand_quern_01`, `prop_field_drum_01`, `prop_copper_ewer_01`, `prop_sewing_hamper_01`, `prop_arrow_case_01`, `prop_rocking_cradle_01`) via white-background 3/4 reference art → Tripo Image-to-3D (`H3.0 / Quad 2000–2500 / PBR OFF / De-light ON / GLB 1K`) — **15/15 first-shot PASS (0 retries; 27/27 consecutive first-shot hits across Batches 1+2!)**
  - Audited against existing 37 GLBs + Zaharia 35 kit + Nervika 39 kit (0 overlaps) and verified on neutral 1m-grid Godot 4.8 (`gl_compatibility`, GTX 960, 0 errors) beside `PROP-22` across Normal/Wide, Day/Dusk, Move-Range Overlay, and 180° Backside (`1 mesh / 1 node / 1 mat / 1024px JPEG`, matte `R=0.90, M=0`, bottom-center `y=0`, total `76,426` tris / mean `5,095` tris; overhangs verified: `GEN-15` `+14cm`, `GEN-19` `+8cm`, `GEN-27` `+3cm`). Raw backups archived in `assets_raw/tripo_3d/`; approved copies in `godot_project/assets/props/`; catalog & QA sheets saved in `docs/tripo_batch2_*.png`. Spent `450 cr` (`30 cr × 15`, 0 trial spend); Tripo remaining balance: **`1,600 cr`** (Galaxy S26 Ultra individual check pending).
- [x] **Tripo 3D Generic Props Batch 1 — All 12 Props Approved & Deployed (`2026-12-29`, 37 GLBs total in `godot_project/assets/props/`)**:
  - Produced all 12 Batch 1 generic props (`汎用01`–`12`: `prop_produce_basket_01`, `prop_saddle_bundle_01`, `prop_cloth_jar_01`, `prop_ram_carving_01`, `prop_net_bundle_01`, `prop_bread_tray_01`, `prop_travel_pack_01`, `prop_grain_sheaf_01`, `prop_bronze_bell_01`, `prop_textile_stack_01`, `prop_waterskins_01`, `prop_smith_bellows_01`) via white-background 3/4 reference illustrations → Tripo Image-to-3D (`H3.0 / Quad 2000–2500 / PBR OFF / De-light ON / GLB 1K`)
  - All 12 passed neutral 1m-grid Godot 4.8 (`gl_compatibility`, GTX 960, 0 errors) comparison beside existing `PROP-22` across Normal/Wide, Day/Dusk, and 180° Backside checks (`1 mesh / 1 node / 1 mat / 1024px JPEG`, matte `R=0.90, M=0`, bottom-center `y=0`, mean `5,308` tris vs existing 25-prop mean `5,385` tris; `汎用09` rim-to-crown `0.82m` recorded for code-side hanger; `汎用12` `1.34m` +17cm/side tile overhang verified). Raw backups archived in `assets_raw/tripo_3d/`; approved copies deployed to `godot_project/assets/props/`; catalog saved at `docs/tripo_batch1_all12_catalog.png`. Tripo remaining balance: `2,050 cr` (Galaxy S26 Ultra individual check pending).
- [x] **Tripo 3D Priority-S Chapter 1 Prop Set 100% Complete (`2026-12-23`, 25 GLBs total in `godot_project/assets/props/`)**: All 18 Priority-S props (`#08`–`#25`) plus initial 7 (`#01`–`#07`) are ready on disk, including the final 8 dressing/lighting props (`prop_bridge_lamp_pillar_01.glb`, `prop_frame_ruin_corner_01.glb`, `prop_wall_torch_01.glb`, `prop_wooden_hoist_01.glb`, `prop_barrel_cluster_01.glb`, `prop_crate_sack_stack_01.glb`, `prop_weapon_rack_01.glb`, `prop_battle_debris_shields_01.glb`)
- [x] **Protagonist Elias Lindenfeld Production Unit Assets Approved & Synced (`2026-12-23`)**:
  - Transparent portrait cutout verified (`tools/cutout_portrait.py` -> `godot_project/assets/portraits/elias_default.png`, `683×1024`, zero white halo/pockets)
  - Official `64×64px` pixel animation pack extracted (`tools/extract_elias_anims.py`, `0.00%` leak, ground-locked `foot_y=60`) and exported to `godot_project/assets/sprites/elias/`: `elias_ref1_se.png`, `elias_idle_se_4f.png` / `_8f.png`, `elias_walk_se_4f.png` / `_8f.png`, `elias_attack_se_4f.png` (pure steel blade, zero baked slash arcs for `Trail3D`), and `elias_sprite_meta.json` (1-frame `Down` deferred)
- [x] **Starting 6 Party Portraits (All 24 Lossless Expressions) & Pixel Sprites (`2026-12-24` Approved)**:
  - All 6 starting heroes × 4 expressions = **24 lossless `1024×1536` PNGs** (`Alveria-Portraits-01.zip`) batch-cutout via `tools/cutout_portrait.py --batch` -> `godot_project/assets/portraits/<char>/` (`683×1024` RGBA, zero white halo) + `portraits_manifest.json`
  - All 6 starting heroes `64×64px` `ref1` sprites verified & approved (`0.00%` leak, `56px` height locked via `tools/extract_ref1_batch.py`)
  - **6/6 Full `Idle / Walk / Attack` animation packs approved & exported (Starting Squad 100% COMPLETE `2026-12-27`!)** (`0.00%` leak, `foot_y=60`): **Elias** (`sprites/elias/`), **Celia** (`sprites/celia/`), **Bern** (`sprites/bern/`), **Lutz** (`sprites/lutz/`), **Alma** (`sprites/alma/`, NB3-face preserved × Chappy hybrid rig `14f` idle/walk/attack + `32f` Snowflake Grimoire cast, `64×64` drop-in), **Therese** (`sprites/therese/`, NB3-face preserved × Chappy hybrid rig `14f` + `32f` White-Lily Staff cast, `64×64` drop-in)

- [x] **Ch.1 Battle — Official Starting 6 Integration & 3-Pattern Crit Cut-In (`2026-12-24` Approved, commit `0806d0b` + `cast.json` default `"B"`)**:
  - Wired all 6 starting heroes (`portraits_manifest.json` + auto-detected `assets/sprites/<char>/` with graceful fallback for missing clips) into `scenes/ch01_battle/` (zero edits to `scripts/core/`, `data/`, `tests/`, `assets/`); head-breaking gold-trimmed status cards + circular squad portraits verified (`docs/screenshots/ch01_battle/20_party_on_bridge.png`, `22_status_cards.jpg`)
  - Built 3 distinct Crit Cut-In patterns (`A: 一閃`, `B: 黄昏の一幕`, `C: 斬鉄`) with live `P`-key preview panel (`Z/X/C` & `1-6`), 6-hero eye-framing verification, 16:9 + S26 Ultra (`1872×864`) layout verification, GTX 960 **94–110 FPS** (Low-Spec **212–247 FPS**)
  - **Director Decision (`2026-12-24`)**: Adopted **Pattern B "Twilight Act" (`黄昏の一幕`)** as default Crit Cut-In (`cast.json` -> `"cutin": "B"`), with future tempo polish (~0.95s -> ~0.70s) planned during VFX integration; Pattern A for Arts/Ults; Pattern C reserved for ultra-rare moments.

- [x] **Full Cast Portraits `#001–#032` (32 Characters / 50 Lossless Portraits Complete `2026-12-25`)**:
  - Moved all 13 ZIPs (`Alveria-Portraits-007-008.zip` through `031-032.zip`, duplicate `031-032 (1).zip` cleaned) from `Downloads` -> `assets_raw/portraits/zips/`, unpacked all 26 lossless `1024×1536` PNGs -> `assets_raw/portraits/raw_highres/` (joining Starting 6 × 4 = 24 PNGs = **50 raw PNGs total**)
  - Upgraded `tools/cutout_portrait.py` interior-pocket guard (`min_area >= 260px, min_c >= 251, chroma <= 4`) after catching white-fur/silver-armor puncture on Lieselotte; exported all **32 characters / 50 zero-halo `683×1024` RGBA PNGs** -> `godot_project/assets/portraits/<id>/` & updated `portraits_manifest.json` (`32` characters total)

- [x] **Universal Imperial Army Enemy Sprites (All 9 Classes — Chappy `Empire_Battle` × Local Standardization Approved `2026-12-24`)**:
  - Imported & standardized all 9 universal Imperial enemy animation packs via `tools/import_chappy_enemies.py` -> `godot_project/assets/sprites/enemies/<enemy_id>/` + `enemies_manifest.json` (`enemy_soldier`, `enemy_fighter`, `enemy_armor`, `enemy_mercenary`, `enemy_myrmidon`, `enemy_archer`, `enemy_mage`, `enemy_cleric`, `enemy_boss`)
  - Unified spec across all 666 frames: `128×64` wide cells (center 64px logical tile body so long spears/axes/bows never clip), right-facing `SE` (`mirror_for_left_sw = true`), exact `foot_y = 60` (`feet_px = 4.0` matching Starting 6 heroes), `0` semi-transparent pixels (`0/255` hard alpha), `14f` Idle / `14f` Walk / `14f` Compat Attack + `32f` Dedicated Attack with per-class `fps` / `released_frame` / `hit_frame` metadata

- [x] **Universal Riderless Mount Sprites — All 6 Generic Mount `ref1` Pixel Masters Approved (`2026-12-28`)**:
  - Generated via Nano Banana 3 + native-pitch lossless extractor (`tools/extract_mounts.py`) from Chappy's 6 mount refs (`assets_raw/mounts/refs/`) -> exported to `godot_project/assets/sprites/mounts/` + `mounts_manifest.json` (`mount_01_warhorse`, `mount_02_pegasus`, `mount_03_imperial_wyvern` [四脚二翼], `mount_04_armored_warhorse`, `mount_05_dark_pegasus`, `mount_06_revenant_dragon` [四脚二翼])
  - Unified spec: `144×96` hard-alpha (`0/255`, `0` semi-alpha, `0.0%` magenta leak), right-facing `SE`, exact `foot_y = 91`, pixel-identical saddle anchor `(67,25)` across all 4 equines, strictly 4-legs + 2-wings (`四脚二翼`) on both dragons; Chappy handoff ZIP archived at `assets_raw/mounts/Alveria_Mounts_Ref1_6Pack.zip`

- [x] **Named Hero `64×64px` `ref1` Pixel Masters — Wave 2A Approved (`2026-12-28`, 4/4 COMPLETE -> 10/60 Heroes Done)**:
  - `#007` Miriam (`miriam`), `#008` Rocco (`rocco`), `#010` Sakunosuke (`sakunosuke`), `#011` Finn (`finn`) generated via Nano Banana 3 + `tools/extract_ref1_wave.py` (`pitch=16.0`, exact `56px` height matching Elias, `foot_y=60`, `semi=0`, `leak=0.0%`) -> `godot_project/assets/sprites/<id>/<id>_ref1_se.png` + Chappy handoff ZIP `assets_raw/pixel_chars/Alveria_Ref1_wave2a_infantry4.zip`
  - **Director Policy Approved (`2026-12-28`)**: All named heroes (including mounted/flying classes like Saran, Lieselotte, Arnaud) first get unified `64×64px` on-foot `ref1` masters so upper bodies/heads stay 100% consistent across Camp, events, dismounted states, class changes, and mounted composites.
  - **Wave 2B `64×64px` `ref1` Approved & Deployed (`2026-12-29`, 16 Named Heroes Have `ref1` — `#001–#016` 100% Complete, Exact Halfway Milestone!)**: `#009` Saran (`27×57px`, `pitch=16.0`), `#012` Lieselotte (`32×56px`, `pitch=16.0`), `#013` Milka (`25×57px`, `2:1` sharp downscale), `#014` Vittorio (`31×56px`, `pitch=16.0`), `#015` Viola (`27×56px`, `pitch=16.0`, extracted cleanly via pure lime-green `#00FF00` background for zero purple loss), `#016` Arnaud (`28×56px`, `pitch=16.0`); all `ymax=60`, `semi=0`, `leak=0.0%`.
  - **Wave 2C `64×64px` `ref1` Approved & Deployed (`2026-12-31`, 20 Named Heroes Have `ref1` — `#001–#020` = 62.5% Complete!)**: 4/4 first-shot exact `pitch=16.0`, `ymax=60`, `semi=0`, `leak=0.0%` — `#017` Namira (`33×56px`, magenta bg), `#018` Oswin (`29×56px`, magenta bg), `#019` Chikage (`31×57px`, `#00FF00` lime-green bg), `#020` Silas (`37×56px`, magenta bg for sage-green cloak); deployed to `godot_project/assets/sprites/{namira,oswin,chikage,silas}/` + `assets_raw/pixel_chars/`.
  - **Wave 2D `64×64px` `ref1` Approved & Deployed (`2026-12-31`, 24 Named Heroes Have `ref1` — `#001–#024` = 75.0% Complete!)**: 4/4 first-shot exact `pitch=16.0`, `ymax=60`, `semi=0`, `leak=0.0%` (8 consecutive first-shot passes!) — `#021` Irena (`23×56px`, `#00FF00` lime-green bg), `#022` Laila (`26×57px`, magenta bg with rainbow belt jewels preserved), `#023` Cassian (`38×57px`, magenta bg with upright spear + white-arch navy tower shield), `#024` Marta (`25×57px`, magenta bg with tucked belt hatchet); deployed to `godot_project/assets/sprites/{irena,laila,cassian,marta}/` + `assets_raw/pixel_chars/`.
  - **Wave 2E `64×64px` `ref1` Approved & Deployed (`2026-12-31`, 28 Named Heroes Have `ref1` — `#001–#028` = 87.5% Complete!)**: 4/4 first-shot exact `h=56px`, `pitch=16.0`, `ymax=60`, `semi=0`, `leak=0.0%` (12 consecutive first-shot passes!) — `#025` Else (`32×56px`, magenta bg), `#026` Leonhard (`32×56px`, `#00FF00` lime-green bg), `#027` Einar (`33×56px`, magenta bg), `#028` Ganzorig (`35×56px`, magenta bg with gold horse crest & recurve bow); deployed to `godot_project/assets/sprites/{else,leonhard,einar,ganzorig}/` + `assets_raw/pixel_chars/`.
  - **Wave 2F `64×64px` `ref1` 100% COMPLETE & Deployed (`2026-12-31`, ALL 32/32 NAMED HEROES `#001–#032` COMPLETE!!)**: **16 consecutive first-shot exact `pitch=16.0` passes in one day (`#017–#032`, 0 retries!)** — `#029` Rosalinde (`36×56px`, magenta bg), `#030` Satsuki (`32×57px`, `#00FF00` lime-green bg, sakura kimono + naginata), `#031` Farid (`32×56px`, `#00FF00` lime-green bg, desert turban + lapis-bead scimitar), `#032` Octavia (`25×56px`, magenta bg, gold round spectacles + lightning tailcoat & grimoire); all `ymax=60`, `semi=0`, `leak=0.0%`, deployed to `godot_project/assets/sprites/<id>/` + `assets_raw/pixel_chars/<id>/`, full 32-hero cast catalog archived at `docs/alveria_all32_ref1_catalog.png`!
  - **Animation Craft Rule Locked (`2026-12-28`)**: Melee/bow/caster heroes use **NB3 `2×4` Walk+Attack/Cast 1-shot combo sheets** (2 NB3 shots total per hero = `ref1` + `2×4` Walk/Attack; reference ONLY the hero's own `ref1` so weapons/stances never bleed); flying mounts (`02/03/05/06`) get **1 NB3 `2×2` Mid-Air Wing-Flap strip (`144×112` × 4f) per flyer** (legs tucked in flight + full upstroke/downstroke) plugged into Codex's `mount_lab_codex` 3D dive system (`d51f9b6`). Warhorses (`01/04`) animations from `Alveria_Mounts_6_chappy_v1.zip` approved as-is. **ALL 4/4 FLYING MOUNTS COMPLETE & DEPLOYED (`2026-12-28`)**: `02_pegasus`, `03_imperial_wyvern`, `05_dark_pegasus`, `06_revenant_dragon` (`flight_se_4f.png`, `144×112` × 4f, `semi=0`, `leak=0.0%` -> **6/6 Generic Mounts 100% Complete!**). **Wave 2A 4/4 FULL-ANIM COMPLETE (`2026-12-29`, 10 full-anim heroes total!)**: **`#007` Miriam, `#008` Rocco, `#010` Sakunosuke, and `#011` Finn** all deployed (`64×64`, `ymax=60`, `semi=0`, `leak=0.0%`). **Wave 2B 4/6 FULL-ANIM APPROVED & DEPLOYED (`2026-12-31`, 14 full-anim heroes total — 20 consecutive first-shot NB3 passes today!)**: **`#009` Saran (`57px`, bow `hit_frame=2`), `#012` Lieselotte (`56px`, lance thrust `hit_frame=1`), `#013` Milka (`57px`, martial punches `hit_frame=1`), and `#014` Vittorio (`56px`, crossbow `hit_frame=2`)** extracted at exact 1:1 `ref1` height (`idle_4f`/`walk_4f`/`attack_4f` + `sprite_meta.json`, `64×64`, `ymax=60`, `semi=0`, `leak=0.0%`); remaining Wave 2B (`#015` Viola on `#00FF00` bg, `#016` Arnaud) queued after NB3 weekly quota reset (~`2027-01-04 01:41 JST`).

- [x] **Official Weapons, Magic, Staves, Personal Gear, Items & Regalia Catalog Locked (`2026-12-27` Approved & Synced across Notion + `SPEC.md` + `docs/balance/weapons_items_master_official.json`)**:
  - Locked Elias's starting personal **`レイピア`** (Iron-tier Might + Cavalry & Armor effectiveness, Broken-repairable) & character personal gear rule (same-tier stats scaled to recruitment timing; Alma's Six-Petal Ice Tome, Therese's `白百合の杖`, Sakunosuke's `夕凪`, Satsuki's `花時雨`)
  - Unified classic FE intuitive names (`リライブ / リカバー`, `エルファイアー / エルウインド / エルサンダー / エルアイス / シャイン`, `スレンドスピア / トマホーク / サンダーソード`), completed **All-6-Element Siege Magic (3–10)**: `メティオ / テンペスト / サンダーストーム / ヘイルストーム / パージ / スライム`, expanded items (`調合薬 / 特効薬 / 毒消し / たいまつ` + 9 Secret-Shop Doping items `天使の衣..ブーツ`), and finalized all 17 S-rank Regalia (`八重桜の霊薙刀` resolving Satsuki's `花時雨` name collision)
- [x] **Galaxy S26 Ultra Playable True HD-2D Chapter 1 (`ch01_playable_hd2d`, `7890a4e`) & Campaign Engine (`scripts/campaign/`, `f87c8a7`) Real-Device Verified (`2026-12-27`)**:
  - **Codex Campaign Meta-Loop Engine (`f87c8a7`)**: Pure data-driven GDScript (`16` new isolated files, 0 existing files touched); independently verified **`20 cases / 1,648 checks / 0 failures`** + core `47/1,989` = **`67 cases / 3,637 checks / 0 failures`** (full `ALVERIA-BAL-R03` catalog, Random 0-pin retry & Fixed growth, 3-tier promotion + first-time stat floor, `E→S` ranks, 5 skill slots, 5+1 inventory & breakage/regalia repair, limited-stock shop, `C–S` supports, versioned atomic save/suspend).
  - **Playable Chapter 1 APK v3 (`builds/alveria_ch01_playable_v3.apk`, `186.7 MB`, `Alveria Ch01`, `BGM 11/11 + SE 97/97 + Fonts 7/7 + 6/6 Official Heroes + 9 Imperial Enemies`)**: Played start-to-finish by Director on real **Galaxy S26 Ultra** at default **`標準 900p / 60fps上限`** -> **ZERO overheating (stays cool!)**, **Auto-Suspend resume PASS**, positive overall feel!
  - **Real-Device UX Backlog Captured**: (1) Add **Auto-End Turn (全員行動済み自動ターン終了) ON/OFF** toggle to Settings; (2) Redesign **Turn Rewind (時戻し) UI** for much clearer action-history readability & tap ergonomics; (3) Future production maps use monumental True HD-2D scale (`鉄壁の西門` / `潮待ちの鳥居道` standard) for crisp map readability & controls.
- [x] **Galaxy S26 Ultra Real-Device APK Pipeline & Mobile Graphics Standard Locked (`2026-12-27`, APK v2 Verified 84–120 FPS Zero-Glitch)**:
  - Permanently installed Godot 4.8 Android export templates, Adoptium OpenJDK 17 (`java-sdk-17`), Android SDK (`cmdline-tools`, `platform-tools`, `build-tools/36.1.0`, `platforms/android-36`), and debug keystore; built 3-in-1 touch verification launcher (`godot_project/scenes/galaxy_test_launcher/`) and signed `builds/alveria_s26_bench_v2.apk` (`210.8 MB`, `apksigner verify` v2/v3 PASS)
  - Real Galaxy S26 Ultra (`3120×1440` OLED / Snapdragon 8 Elite Gen 5 / Adreno 840) verified results at `900p` 3D (`1950×900`) + native `3120×1440` UI: **Valgant Normal `120 FPS (8.3ms)`**, **4-Screen UI Suite `120 FPS (8.3ms)`**, **Mizunagi Normal (planar sea mirror ON!) `84–108 FPS (9.2–12.1ms)`**, zero rendering glitches
  - Locked official Mobile Graphics Standard across Notion + `SPEC.md`: `900p` 3D default (`1080p / 900p / 720p` selectable, 2D UI always native), `60 FPS` mobile default cap (+ `120 FPS` option), Adreno GLES3 Safe Shader Law (`MSAA_DISABLED`, zero `hint_depth_texture` / `hint_screen_texture`, native `Environment.BG_SKY`, `2048/1024` shadows, off-board shadows off, `1/3` mirror)
- [x] **Sound & Typography Master Pack v3 Physically Installed (`2026-12-27`, `ALVERIA-SOUND-R01`)**:
  - Installed all **11 BGM OGGs**, **97 SE WAVs (79 slots)**, `sound_table.json` -> `godot_project/assets/audio/` and **5 font families (7 TTFs + OFLs)** -> `godot_project/assets/fonts/`; archived full documentation/tools/audition MP3s in `docs/sound/ALVERIA-SOUND-R01/` and raw SE sources in `assets_raw/sound/ALVERIA-SOUND-R01/raw/`
- [x] **Official Visual Standard Upgraded to True 1080p HD-2D (`2026-12-26` Approved & Synced across Notion + `SPEC.md` + `PROGRESS.md`)**:
  - Upgraded from `270p PixelGrid` miniature diorama (`765b5e7`) to authentic *Triangle Strategy* / *Octopath Traveler II* **1080p native 3D monumental architecture × ~1.0m grounded crisp pixel-art 2D characters + auto-cutaway (`H`)** after side-by-side verification on two opposite biomes:
  - **02 Valgant Iron Gate True HD-2D (`godot_project/scenes/biome_02_valgant_hd2d_claude/`, commit `d975ff1`, QA 100/100)**: 5m iron gate, 15m towers, -13m misty gorge, Vulkan ray-traced lightmap, 12 real Tripo props + 10 `TripoSlots`, auto-cutaway (`H`), 0 errors, `check.gd` 29/29 PASS, core `tests/run_tests.gd` 47/1,989 PASS; GTX 960 (`1920×1080`, VSync off): Normal **108–128 FPS**, Low-Spec **141–170 FPS**
  - **10 Mizunagi Torii Tide True HD-2D (`godot_project/scenes/biome_10_mizunagi_hd2d_duet/`, QA 99/100 visual)**: 7.8m Great Torii, 6.4m shrine, shimmering sea + planar mirror reflection, dynamic 3-stage tide + wave-line warnings, cherry petals, 0 errors; GTX 960 (`1920×1080`, VSync off): Normal **53.5–56.3 FPS** (4×MSAA + 4096 shadow + mirror), Low-Spec **118.5–129.8 FPS** -> locked balanced standard default (`MSAA 2×`, `2048` shadow, lighter mirror) for `80–100+ FPS`
  - **05 Zaharia Lapis-Gate Oasis True HD-2D & 35-Part Reusable Kit (`godot_project/scenes/biome_05_zaharia_hd2d_duet/`, `2026-12-28` Visuals APPROVED & Galaxy S26 Ultra Verified, QA 100/100)**: 22×16 3-tier oasis (`biome_05_zaharia_hd2d_duet.tscn`) + 35-piece modular desert kit (`stage/kit.gd` / `kit_sample.tscn`), 100% Adreno GLES3 mobile-safe (0 `hint_depth_texture` / `hint_screen_texture`, `MSAA_DISABLED` on mobile + `smooth_edges`, `Environment.BG_SKY`, auto-cutaway `H` + palm peek, 0 errors); GTX 960 (VSync off): PC 1080p Normal **149.7–170.0 FPS** (Low-Spec **261.2–301.2 FPS**), Mobile-Test `1872×864` 900p Normal **198.6–236.4 FPS** (Low-Spec 720p **268.6–314.0 FPS**), `kit_sample` **187.4–189.5 FPS** (Low-Spec **326.4 FPS**); **Galaxy S26 Ultra Real-Device Verified (`builds/alveria_zaharia_test.apk`, `51.18 MB`)**: locked **60 FPS** cap at `1950×900` MSAA OFF, zero Adreno glitches, Director praised crisp visual quality (minor production notes: widen top-left HUD box by ~1 char for `1m=120ドット` on phone aspect; trigger tall-gate auto-cutaway only when selected unit/cursor is actually behind the wall rather than on broad tile-overlay/patrol so landmarks don't seem to disappear)
  - **09 Nervika Frost Granary & Frozen Lake True HD-2D & 39-Part Reusable Kit (`godot_project/scenes/biome_09_nervika_hd2d_duet/`, `2026-12-28` Visuals & Snow-Slide Rule APPROVED, `2026-12-29` Galaxy S26 Ultra Verified PASS, QA 100/100)**: 22×16 3-tier Nordic winter village + 39-piece modular winter kit (`stage/kit.gd` / `kit_sample.tscn`), 100% Adreno GLES3 mobile-safe (0 depth/screen textures, auto-sized phone HUD fixing clipping, restrained circular peek-window auto-cutaway that keeps buildings intact on tile-overlay, approved Snow-Slide Slope rule: downhill slide cost 1 / uphill 2 per tile / cavalry impassable); GTX 960 (VSync off): PC 1080p Normal **140.6–152.7 FPS** (Low-Spec **239.2–257.3 FPS**), Mobile-Test `1872×864` 900p Normal **187.9–203.9 FPS** (Low-Spec 720p **248.0–264.0 FPS**), `kit_sample` **166.6–166.7 FPS** (Low-Spec **286.8 FPS**); **Galaxy S26 Ultra Real-Device Verified (`builds/alveria_nervika_test.apk`, `49.82 MB`)**: locked **60 FPS** at `1950×900` MSAA OFF across close-up (`1m=179ドット`) and full overview (`1m=68ドット`) under moonlight snow & campfire glow, zero HUD text clipping, restrained circular peek-window cutaway around units behind the Great Granary verified working cleanly!
- [x] **4-Screen Shared UI Suite (`ui_showcase_claude`, `2026-12-25` QA 99/100, commits `95b57ac`, `f553340`)**:
  - Self-contained prototype (`godot_project/scenes/ui_showcase_claude/ui_showcase_claude.tscn`) uniting FE Engage-style Battle Forecast & Attack-Order Timeline, Path of Radiance-style 32-Hero Camp Hub (expression switcher, 5+1 gear, 5 skills), 2-Speaker Bust Dialogue + Backlog, and Antique World Map Narration — verified at both PC 16:9 (`1920×1080`) and Galaxy S26 Ultra (`1872×864`, `>=48dp` touch targets); core `tests/run_tests.gd` **47 cases / 1,989 checks / 0 failures**
- [x] **Sound & Typography Master Pack v3 (`ALVERIA-SOUND-R01`, `2026-12-25` Approved)**:
  - All 79 SE slots (0 clipping, `<10ms` head trim), 11 BGM tracks (seamless loops + one-shot Victory/Game Over + separate Bright Daily & Somber dialogue themes, verified via `AUDITION_V3_DIFF.mp3`), and 5 fonts curated & Godot-4.8 verified via Claude Duet
- [x] **Master Combat Balance & Enemy/Boss Audit (`ALVERIA-BAL-R03` & `R04`, `2026-12-25` Archived & Synced)**:
  - Archived in `docs/balance/ALVERIA-BAL-R03_final/` (105 classes, 210 skills, 149 weapons/tomes/staves, 17 accessories, 7 items, 13 combat arts — 0 diffs against live `weapons.json`, locally reproduced via `balance_sim.py`) and `docs/balance/ALVERIA-BAL-R04_final/` (25-chapter enemy scaling curves, 13 boss templates, 11 faction doctrines, 6 monster families, ±5% growth robustness passing all 25 benchmarks)
  - **Officially Approved (`2026-12-25`)**: Middle-ground 3 weapons (`Javelin Mt 4`, `Hand Axe Mt 5`, `Meteor Mt 8 / Hit 60 / Wt 18`) + Skill/Accessory Avoid bonus cap `+15` (Terrain Avoid separate). **Provisional Candidates**: Status Staff MAG-vs-RES hit formula; Boss max 1 shield/combat + 50% dmg & no `×3` effective while shielded (effective still breaks 1 shield; both lift on `SHIELD BREAK!!`, displayed in forecast UI)
- [x] **10-Region Biome Visual Bible (`ALVERIA-BIOME-R01`) & Valgant 3D Stage Pilot (`biome_02_valgant_duet`, `2026-12-25` QA 99/100)**:
  - Locked `1.0m` standard elevation step & scoped Valgant black-iron/red-banner palette to front-line fortresses/smelters (Aurelium stays gold/terracotta)
  - Installed self-contained 20×26 4-tier stage (`godot_project/scenes/biome_02_valgant_duet/biome_02_valgant_duet.tscn`, 0 errors, 10 auto-lighting `tripo_slot_*` sockets, dynamic drawbridge & molten-iron pour + peek-through occlusion) and verified on GTX 960 (`1920×1080`, VSync off): Normal Day **324.4 FPS** (`3.08ms`), Normal Night + Molten Pour **369.2 FPS** (`2.71ms` / Low-Spec **408.9 FPS**), Full 20×26 Overview **260.4–260.9 FPS** (`max 6.66ms` / Low-Spec **344.2 FPS**). Wide-view anti-shimmer & daytime polish + Region 10 (`biome_10_mizunagi_duet`) in progress via Claude Duet

- [x] **Codex VFX Batch 1 — 6 Physical Weapons + 2 Thrown + BREAK!! + 4 Mount Profiles (`2026-12-24`, commits `8b24ff2` / `6a0f90a`, QA 92/100 — awaiting final Director sign-off)**:
  - Expanded `scripts/vfx/` & `scenes/vfx_lab/` with map-native 3D vector VFX (`sword_slash`, `lance_thrust`, `axe_cleave`, `bow_shot`, `shuriken_throw`, `brawl_combo`, `lance_throw`, `axe_throw`, `weapon_break` [12 3D shield shards + `BREAK!!`/`SHIELD BREAK!!`]) layered orthogonally with 4 `mount_type` approach profiles (`infantry`, `cavalry`, `pegasus`, `wyvern`) + elevation (`±1.0m`) & distance (`1–4` tiles) support
  - GTX 960 1920×1080 (`batch1_benchmark.csv`): Normal **320.1 FPS avg** (`max 9.35ms` across 23,830 frames), Low-Spec **468.6 FPS avg** (`max 5.36ms` across 34,888 frames), **0 frames > 16.7ms** (1 one-off 118.9ms cold first-hit spike on Low-Spec BREAK did not reproduce across 12-run `--break-check`; preventable via `prepare()`)
  - Minor polish notes for later integration: remove thin bottom straight guide line on `axe_cleave` still frame, soften flier dive ribbons once mount sprites arrive.

- [x] **Phase 1.5 — Chapter 1 playable in 3D (`2026-12-23`, awaiting Director review)** — `godot_project/scenes/ch01_battle/ch01_battle.tscn` (launch by path; `project.godot` main scene unchanged). Guide: [README](godot_project/scenes/ch01_battle/README.md)
  - `BattlePrototype` runs with `external_board = true` inside `ch01_diorama.tscn` (`standalone = false`). `scripts/core/`, `data/`, `tests/` and `scenes/battle_prototype/` are untouched; `run_tests.gd`: 47 cases, 1,989 checks, 0 failures
  - 3D tactical overlay (move / attack / heal / path / danger stripes / pulsing boss warning / squad), barricade and chest states, walk along stairs and ladder, steel arcs with `Trail3D`, 0.05 s hit stop, sparks, light flash, Break and Shield Break, critical cut-in. A rewind (`events` empty) cancels every animation and restores all views at once
  - Elias uses his production sheets and portrait. The other 5 allies and 11 enemies are **temporary** generated job silhouettes (`scenes/ch01_battle/sprites/generate_battle_sprites.py`)
  - The last 8 priority-S props are placed as scenery only (`diorama_dressing.gd`, `diorama_foreground.gd`); the shared map JSON is unchanged. River shader rewritten (deep indigo, wet rims, broken foam, lamp and sky glints); cooler ambient, warmer lamps
  - Checked with real input events: the 5-turn route of `tests/chapter_route.gd` cleared through 131 taps on the 3D board at 1920x1080 (mouse) and 1872x864 (touch), every view compared with the engine after every action; rewind in the middle of an attack; tile picking 1,998 points, 0 wrong
  - GTX 960, 1920x1061, uncapped, all 17 units and danger area shown: 8.3-9.4 ms (106-121 fps, p99 12.1 ms), Low-Spec 3.5-3.7 ms (270-289 fps, p99 5.7 ms)
  - Screenshots: `docs/screenshots/ch01_battle/`. Known limits: **not yet run on the Galaxy S26 Ultra**; no sound; the panel on the right shows the new HP before the animation ends; units on neighbouring tiles overlap in the closest formations

- [x] **真・第1章 縦貫統合デモ (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-27`, awaiting Director review)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - One playable loop: old map → talk → camp (32 roster, weapon choice carried into battle) → native HD-2D battle (forecast, action order, danger range, 3 rewinds, auto-suspend) → victory/defeat → camp. Gear menu: 1080p/900p/720p, 60/120 fps, light mode, pace, music/SE volume
  - Official animations for all 6 heroes and 9 imperial classes, Sound Pack v3 (scene-local manager, `loop_offset`), official fonts. Android-safe path used on phones and with `--mobile-test`; no depth/screen texture anywhere. `scripts/core/`, `data/`, `tests/`, older scenes and `project.godot` untouched
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - Verified on PC: `run_tests.gd` 47 cases / 1,989 checks / 0 failures; full runs with real mouse + touch events to victory at 1920×1080 and 1872×864 (`--mobile-test`), 0 errors, 0 wrong tiles; defeat, rewind and resume after closing
  - GTX 960, 1920×1080, no VSync, battle: normal 82.1 fps (p99 13.72 ms, max 15.13), light 108.4 fps (max 20.53), `--mobile-test` 900p 118.3 fps (max 20.06), both 137.8 fps (max 18.44)
  - Not verified: real Galaxy S26 Ultra (picture, speed, heat, sound delay); loudness and loop seams by ear. Level-up sound is wired but the rules have no XP yet. Audio, fonts and most portraits/sprites it reads are still untracked in Git
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/`

- [x] **第1章 縦貫デモの操作改善とキャンペーン接続 (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-27`, 監督の試遊待ち)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - 自動ターン終了（既定 入）、顔と行動の要約が並ぶ時戻し履歴（任意の時点を選択 → 実行）、経験値とレベルアップ表示
  - 拠点：装備の出し入れ、商店（購入・売却・修理）、輸送隊、スキル、転職条件、成長方式。勝利の成果を引き継ぎ、`user://ch01_playable_hd2d_campaign.json` に保存
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - 検証：回帰 47/1,989 と 20/1,648、実入力の通し 1920×1080（7,636）と 1872×864 `--mobile-test`（7,627）、敗北・中断再開・記録消去、すべて失敗0・エラー0。`--mobile-test` で平均 118 fps（GTX 960）
  - **APK v4 ビルド完了 (`builds/alveria_ch01_playable_v4.apk`, `186.79 MB`)**：`export_presets.cfg`（`Android_Ch01`）の `scripts/campaign/*` 除外を解除し、`version/code=4` で署名済み APK を生成・検証（`apksigner` v2/v3 PASS、`scripts/campaign/` 全10 `.gdc`＋3 JSON＋`campaign.json` 同梱確認、`project.godot` 差分ゼロ）
  - 実機確認（Galaxy S26 Ultra・APK v4）：時戻し履歴＆自動ターン終了スムーズ、装備耐久・売却・ロスト回収まで実機動作 PASS → 戦闘中詳細・FE風ショップ・成長方式移設のフィードバックを次パッチ（`08ab383` / APK v5）へ反映済み
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 23〜31

- [x] **第1章 縦貫デモの UX 仕上げ：ユニット詳細・新商店・成長方式の移設 (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-27`, 監督の試遊待ち)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - 戦闘：情報帯か「詳細」（I / X）で敵味方のユニット詳細シート。前後切り替え、味方の成長率タブ、敵将の盾と予告技
  - 商店：お届け先（6人＋輸送隊）、種類の絞り込み、縦スクロール一覧、装備後の比較。仲間へ直接購入し、満杯・道具・離脱時は事前に案内して輸送隊へ送る
  - 成長方式：拠点メニューから外し、新しい記録の古地図で選択。成長率は部隊編成と詳細シートで確認
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - 検証：回帰 47/1,989 と 20/1,648、実入力の通し 1920×1080（17,591）と 1872×864 `--mobile-test`（17,567）、敗北・中断再開・記録消去と固定成長を両サイズ、すべて失敗0・エラー0。平均 81.4 fps / 115.7 fps、16.7ms超 0（GTX 960）
  - **APK v5 ビルド完了 (`builds/alveria_ch01_playable_v5.apk`, `186.85 MB`)**：`version/code=5` で署名済み APK を生成・検証（`apksigner` v2/v3 PASS、`shop.gdc`・`unit_sheet.gdc`・`roll.gdc`・`scripts/campaign/` 全10 `.gdc`＋3 JSON・BGM 11・SE 97・Fonts 7 同梱確認、`project.godot` 差分ゼロ）
  - **実機確認（Galaxy S26 Ultra・APK v5 PASS）**：ユニット詳細シート「めっちゃよくなった」、新ショップも6人編成の現状は快適。**将来改善メモ**：仲間が増えた段階（15〜30人規模）では商店の上段横スクロールでキャラを探すのが大変になるため、出撃メンバー先頭表示＋グリッド選択ポップアップ方式へ調整する
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 32〜44

- [x] **第1章 縦貫デモへ公式装備・道具・スキル・ドーピングを接続 (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-28`, 監督の試遊待ち)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - 公式マスター（`weapons_items_master_official.json`）へ切り替え。商店は36品（傷薬・調合薬・毒消し・聖水、サンダーソードほか魔法武器2品を追加）。道具は仲間の所持品へ直接入り、満杯なら案内して輸送隊へ
  - 戦闘：「道具」ボタン → 使ったあとの値を見て選択 → 光・数値・音。履歴に「エリアス：傷薬を使用」、時戻しと中断再開で残数・HP・効果が一致
  - 初期6人の固有・兵種スキルが戦闘で働く。詳細シートと拠点は条件と効果を表示し、仮の文を撤去
  - 輸送隊で恒久ドーピング9種を使用（前後の値、上限までの残り、上限時は無効と理由、即保存）。初期所持・店・報酬には入れていない
  - 旧装備一覧の拠点記録は自動で引き継ぎ、原本を `.before_official` に残す
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - 検証：回帰 47/1,989・20/1,648・16/1,118、実入力の通し 1920×1080（29,476）と 1872×864 `--mobile-test`（29,412）、道具とスキル（1,566 / 1,570）、敗北・中断再開・記録消去を両サイズ、すべて失敗0・エラー0。平均 81.7 fps / 116.2 fps、16.7ms超は 1/3,431 と 0/4,859（GTX 960、スマホはPCでの模擬）
  - **APK v6 ビルド完了 (`builds/alveria_ch01_playable_v6.apk`, `188.51 MB`)**：`version/code=6`（`0.7-ch01-full`）で署名済み APK を生成・検証（`apksigner` v2/v3 PASS、`weapons_items_master_official.json`・`items.json`・`skills.json`・`scripts/campaign/` 全10 `.gdc`＋3 JSON・`campaign.json`・BGM 11・SE 97・Fonts 7 同梱、`mount_lab_codex` 除外、`project.godot` 差分ゼロ）
  - **実機確認（Galaxy S26 Ultra・APK v6）**：戦闘中「道具」は概ね良好（道具演出は現時点では仮採用・将来ブラッシュアップ余地あり）。サンダーソードは剣レベルB必要（エリアス初期D）のため第1章単体では未試用。**重要UXフィードバック**：本家FE定番の **戦闘中「持ち物交換（トレード）」（隣接味方と交換）**（および仕様済みの **主人公隣接「輸送隊」**）を次回コア＋UI改修の最優先候補として登録済み
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 45〜59

- [x] **第1章 縦貫デモへ持ち物交換・移動後の輸送隊の画面を接続 (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-28`, 監督の試遊待ち)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - 交換：移動先の隣に仲間がいると「交換」。2回のタップで交換・片渡し、複数の相手の切り替え、「装備する」で持ち替え。実行すると移動が確定し、その場から攻撃・杖・道具・再交換・輸送隊・待機へ続く
  - 輸送隊：主人公本人か隣で「輸送隊」。所持品5＋装身具1と輸送隊の間で預入・引出・入替・着脱、種類の絞り込みと縦スクロール。旧 `battle.supply` の画面は `supply_from` に置き換え
  - 時戻し履歴に「セリア：エリアスと交換」「エリアス：輸送隊を使用」。実行直前への復元と、移動確定中の中断・再開を接続
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - Verified（PC、GTX 960）：回帰4本 47/20/16/11 ケース失敗0・エラー0。実入力の試遊は 1920×1080 と 1872×864 `--mobile-test` で全項目合格（通し 29,488 / 29,424、交換・輸送隊 4,113 ずつ、移動確定中の中断→再開 27＋184 ずつ、既存の道具・敗北・やり直し・中断再開も合格）
  - 速度（VSync なし、戦闘合計）：1920×1080 は2回で 80.2 / 79.8 fps、16.7ms 超 8 / 3,849 と 2 / 3,823。1872×864 模擬は4回で 111.3 / 110.5 / 112.6 / 112.3 fps、超過 7 / 28 / 0 / 0（各約5,300コマ）。超過の原因は未特定
  - **APK v7 ビルド完了 (`builds/alveria_ch01_playable_v7.apk`, `188.63 MB`)**：`version/code=7`（`0.8-ch01-trade`）で署名済み APK を生成・検証（`apksigner` v2/v3 PASS、`battle_exchange.gdc`・`weapons_items_master_official.json`・`scripts/campaign/` 全10 `.gdc`・BGM 11・SE 97・Fonts 7 同梱、`biome_05_zaharia` 除外、`project.godot` 差分ゼロ）
  - **実機確認（Galaxy S26 Ultra・APK v7 PASS）**：戦闘中の持ち物交換（トレード）＆移動後の輸送隊どちらも実機で問題なく動作！**UI 改善ルール確定（`SPEC.md` 反映済み）**：全モーダル画面（交換・輸送隊・詳細・道具・時戻し等）の閉じる操作は左下の「閉じる」ボタンだと押しづらいため、今後は **右上に統一した `✕` アイコンボタン配置** へ改修する
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 60〜77

- [x] **第1章 縦貫デモの閉じる操作を右上「✕」に統一 (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-29`, 監督の試遊待ち)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - 対象：交換・輸送隊・ユニット詳細・道具・時戻し・ターン終了の確認・設定（戦闘／拠点）・会話ログ。共通部品は `kit/tap.gd` の `closer()` / `corner()`、押せる範囲 112×112（約48dp）。下部の「閉じる」は撤去
  - 併せて修正：設定を開いている間、キーボードの Escape / O が効かなかった不具合（一時停止で親画面がキーを受け取れなかった）
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - Verified（PC、GTX 960）：回帰4本 47/20/16/11 ケース失敗0・エラー0。実入力の試遊は 1920×1080 と 1872×864 `--mobile-test` で全シナリオ合格・エラー0（通し 31,659 / 31,595、交換・輸送隊 4,850 ずつ）
  - 速度（VSync なし、戦闘合計、各1回）：1920×1080 は 80.3 fps・16.7ms 超 0 / 3,855、1872×864 模擬は 110.8 fps・6 / 5,295（うち交換画面で5）
  - **APK v8 ビルド完了 (`builds/alveria_ch01_playable_v8.apk`, `204.63 MB`) & Galaxy S26 Ultra 実機検証 PASS (`2026-12-29`)**：`version/code=8`（`0.9-ch01-modal-x`）で署名済み APK を生成・検証（`apksigner` v2/v3 PASS、`kit/tap.gdc`・`battle_exchange.gdc`・新規フィン／ミリアム 4f スプライト・Tripo 第1便 12種 GLB インポート済み、`biome_05`・`biome_09`・`mount_lab_codex` 除外、`project.godot` 差分ゼロ）。監督による Galaxy S26 Ultra 実機試遊にて右上 `✕` 統一 UI の操作性良好を確認！
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 78〜95（87 以降はスマホ模擬）

### Next Up (Phase 0 Remaining)
- [x] Run Godot 4.8 built-in Android SDK Manager (install `java-sdk-17`, `android-sdk`, `debug.keystore` + `4.8.stable` export templates) and verify APK on Galaxy S26 Ultra (`2026-12-27` — verified `84–120 FPS` on `alveria_s26_bench_v2.apk`)
- [x] Connect GitHub Private repo remote (`origin`: `https://github.com/raruku74/alveria-tactics.git`) and push `main` (`2026-12-28` — initial production backup `4581ad8` + Codex `53d810d` pushed)
- [x] **Tripo 3D Pro Asset Sprint — Bulk Generic Prop Library COMPLETE (`2026-12-29`, `52` Approved GLBs deployed / `1,600 cr` Reserved)**:
  - Chappy art-approved all 15 Batch 2 props (0 revisions; 27/27 consecutive first-shot hits across Batches 1+2). Placement notes locked: `GEN-19` `scale 0.85` parallel to grid for strict 1-tile fit (full-size `1.16m` also allowed); tune `GEN-21` saturation, `GEN-23` drum-head brightness, and `GEN-18` lit brightness on placement side. Remaining **`1,600 cr`** held in reserve for future on-demand chapter props; architecture/terrain/nature stay code/kit-generated.

### Phase 1 — Chapter 1 battle prototype (2026-12-23)
- [x] Implemented typed, scene-independent GDScript under `godot_project/scripts/core/`. The read-only Chapter 1 map supplies the grid, objectives, spawns, squad links and boss rules. New JSON catalogs supply the provisional unit stats, equipment, skills and tuning.
- [x] Added weighted A*, movement and threat ranges, height and terrain effects, Canto, combat forecasts, 2RN, Break, three shields, telegraphed boss attacks, durability, healing, squad AI, losses, Convoy recovery, three deterministic rewinds and a single auto-suspend slot.
- [x] Launch `res://scenes/battle_prototype/battle_prototype.tscn` directly. The [prototype guide](godot_project/scenes/battle_prototype/README.md) covers mouse and landscape touch controls, tests and the logical tile signals for the diorama. The project main scene and presentation files are unchanged.
- [x] Godot 4.8 console headless run passed 47 cases and 1,989 checks. [Replay inputs](godot_project/tests/chapter_route.gd) cleared the unmodified chapter on turn 5 with six survivors and no rewinds. The route destroys the barricade, collects the east chest, cancels the ultimate and defeats the boss. A separate defeat path verifies immediate rewind.
- [x] GTX 960 compatibility renderer checked at 1600×900 and 1872×864 with simulated mouse and touch input. The harness uses a schematic board. The Galaxy S26 Ultra device and 3D integration remain untested.
- [ ] Review provisional balance and chest reward with the Director and verify the combined scene (`ch01_battle.tscn`) on the Galaxy S26 Ultra.

### VFX Lab — standalone PixelGrid benchmark (2026-12-23)

- [x] Updated the project prompt and workflow in [AGENTS.md](AGENTS.md) first (`5c610e1`). The default is to continue through verification, diagnose problems, correct them and retest within the assigned scope.
- [x] Run [vfx_lab.tscn](godot_project/scenes/vfx_lab/vfx_lab.tscn) with F6. Use the screen controls or **1** for サンダーストーム, **2** for 紅蓮斬, **L** for Low-Spec and **S** for 0.35× playback. **H** hides the panel. The lab reuses the existing terrain, sprite and 270p post-processing pipeline. Chapter 1, the battle engine, data, tests and project entry point are unchanged.
- [x] [VfxPlayer](godot_project/scripts/vfx/vfx_player.gd) and the [resource catalog](godot_project/scripts/vfx/catalog.tres) handle playback, local hit-stop, light, shake, refraction and interruption. Lightning has two return strokes. The sword trail and fire column align with Elias's production attack frame 2. [Integration and verification commands](godot_project/scenes/vfx_lab/README.md)
- [x] Reviewed actual frames, refined the branching bolts, flame silhouette, exposure and silhouette of the skyline, and checked the resulting [lightning](docs/screenshots/vfx_lab/thunderstorm_sequence.png), [slash](docs/screenshots/vfx_lab/crimson_slash_sequence.png), [consecutive frames](docs/screenshots/vfx_lab/contact_frames.png) and [quality comparison](docs/screenshots/vfx_lab/quality.png). Watch the 60 fps [lightning loop](docs/screenshots/vfx_lab/thunderstorm.webp) and [slash loop](docs/screenshots/vfx_lab/crimson_slash.webp).
- [x] Godot 4.8 on GeForce GTX 960, NVIDIA 582.78, OpenGL Compatibility, 1920×1080 output and 480×270 world. VSync and frame cap off. Each row measures three consecutive casts after one warm-up, with the HUD visible and no frame readback.

| Effect | Quality | Frames | Mean fps | Mean ms | p95 ms | Max ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Thunderstorm | Normal | 2,194 | 376.6 | 2.655 | 3.311 | 6.236 |
| Crimson Slash | Normal | 1,875 | 373.7 | 2.676 | 3.444 | 6.157 |
| Thunderstorm | Low-Spec | 3,703 | 636.1 | 1.572 | 1.683 | 2.588 |
| Crimson Slash | Low-Spec | 3,187 | 635.9 | 1.573 | 1.700 | 3.006 |

- [x] No frame exceeded 16.67 ms across these 10,959 frames. Preparing banner fonts on load reduced the first lightning frame from 23.011 to 13.808 ms in successive runs. Initial driver compilation on a fresh machine can still take longer.
- [x] Lab checks passed 113/113 headless and on the GTX 960 at 1920×1080 and 1872×864 with simulated mouse and touch input. The unchanged battle suite passed 47 cases and 1,989 checks. Galaxy S26 Ultra hardware and in-battle VFX integration remain untested.

### VFX Lab (Claude) — ブリザード / 銀閃穿 (2026-12-23, awaiting Director review)

- [x] Run [vfx_lab_claude.tscn](godot_project/scenes/vfx_lab_claude/vfx_lab_claude.tscn) with F6. **1** ブリザード (Alma, 6 tiles), **2** 銀閃穿 (Celia, adjacent), **L** Low-Spec, **S** 0.35x, **H** panel, or the on-screen buttons. [Guide and integration](godot_project/scenes/vfx_lab_claude/README.md)
- [x] Independent code in `godot_project/scripts/vfx_claude/`. `scripts/core/`, `scripts/vfx/`, `scenes/vfx_lab/`, `ch01_*`, `battle_prototype/`, `data/`, `tests/` and `project.godot` have no diff.
- [x] Reviewed enlarged and consecutive frames, then reworked the wind sheets, snow powder, shatter, frozen-target colour and afterimage. Sheets: [blizzard](docs/screenshots/vfx_claude/blizzard_sequence.png), [pierce](docs/screenshots/vfx_claude/silver_pierce_sequence.png), [contact](docs/screenshots/vfx_claude/contact_frames.png), [quality](docs/screenshots/vfx_claude/quality.png). 60 fps loops: [blizzard](docs/screenshots/vfx_claude/blizzard.webp), [pierce](docs/screenshots/vfx_claude/silver_pierce.webp)
- [x] GTX 960, 1920x1080 output, 480x270 world, VSync and cap off, three casts after one warm-up:

| Effect | Quality | Frames | Mean fps | Mean ms | p95 ms | Max ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Blizzard | Normal | 4,419 | 318.9 | 3.14 | 3.62 | 5.99 |
| Silver Pierce | Normal | 2,823 | 371.1 | 2.69 | 2.98 | 4.26 |
| Blizzard | Low-Spec | 7,588 | 547.5 | 1.83 | 2.04 | 7.04 |
| Silver Pierce | Low-Spec | 4,450 | 584.9 | 1.71 | 1.86 | 3.08 |

- [x] No frame over 16.67 ms in that run. The very first Blizzard after launch had one 20 ms frame, and one earlier run had a single 96 ms frame in Silver Pierce that did not recur.
- [x] Own checks 159/159 (keys, mouse buttons, both qualities, interruption, other ranges and directions, 1872x864 layout). Battle suite 47 cases / 1,989 checks. Codex lab checks 113/113 when run alone; one mouse check failed once while three Godot processes ran at the same time.
- [ ] Not run on the Galaxy S26 Ultra or inside a battle. No sound. Alma's idle and cast frames are derived from her single official sprite and should be replaced when her sheets arrive.

### 作業指針と依頼例（2026-12-24）

- [制作指針](AGENTS.md) と [Claude Code の入口](CLAUDE.md) を整理。目標・成果物・検収基準から、実装、原因の特定、修正、再検証まで進める。第1章の旧実装依頼は [端末別の検収例](docs/android_apk_setup_and_phase1_handoff.md) に更新。Tripo の現行条件は [制作基準 §3](docs/alveria_prop_master_list.md) に集約。
- このリポジトリで「第1章の二段階確定を検証して」のように依頼すれば開始できる。[依頼例](docs/task_prompts.md) は任意。個人用の共通指示はこの PC の Codex に別途設定済み。
- `codex debug prompt-input` で直下と `godot_project/scripts/core/` に個人用・プロジェクト用が各1回、プロジェクト外に個人用のみ入ることを確認。Godot 4.8 の戦闘回帰は 47 件・1,989 項目、失敗 0。ランタンの GLB 検品コマンドも確認。Claude Code の実行と Galaxy 実機の検収は今回の確認範囲外。

### 石橋の騎乗演習・NB3 空中4コマ（2026-12-28 / Codex）

- Godot 4.8 で [独立ラボ](godot_project/scenes/mount_lab_codex/mount_lab.tscn) を F6 起動。1〜6 で選択、Space で攻撃、M で移動、H で高さ、R で反転、S で 0.35 倍、W で飛行の降下角度、L で軽量、D で昼夕、軍馬では C で騎手交代。
- 02・03・05・06 は待機・移動・攻撃すべてで `flight_nb3_4f`（144×112）を使用。擬似翼変形を削除。F1 で滑空・命中し、0.05 秒停止後に 1.9 倍速から 0.5 秒で通常の羽ばたきに戻る。01・04 は従来の 144×96、14コマと攻撃 F7 を維持。
- [飛行全16コマ](docs/screenshots/mount_lab_codex/wings.png) と [鞍の拡大](docs/screenshots/mount_lab_codex/saddles.png) を実描画で目視。06 は鞍上縁に合わせラボ内で y を順に −9、−8、0、−7 px 補正。F2 は元の (72, 32) を維持。高地突入時の翼端のめり込みを修正し、検証中の輪郭と床の最小距離は 0.168 m。[体格比較](docs/screenshots/mount_lab_codex/scale.png)・[横画面模擬](docs/screenshots/mount_lab_codex/mobile_1872x864.png)・[飛行4種＋重装軍馬の連番と GIF、検証手順](godot_project/scenes/mount_lab_codex/README.md)。
- GTX 960、標準、VSync・上限解除で全種の攻撃と移動を実測。1920×1080 は 298.52 fps、1872×864 の PC スマホ模擬は 419.99 fps。両条件とも 16.67 ms 超 0、ラボ各 13,585 項目・回帰4本（47 / 20 / 16 / 11 件、計 4,999 項目）は失敗・エラー 0。Galaxy 実機・物理タッチ・出音の聴取は未確認。独立シーン内のみで本編は変更なし。

### 公式装備・消費品・恒久強化・5枠スキル（2026-12-28 / Codex）

- [公式装備](godot_project/data/weapons_items_master_official.json) は docs/balance の原本と SHA-256 一致。武器154（全6属性の射程3〜10を含む）、装身具17、アイテム20、戦技13。第1章の既存 JSON は保持し、同じ ID には公式値（手槍4・手斧5・メティオ8）を使用。回避加算の合計上限+15、魔法武器の三すくみ・熟練度、魔防貫通、吸収、非移動威力、押し出し、複数弱体、毒・睡眠・沈黙を検証。
- 戦闘の消費品5種は `battle.preview(id, to, to, slot)` / `battle.act(id, to, to, slot)` で移動先の自分を指定。装備を維持し、残数0で削除。新しい状態を含む中断再開と再開後の時戻しを照合。中断データは従来どおり定義の一致が必要で、更新前の異なる定義からの移行は対象外。
- [拠点 API](godot_project/scripts/campaign/README.md) は `catalog.load_files(兵種パス)` で公式装備を選択し、`campaign.use_booster(id, "bag", index)` または `"convoy"` から9種を使用。個人補正込みの上限到達時は消費しない。移動力は成長抽選と分離し、兵種の `stat_caps.mov` がなければ暫定で兵種基礎値+1を上限とし、さらに個人補正を加算。
- [スキル](godot_project/data/skills.json) は固有1・兵種1・自由3。初期6人向けの追加値は暫定。既存編成への自動装着はなし。`unit.set_skills(slots)` で設定。11条件は戦闘開始時判定、HP50%ちょうどは未満・超過の両方が無効。軽減は倍率適用前の固定値。予測は戦闘乱数を進めず命中・必殺も再現し、敵AIの採点は従来どおり通常命中を仮定。
- 毒は暫定で自陣営開始時5ダメージ・3回（HP1残し）。公式に毒武器がないため付与はテスト内だけで設定。睡眠・沈黙は公式杖の1フェーズ。吸収は実際に奪ったHP×吸収率の端数切り捨て。押し出しは交戦終了時に1回、斜め同距離なら横方向を優先。
- Godot 4.8 Windows ヘッドレスで変更前後とも既存戦闘47件・1,989項目、既存キャンペーン20件・1,648項目。追加16件・1,118項目。全件失敗・エラー0。第1章の既存自動試遊も1920×1080で6ターン勝利、18,542項目、マウス201・タッチ207、選択誤り0、失敗・エラー0。シーンは無変更で、同シーンの既存R03指定と操作UIは維持。新機能のUI接続とGalaxy実機確認は対象外。

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
foreach ($suite in 'run_tests', 'run_campaign_tests', 'run_official_tests') {
    & $godot --headless --path godot_project --script "res://tests/$suite.gd"
}
& $godot --headless --path godot_project --fixed-fps 12 --quit-after 5500 res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn -- --run=all --size=1920x1080
```

### 戦闘中の交換・移動後の輸送隊（2026-12-28 / Codex、開始時 e56c447）

#### Claude Code 向け UI 接続メモ

戦闘コントローラー [battle.gd](godot_project/scripts/core/battle.gd) の公開 API。全 ID は戦闘側の `String`、`to` は確定前の移動先 `Vector2i`（現在地可）、添字は0始まりの `int`。移動前に `act` を呼ばず、選択した移動先を直接渡す。

| 呼び出し | 戻り値・操作 |
| --- | --- |
| `battle.trade_partners(id, to)` | `Array[String]`。移動先の上下左右にいる生存自軍の ID。本人を除き、行動済みの相手も可。 |
| `battle.trade(id, to, ally_id, slot_a, slot_b)` | `bool`。本人・相手の順。`(i, j)` なら両スロットで交換、`(i, -1)` で渡す、`(-1, j)` で受け取る。片渡しは受け手末尾に追加。両方空・6個目・自己交換は拒否。専用装身具は対象外。 |
| `battle.equip_from(id, to, slot)` | `bool`。本人の装備可能な武器・杖を先頭に移して装備。既に先頭かつ装備中なら変更なしで拒否。 |
| `battle.can_supply(id, to)` | `bool`。主人公自身か移動先が生存主人公に隣接するとき。輸送隊が空でも預入可。 |
| `battle.supply_from(id, to, give, take)` | `bool`。本人の `inventory` と `battle.state.convoy` の添字。`(i, -1)` で預入、`(-1, j)` で引出、`(i, j)` で同じ位置に入替。 |
| `battle.supply_from(id, to, Battle.ACCESSORY, -1)` | `Battle.ACCESSORY == -2`。装身具だけを外して預入。`(-1, j)` で輸送隊の `accessory: true` を着用し、旧装身具は輸送隊に戻る。通常枠が満杯でも可。 |

- 照会は状態を変更しない。実行時にも自軍フェーズ、行動可否、経路、対象、添字と空きを再確認。`false` なら移動・消費・履歴・通知なし。従来の `battle.supply(id, give, take)` は現在地で行動終了するため、新 UI では `supply_from` を使う。
- 成功時は本人のみ `move_locked = true`、`acted = false`。移動と1操作で履歴1件。`kind` は `trade` / `supply`、`other` は相手・持ち替え時は本人・輸送隊なら主人公。`changed(events)` を1回通知し、移動した場合は `move`、次に操作（`unit / target / give / take`、品物は ID または空文字）、宝箱があれば回収の順。既存の中断保存経路を利用する。
- 成功後は双方の所持品・装備添字と輸送隊を再取得し、移動前の座標やプレビューを破棄。キャンセルでは交換画面だけ閉じる。`state.destinations(unit)` は現在地だけ。以後の交換や輸送隊も `unit.pos` を渡す。攻撃・杖は `battle.act(id, unit.pos, target, slot)`、道具は `battle.act(id, unit.pos, unit.pos, slot)`、待機は `battle.act(id, unit.pos)`。その行動で終了し、自軍フェーズ終了時にロック解除。
- 交換だけ・待機・道具で再移動なし。攻撃や杖では `preview(...).canto_area` を参照。初回交換までの移動コストと残り再移動枠を記録し、行軍の指輪や再交換で回復しない。非移動時ボーナスも移動済みなら無効。

#### 変更ファイルと検証

- `godot_project/scripts/core/` の `battle.gd`、`battle_unit.gd`、`battle_state.gd`、`battle_actions.gd`、`combat_math.gd`。新規は `godot_project/tests/run_trade_tests.gd`、`godot_project/tests/test_trade.gd` と各 `.gd.uid`。記録は `PROGRESS.md`。
- 第1章の既存 `Link` で戦闘とキャンペーンの中断ファイルを対で再開し、装身具交換の時戻し・再実行を確認。テスト内でボスを隣接・残りHP1に設定し、通常攻撃から勝利処理と拠点セーブ再読込まで実行。6人の所持品・残数・装身具と、拠点待機品を含む輸送隊が一致。キャンペーン側の修正は不要。シーン・UI、既存データと既存テストは変更なし。画面接続と実機操作は未検証。
- Windows / Godot 4.8 ヘッドレスで全4本、計94件・4,999項目、失敗0・エラー0。既存3本は変更前と同数。

| テスト | 件数 | 項目 | 失敗 | エラー |
| --- | ---: | ---: | ---: | ---: |
| `run_tests.gd` | 47 | 1,989 | 0 | 0 |
| `run_campaign_tests.gd` | 20 | 1,648 | 0 | 0 |
| `run_official_tests.gd` | 16 | 1,118 | 0 | 0 |
| `run_trade_tests.gd` | 11 | 244 | 0 | 0 |

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
foreach ($suite in 'run_tests', 'run_campaign_tests', 'run_official_tests', 'run_trade_tests') {
    & $godot --headless --path godot_project --script "res://tests/$suite.gd"
    if ($LASTEXITCODE -ne 0) { throw $suite }
}
```

## MAP_K7 (2026-12-29)

- Added an anonymous 18x14 fort battle for six allies against eleven enemies. Load BattleCore with `res://data/units_map_k7.json`. See `data/maps/map_k7.json` under godot_project for the camera and lighting notes.
- Run `& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --headless --path godot_project --script res://tests/test_map_k7.gd` from the repository root.
- Godot 4.8 passed both public-command replays at seed 71229 with six survivors and no rewind. Gate victory on turn 7 without opening the fence or chest. East ladder victory on turn 8 with the chest weapon and three enemies alive. Both cancelled the telegraphed attack by removing all three shields. Idle deployment took no damage.
- Existing suites passed (94 cases, 4999 checks, zero failures or errors). Human difficulty, alternate combat rolls and 3D visibility on devices remain unverified.

## MAP_K7 実寸 HD-2D 戦場 `map_k7_hd2d`(2026-12-30 / Claude Code、開始時 0b48d00、監督の検収待ち)

- 匿名マップ MAP_K7 を、秋の夕暮れの山間の砦としてプレイ可能にした。入口は `res://scenes/map_k7_hd2d/map_k7_hd2d.tscn`。BattleCore を `data/units_map_k7.json` で直接駆動し、新規フォルダ [map_k7_hd2d](godot_project/scenes/map_k7_hd2d/README.md) だけで完結。既存のコード・データ・シーン・アセットは変更なし。
- 移動、攻撃、杖、戦技、道具、交換、輸送隊、時戻し、危険範囲、主将の盾 3 枚と予告、勝敗、中断と再開に対応。視点は通常・見上げ・俯瞰、断面カットは自動(`H` で入切)。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --path godot_project res://scenes/map_k7_hd2d/map_k7_hd2d.tscn
```

- 自動試遊(PC 1920×1080 マウス、スマホ模擬 1872×864 タッチ)：ルート A 7 ターン、ルート B 8 ターンの勝利、道具類とも失敗 0・エラー 0。マスの選択は 34,623 点・実入力 2,764 回で誤り 0。
- GTX 960・VSync なしの平均：PC 通常 122.9 / 軽量 134.6 fps、スマホ模擬 通常 140.5 / 軽量 141.5 fps。最も重い戦闘予測中は 78〜90 fps。計測中はブラウザーが動いており、軽量 2 件は測り直した値。
- 既存テスト 5 本は失敗 0・エラー 0。スクリーンショットは `docs/screenshots/map_k7_hd2d/`(12 枚)。
- **APK v3 実機クリア合格 (`2026-12-30`, `builds/alveria_map_k7_v3.apk`, `175.51 MB`, `apksigner` v2/v3 PASS)**：書き出し版専用デッドロック（`Android_MapK7` の `scripts/presentation/*` 除外解消＋`kit.gd` / `cast.gd` の `WorkerThreadPool`×`.ctex` `get_image()` 相互待ち解消）を修正し、`--main-pack` 書き出し `.pck` 単体で Route A 7ターン勝利（`461/461` 失敗0・エラー0）を実証後、**監督の Galaxy S26 Ultra 実機で最初から最後までクリア確認 PASS！**
  - **実機フィードバック（次マップ以降へ標準化）**：①砦の外（盤面外斜面）の作り込み差を抑えるため、カメラ移動範囲を盤面寄りに締めつつ盤面外周も段々畑・岩棚・樹林・遠景で密度を揃える；②丸窓断面カットは良好だが、門や壁の裏で人が立っていない移動可能マスも薄い枠線シルエットでうっすら視認できるようにする；③今後すべての APK 納品前に `--main-pack` 実起動確認を必須化。

## 01 レオルディア王国 HD-2D 見本＆51部品キット (`biome_01_leordia_hd2d_duet`, 2026-12-30 承認)

- Claude Duet 納品の5地域目キット（24×18・3段・朝霧／昼／夕、51部品再利用キット＋別マップ実例 `kit_sample.tscn`）。Adreno GLES3 安全規約違反 0 件・起動エラー 0 件を確認し、監督により **見た目・キット・提案3ルール（川の水位変化と無傷退避／麦畑回避+10と1T1マス延焼／鍵扉・石蔵非表示と扉内敵の翌ターン行動）すべて正式承認**。
- GTX 960 実測 FPS（VSync なし）：PC 1080p 通常 **128.8〜133.2 fps**（最重の俯瞰＋増水＋麦火災 **118.7 fps**／軽量 **139.4〜152.9 fps**）、スマホ模擬 `1872×864 --mobile-test` 900p 通常 **133.1〜147.6 fps**（軽量 720p **135.9〜148.1 fps**）、`kit_sample.tscn` 通常 **130.0〜131.4 fps**（軽量 **218.5 fps**）。Galaxy S26 Ultra 実機確認は後日。

## MAP_R4 — 灌漑集落の分散防衛（2026-12-30 盤面・コア承認）

- 21×15、歩兵・騎馬10人対初期6人＋増援12人。分水施設と下流倉庫を8ターン目の敵行動終了まで防衛。いずれかの占領または主人公撃破で敗北。
- `BattleCore.new("res://data/units_map_r4.json")` で開始。`divert(id)` で移動と分水を1行動として実行。表示は `state.bases`、`state.warnings`、`state.grid.tile(pos)` を参照。美術・視認性は map_r4.json の design_notes に記載。
- 分水と増援は1ターン前に予告。水没予定地点の地上部隊は浅瀬で保護。増援は3・5・7ターンに各4人、地点が塞がれていれば再予告。出現ターンは反撃も不可。
- ルートAは分水と二手防衛、Bは無操作の水路と中央橋経由の騎兵転進。固定シード41028で両方とも全員生存、時戻しなしで勝利。西への集中は2ターン目に下流占領、両拠点の重装兵配置後の放置は6ターン目に主人公撃破で敗北。
- 実行 `& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --headless --path godot_project --script res://tests/test_map_r4.gd`
- 新規テスト（予告・占有時の安全処理・時戻し3回・隔離スロットの中断再開を含む）、MAP_K7両ルート、既存4本（94ケース・4,999チェック）がすべて失敗0・エラー0。3D表示、端末での視認性、人による難度評価、別シードは未確認。

## MAP_R4 実寸 HD-2D 戦場 `map_r4_hd2d`(2026-12-31 / Claude Code `64b7bfe` + Galaxy S26 Ultra 実機検証 PASS)

- 匿名マップ MAP_R4 を、快晴の午前の灌漑集落としてプレイ可能にした。入口は `res://scenes/map_r4_hd2d/map_r4_hd2d.tscn`。BattleCore を `data/units_map_r4.json` で直接駆動し、新規フォルダ [map_r4_hd2d](godot_project/scenes/map_r4_hd2d/README.md) だけで完結。既存のコード・データ・シーン・アセット・書き出し設定は変更なし。
- 2 拠点の枠と札、残りターン、「分水」ボタン(実行前に対象 4 マスを予告)、冠水・排水・増援の予告に対応。水面、河床の湿り、水門、予告は毎回戦闘の状態から描くため、時戻しと中断再開のあとも一致する。
- MAP_K7 実機試遊の改善 3 点を反映：書き出し版の停止防止、盤面外の作り込みとカメラ範囲の制限、民家裏の移動可能マスの薄い枠線。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --path godot_project res://scenes/map_r4_hd2d/map_r4_hd2d.tscn
```

- 自動試遊(PC 1920×1080 マウス、スマホ模擬 1872×864 タッチ)：ルート A(分水あり)・B(分水なし)とも 8 ターン防衛勝利、10 人生存。水位変化、増援、時戻し、中断再開、拠点占領の敗北、道具類を含め、失敗 0・エラー 0。マスの選択は 60,314 点・実入力 6,848 回で誤り 0、断面カットは民家裏 32 か所すべてで開く。
- 書き出した `.pck` だけを `--main-pack` で起動し、スマホ模擬でルート A・B とも失敗 0・エラー 0(PC 上での確認)。
- GTX 960・VSync なしの平均：PC 通常 106.0 / 軽量 142.2 fps、スマホ模擬 通常 123.4 / 軽量 137.1 fps。最も重い戦闘予測中は 87〜94 fps。計測中はブラウザーと別の Godot が開いていた。
- 既存テスト 6 本は失敗 0・エラー 0。スクリーンショットは `docs/screenshots/map_r4_hd2d/`(12 枚)。
- 仮の扱い：騎馬の敵は専用ドット絵がないため槍兵の絵で代用。フィンの回復は、杖の動きがないため立ち姿と光で表現。
- **APK v1 実機検証 PASS (`2026-12-31`, `builds/alveria_map_r4_v1.apk`, `177.96 MB`, `apksigner` v2/v3 PASS, `--main-pack` 647/647 PASS)**：監督の Galaxy S26 Ultra 実機にて操作感・FPS・発熱なし・8ターン防衛の難易度・中断再開すべて問題なく通過！
- **実機広角レビューによる本制作 HD-2D 視認性鉄則（全採用・`SPEC.md` へ反映済み）**：
  1. **マルチタイル建築化＆引き算の美術**：`1×1` の点在ミニチュア民家や高コントラスト畑・麦・石畳の細切れチェッカー配置を避け、街マップは `2×2` / `2×3` / L字の連結建築＋落ち着いた低コントラスト通路で動線を一目で読めるようにする（水路の縁も縁石・石段で地面へ馴染ませる）。
  2. **影の中＆建物裏のキャラ視認性**：強い日差しの影でもユニットだけ少し明るく浮かせる処理＋選択中以外の全ユニットにも建物裏シルエット透過を適用。
  3. **空中テキストピルの常時表示廃止**：`増援 あと1ターン` / `敵 T3` / `分水施設` / `下流倉庫` などの常時浮遊テキスト札は視界ノイズやキャラ顔被りの原因になるため廃止し、**床の発光紋章・四隅枠（ヤシの木等は被せない）＋3Dランドマーク（旗・天幕・水門）＋タップ時の左上情報表示** へ統一する。

## 03 リヴェルナ共和国 ＆ 自由都市ラグセリア HD-2D 見本＆63部品キット (`biome_03_riverna_hd2d_duet`, 2026-12-31 承認)

- Claude Duet 納品の6地域目キット（10地域の60%到達！24×18・3段・朝の海霧／快晴の真昼／黄金の夕凪、**63部品再利用キット** `stage/kit.gd` ＋別マップ実例『塩田と小桟橋の入り江』`kit_sample.tscn`）。
- 新黄金ルール4点（マルチタイル連結建築・引き算の美術・影中 `shade_lift`＋建物裏シルエット・常時浮遊テキスト札ゼロ）および Adreno GLES3 安全規約・デッドロック禁止（`WorkerThreadPool` 0件・`get_image` 0件・0.2MB 焼き込み水面反射）をすべて違反 0 件で実装。監督により **見た目・63部品キット・提案2ルール（両岸操作の跳ね橋／交易船の渡り板、行動終了＆無傷退避［護送章は占有拒否と併用可］）すべて正式承認**。
- GTX 960 実測 FPS（VSync なし）：PC 1080p 通常 **121.1〜153.5 fps**（軽量 **214.6〜254.4 fps**）、スマホ模擬 `1872×864 --mobile-test` 900p 通常 **165.8〜206.7 fps（max 7.28ms！）**（軽量 720p **214.0〜255.8 fps**）、`kit_sample.tscn` 通常 **121.2 fps**（軽量 **201.5 fps**）。Galaxy S26 Ultra 実機確認は後日。

## MAP_V8 港湾市街地の荷馬車護送（2026-12-31 / 論理盤面・BattleCore `a1ac47b` 独立監査＆監督承認済み）

- `BattleCore.new("res://data/units_map_v8.json")` で開始。24×15、R4と同じ地上10人、非操作の荷馬車2台、敵11人、増援なし。早朝の港町の街区、幅2マスの市場通りと跳ね橋、北の迂回路、指定桟橋、床紋章・立体目印・タップ詳細の指針は `data/maps/map_v8.json` の `design_notes` に収録。
- 章データは `objectives.victory.type="escort"`、`turns`、`goals[]`、`escorts[]`（武器IDは空、移動種別はクラス、移動量は能力値）、独立した `bridges[]`（id / lever / cells / deck、初期は上げた状態）。1台破壊または主人公撃破で即敗北。12ターン目の自軍終了時まで到着可能で、未達なら同ターン敵軍終了時に敗北。

### Claude Code 向け表示・操作API

- `battle.escort_preview()` は自軍行動後や `changed` 通知時に再取得。車ID順ではなく残り移動コストの小さい順（同値はID順）の辞書。各車の `route` は現在地からゴールまで、`path` は今回の自軍終了時に実際に通る区間（共に現在地を含む）。`to` は次の停止マス、`blocked_by` は妨害者IDか空、`paused` / `arrived` は待機・到着。後続は先頭の移動後の空きを利用。等コストの空き経路を優先し、塞がれば手前で停止、毎回再計算する。
- `battle.set_escort_wait(id, escort_id, paused, to = Grid.NONE)` で味方が車に上下左右隣接して待機（true）／進行（false）を指示。`to` 省略時は現在地。移動込み1行動。`battle.can_toggle_bridge(id, "canal")` で確認し `battle.toggle_bridge(id, "canal")` でレバーへの移動と操作を1行動で実行。橋上に誰かいると拒否。
- `state.bridges.canal` の `lever / cells / down`（trueで通行可）、`state.grid.tile(pos)`、`state.escort_goals`、`state.turn_limit`、`state.escorts[車ID]`、`state.units[車ID].pos / hp` を参照。車IDは `wagon1` / `wagon2`。未到着車は味方として被弾・回復可能で操作人数から除外。到着車はHPと座標を保持して盤外へ移るため描画には `state.deployed(unit)` を使う。
- `end_turn()` で敵行動前に車を移動し全車到着で即勝利。イベントは `bridge`（bridge, down）、`escort_order`（target, paused）、`escort`（unit, path, to, arrived, blocked_by）、`timeout`（turn）。既存の `rewind(index)` と `BattleSuspend.save/resume` を使用。橋・車の状態から経路を再構成する。

### 検証と再実行

Windows / Godot 4.8 stable headless、固定seed 81028。全7本が終了コード0、失敗・エラー・警告0。既存4本は順に1,989 / 1,648 / 1,118 / 244チェック（計94ケース・4,999チェック）、K7両ルート・R4も合格。V8は927チェック。

| V8実戦 | 結果 | 生存味方 / 残敵 | 荷馬車残HP |
|---|---|---|---|
| 跳ね橋 | 7T勝利 | 9 / 1 | 45・45 |
| 北迂回 | 10T勝利 | 10 / 2 | 45・45 |
| 味方が初手で遮断し退避 | 7T勝利 | 10 / 1 | 45・45 |

全勝利で隊長生存。無護衛で1台破壊（7T）、主人公撃破（3T）、両車待機で時間切れ（12T）。合流・先頭逆転・最終ターン同一ゴール到着は局所配置でも確認。被弾した2台の待機・橋・経路・履歴・乱数を隔離スロットから再開し、3回の時戻しと再演を照合。3D化・実機表示・人による難度評価・別シードは未確認。

リポジトリ直下のPowerShellで実行する。Godotがテスト用 `user://` に書き込める環境を使う。

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
foreach ($suite in 'run_tests','run_campaign_tests','run_official_tests','run_trade_tests','test_map_k7','test_map_r4','test_map_v8') {
    & $godot --headless --path godot_project --script "res://tests/$suite.gd"
    if ($LASTEXITCODE -ne 0) { throw $suite }
}
```

## MAP_V8 実寸 HD-2D 戦場 `map_v8_hd2d`(2026-12-31 / Claude Code `196c7c9`・PC 検収合格)

- 独立スマホ模擬実入力再検証（`--mobile-test --run=bridge`）：7T 勝利・**640/640 合格・失敗 0・エラー 0**。新黄金ルール 4 点（7 棟連結建築・引き算の濡れた石畳・常時浮遊札 0・影中浮き出し）が大幅な視認性向上を達成し PC 検収合格。
- **次マップ以降へ追加確定した鉄則⑦（南側視界確保＆手前屋根フェード）**：固定カメラ（南→北視点）では背の高い2階建て建築は北側（画面奥）や東西端へ寄せ、盤面南側（カメラ手前）には高い建物を置かず岸壁・水辺・低塀・平屋で視界を抜く。やむを得ず手前に建物がある場合は薄い幽霊透過だけに頼らず、手前屋根の自動半透明フェード＋くっきり色付きシルエット＆HPリング最前面表示で建物裏キャラの見づらさを解消する。

- 匿名マップ MAP_V8 を、雨上がりの早朝の港町としてプレイ可能にした。入口は `res://scenes/map_v8_hd2d/map_v8_hd2d.tscn`。BattleCore を `data/units_map_v8.json` で直接駆動し、新規フォルダ [map_v8_hd2d](godot_project/scenes/map_v8_hd2d/README.md) だけで完結。既存のコード・データ・テスト・シーン・アセット・書き出し設定は変更なし。
- 荷馬車 2 台は 1 マスに収まる 3D の幌荷車。車別の点線(全経路)、次回区間の実線と車輪、輪の ▶／‖／× で進行・待機・停止と HP を示す。隣の味方から待機・進行を指示し、到着すると船へ積み込んで盤外へ消える。
- 跳ね橋はレバー (8,8) から上げ下げし、3D で動く。橋の上にだれかいる間は拒否して理由を出す。
- 常時浮遊する文字札は 0。床の紋章、クレーン、旗、巻き上げ機で示し、詳細は選択時に左上へ出す。建物の裏の見せ方は、下の「建物裏の視認性」で改修した。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --path godot_project res://scenes/map_v8_hd2d/map_v8_hd2d.tscn
```

- 自動試遊(PC 1920×1080 マウス、スマホ模擬 1872×864 タッチ)：跳ね橋 7T 勝利、北迂回 10T 勝利、味方の妨害と復帰 7T 勝利、待機・進行、使用中の橋の拒否、敗北 3 種、時戻し、中断再開、道具・交換・輸送隊まで、すべて失敗 0・エラー 0。マスの選択は 91,774 点・実入力 9,437 回で誤り 0。断面は建物裏 47 か所すべてで開き、影絵も確認した。
- 書き出した `.pck` だけを `--main-pack` で起動し、スマホ模擬の 3 本が停止せず失敗 0・エラー 0(PC 上での確認)。
- GTX 960・VSync なしの平均：PC 通常 107.7 / 軽量 127.8 fps、スマホ模擬 通常 118.2 / 軽量 127.0 fps。最も重い戦闘予測中は 79〜83 fps。計測中は Steam のゲームと Antigravity が開いていた。
- 既存テスト 7 本は失敗 0。スクリーンショットは `docs/screenshots/map_v8_hd2d/`(12 枚)。
- **建物裏の視認性(2026-12-31 小改修・Claude Code `e4301f7`・独立再検証合格)**：裏に味方・敵・荷馬車が 1 体でもいる建物は、高さ 0.55 m より上が 0.35 秒で半透明になり、本来の姿が見える(`H` 入)。`H` 切では建物はそのままで、青白・赤橙・金橙の影絵に濃い縁取り。隠れた相手の足元の輪・HP・▶／‖／× は太く手前に出す。軒高は変えず、焼き直しなし。
  - **独立再監査（2026-12-31）**：全42シェーダーで `hint_depth_texture` / `hint_screen_texture` **0件**（`roof_depth.gdshader` + `roof_film.gdshader` は `map_r4_hd2d` で S26 Ultra 実機実証済みの `stencil_mode`＋標準 GLES3 深度プリパス構成で Adreno 完全安全）。`--mobile-test --run=bridge` 独立再実行：**7T 勝利・640/640 合格・失敗 0・エラー 0・誤選択 0**。
  - 隠れるマス延べ 534 か所(3 視点)とスマホ模擬 178 か所のすべてで建物が開き、`H` 切でも影絵が出る。PC の全試遊、スマホ模擬の跳ね橋・北迂回、書き出した `.pck` の `--main-pack` 起動(PC 跳ね橋、スマホ模擬 北迂回)は失敗 0・エラー 0。既存テスト 7 本も失敗 0。
  - 平均 fps(改修前 → 後、同じ日に続けて計測)：PC 通常 107.9 → 113.2、軽量 128.2 → 146.9、スマホ模擬 通常 118.3 → 133.1、軽量 124.8 → 143.7。最も遅い場面は 76〜80 → 90〜92。PC 通常で街全体を映す場面だけは 137 → 127。
- 仮の扱い：荷馬車を引く馬は、1 マスに収まらないため付けていない。
- **Galaxy S26 Ultra 実機検証 PASS（2026-12-31、`builds/alveria_map_v8_v1.apk`・`173.18 MB`・`Android_MapV8`）**：`--export-pack` → `--main-pack --mobile-test --run=bridge`（640/640 合格・エラー 0）通過後に `apksigner` v2/v3 署名済み APK を実機テスト。屋根フェード＆鮮明シルエット含む表示・操作感・全体品質すべて **監督合格**！
- **実機プレイから確定した「暗夜基準（ルナ寄りハード標準）＆反・亀戦法」難易度憲法（2026-12-31）**：
  - 現行テスト3マップは「安全検証寄り（例：MAP_V8 は味方10対敵11・全員個別待機・敵スキル/魔法/杖/増援0）」で本家『暗夜王国』より大幅に簡単だったため、今後の本編標準基準を **「ルナ寄りハード（ハード〜ルナの中間・ややルナ寄り）」** に正式確定。
  - 必須5本柱：①敵総数は味方の **1.8〜2.5倍**＋**3〜5体混合連携小隊**、②タイマン同等〜敵やや優位の数値（ブレイク・戦技・連携必須）、③**中盤〜終盤から暗夜系スキル＆妨害杖（蛇毒・切り込み・守備封じ・暗器・フリーズ杖・特効武器）解禁**、④**反・亀戦法の時間圧（タイトなターン制限、宝箱盗賊、背後予告追撃隊、敵も操作する跳ね橋・砲台等のギミック）を最重点化**、⑤難易度上昇は HP 水増しではなくスキル＆小隊密度で実装。
  - **次検証**：同じ 3D 港町舞台をそのまま使い、Codex にて **「`MAP_V8 暗夜テスト版`（敵24体・混合小隊・蛇毒/切り込み/暗器/フリーズ杖・背後予告追撃・敵の跳ね橋妨害）」** を試作し Galaxy 実機で暗夜級の手応えを検証する。

## MAP_V8 暗夜テスト版（2026-12-31 / 5633afe 基準、BattleCore・データ・自動攻略）

- `BattleCore.new("res://data/units_map_v8_conquest.json")` で開始。マップは `res://data/maps/map_v8_conquest.json`。通常版と dimensions / grid_rows / tile_legend / bridges / objectives.victory.goals / design_notes.display.landmarks / 初期味方・荷馬車配置が同一。既存ステージの焼き直しなし。シーンの読込先は通常版のまま。体感検証用の画面接続、詳細表示、実機操作や主観難度の確認は次工程。
- 10T・地上10人と荷馬車2台。通常版の能力値、seed 81028を維持。味方は特効武器・長弓・魔道書・リブロー・フリーズと必要な武器ランクを追加。敵は倉庫街4、北運河4、市場5、波止場5の混成連動小隊と追撃6の計24体。隊長は不動・盾3・隣接強化・1T予告奥義。市場隊は持ち場を中心に行動。西倉庫T3予告→T4出現→T5追撃、北運河・南路地T5予告→T6出現→T7挟撃。全員出現ターンは行動・反撃不可。

### Claude Code 向けAPI・イベント

- `unit.skill_details()` は装着順に定義のコピーを返す。新3種は `id / name / description / condition` を参照。小隊は `unit.squad` と `battle.data.chapter.squads`、増援の床予告は `state.warnings` の `area / due / unit` を使用。
- `battle.preview(...)` および `Core.Actions.forecast_from(...)` の攻撃予測で `post_combat` を参照。実行時は同じ順のイベントが `state.events` に入る。戦闘後のHPは `hp / target_hp`、座標は `end_pos / target_end_pos`。戦闘後効果は連撃でも1回のみ。敵AIの評価は既存の名目命中方式、表示予測は現在の乱数から算出。
- `poison_strike` は仕掛け側のみ。対象生存時、最大HPの20%切り捨てでHP1止め。`unit / target / amount / hp` を渡す。`seal_def` は攻守両方で相手の次の自軍フェイズ終了まで守備−4。`stat="def" / amount=4 / turns=1`、状態は `unit.timed.seal_def`。手裏剣との重複は大きい低下量を採用。
- `lunge` は隣接物理攻撃の仕掛け側のみ。両者生存・相互通行可能・護送対象と不動ボス以外で `unit / from / to / target / target_from / target_to` を1イベントで同時入替。成立時は押し出しと再移動を行わない。
- 橋の敵操作は既定false。`bridges[].enemy_operable` またはステージ定義を維持するための `bridge_rules.<橋ID>.enemy_operable` を使用（前者優先、本版は後者）。`state.bridges.canal.enemy_operable` と `unit.spawn.saboteur` を表示に使用。稼働中の工作兵が下りた空橋のレバーへ到達可能なら操作を優先し1行動消費。既存の `bridge` イベントで `unit / bridge / down=false` を通知。敵味方・車の橋上占有中は操作不可。
- 既存の時戻しと中断形式2を使用。新3スキル追加前の定義一式でもリビジョンを照合。5633afeの変更前に作成した通常版中断を新コアで読み、状態・履歴・経路・時戻し残数の一致を確認。別マップや既存スキルの変更は拒否。

### Windows / Godot 4.8 stable headless 検証

固定手順は `tests/test_map_v8_conquest.gd` の `BRIDGE_ROUTE / NORTH_ROUTE`。初期状態から実際の戦闘コマンドと敵AIで再生。両ルートでロスト0、時戻し未使用、戦技・特効・ブレイクを使用。

| 経路 | 勝利 | 生存味方 | 到着時の車HP | 敵行動後の車最低HP |
|---|---|---|---|---|
| 跳ね橋 | 8T | 10/10 | 45・45 | 28 |
| 北迂回 | 10T | 10/10 | 45・33 | 1 |

- 暗夜版751チェック。徹甲弩の通常命中は守備重装3発・魔道士2発相当。2波各3人の予告・出現・追撃、荷馬車への切り込み無効、敵の橋上げを確認。独立した局所試験で蛇毒の非致死、守備封じの期限、入替の可否、フリーズの優先、隊長奥義も検証。切り込み・敵レバー・フリーズ後の中断再開、時戻し、再実行を状態・履歴・乱数・イベント・予定経路込みで照合。
- 全8本が終了コード0、失敗・エラー・警告0。既存4本は計94ケース・4,999チェック、K7・R4・通常V8（927チェック）も変更前と同じ結果。別シード、全攻略法に対する各戦術の必須性、実機での手応えは未検証。
- **独立監査 PASS（2026-12-31）**：全 8 スイート（`run_tests`〜`test_map_v8_conquest` 751 項目）無改造再実行 **失敗 0・エラー 0**、かつ `map_v8_conquest.json` と通常版 `map_v8.json` の地形幾何（`dimensions`/`grid_rows`/`tile_legend`/`escort_goals`/`bridges`）完全一致を確認（3D 再焼き込み不要）。次工程は Claude Code による `map_v8_hd2d` 軽量接続＆ Galaxy APK 検証。

## MAP_V8 暗夜テスト版の画面接続（2026-12-31 / Claude Code・PC 検証済み、監督の試遊待ち）

- `scenes/map_v8_hd2d/` で暗夜テスト版と通常版の両方を遊べる。`scripts/core/`・`data/`・`res/`・他シーン・`export_presets.cfg` は変更なし、焼き直しなし。
- **起動**：初回は暗夜テスト版。右上の歯車 →「戦いの種類」の `通常`／`暗夜` を 1 回押すと、もう一方が 1 ターン目から始まる。引数は `--conquest` / `--normal`。中断セーブは別スロット。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --path godot_project res://scenes/map_v8_hd2d/map_v8_hd2d.tscn -- --conquest
```

- **追加した表示・演出**：予測の戦闘後効果（蛇毒・守備封じ・切り込み）、実行時の毒・守備低下・同時入替、フリーズの「移動不可」、詳細画面の小隊名・能力説明・橋工作兵、レバーの「敵も橋を上げられる」、敵の橋上げと経路の即時更新、増援の床枠と左上情報、隊長の構えと奥義。盤面の浮遊文字札は 0。
- **敵の絵**：新兵種は既存の帝国兵 7 種へ割当（弩兵＝弓兵、忍び＝剣士、闇術師＝魔道士、騎士＝槍兵、隊長＝将軍）。全 24 体の表示と動作 4 種の欠けなし。
- **途中で見つけて直した不具合**：版の切替直後のエラー、フリーズの杖の予測で止まる不具合、移動先を決めたあと離れた味方にリブローが届かない操作（通常版にも効く）。

| 自動試遊（実入力） | PC 1920×1080 | `--mobile-test` 1872×864 |
|---|---|---|
| 暗夜 跳ね橋 8T 勝利 | 958・失敗 0 | 958・失敗 0 |
| 暗夜 北迂回 10T 勝利 | 1,149・失敗 0 | 1,149・失敗 0 |
| 暗夜 戦闘後効果・フリーズ・敵の橋上げ・奥義・時戻し・中断再開 | 252・失敗 0 | 252・失敗 0 |
| 暗夜 増援・時戻し・中断再開・版の切替 | 379・失敗 0 | 379・失敗 0 |
| 通常版の既存試遊（跳ね橋 640、北 869、道ふさぎ 668、指示 178、敗北 67・57・125、道具 397） | 失敗 0 | 失敗 0 |

- 通常版の「マスの選択」と「建物の裏」も失敗 0（建物の裏のスマホ模擬は通常視点のみ）。建物の裏の試験は丸め誤差で 1 項目落ちることがあり、変更前の版でも再現したため、試験側の判定だけ直した。
- 既存テスト 8 本は失敗 0。写しから書き出した `.pck`（203 MB）の `--main-pack` 起動は、暗夜 4 本・通常 2 本とも失敗 0・エラー 0。
- FPS（GTX 960、VSync なし）：暗夜 PC 90〜97、通常 PC 100〜120、スマホ模擬は暗夜 111・通常 140。暗夜 PC の 5 回中 3 回で 224〜337 ms の長いコマが出た。続く 2 回では出ず、原因は未特定。
- **未確認**：暗夜テスト版の Galaxy S26 Ultra 実機、暗夜入りの APK、人が遊んだときの手応え。`Android_MapV8` の除外設定には、あとから増えた `scenes/biome_06_sylvarain_hd2d_duet/*`（46.50 MB）が入っていない。APK を作る前に足すと容量を抑えられる。
- 画面写真は `docs/screenshots/map_v8_hd2d/13`〜`22`。詳細は `scenes/map_v8_hd2d/README.md`。

## 06 シルヴァレイン王国 HD-2D 見本＆60種部品箱（2026-12-31 / Claude Duet・監督承認 7/10地域目＝70%完了！）

- `godot_project/scenes/biome_06_sylvarain_hd2d_duet/`（94 ファイル・46.50 MB）：`biome_06_sylvarain_hd2d_duet.tscn`（「月白の石環と古樹の浅瀬」24×18・3段）＋ `kit_sample.tscn`（「森の古門の防衛路」）＋ **60種再利用キット（`stage/kit.gd`）**。
- 新・立体樹冠（`lump()` + `tuft()`）により近景見上げでも板感ゼロ。5大黄金ルール＋南側視界確保＋Adreno 安全規約＆デッドロック防止（`hint_depth/screen_texture` 0、`WorkerThreadPool` 0、`get_image()` 0、外部依存 0、Tripo 重複 0）を完全遵守。
- GTX 960（VSync なし）：PC 1080p 通常 **91.0〜95.7 fps**（軽量 **155.6〜161.1 fps**）、スマホ模擬 `1872×864` 900p 通常 **118.9〜127.7 fps（最大 11.34 ms！）**（軽量 720p **151.8〜162.0 fps**）、`kit_sample` **97.7 / 154.1 fps**。
- **承認ルール2種**：①湿原の氷結（氷魔法で 26 マスを 3T 凍結→ひび→解凍、移動コスト 1、解凍時無傷退避）、②霧払いの結晶灯と根の隠し橋（敵味方操作可・行動終了、霧を払い西岸→聖域の歩兵専用 3 マス根橋を開閉、全 6 状態で閉じ込め 0）。

## 04 グランフェルド連邦 HD-2D 見本＆60種部品箱（2027-01-01 / Claude Duet・監督承認 8/10地域目＝80%完了！）

- `godot_project/scenes/biome_04_granfeld_hd2d_duet/`（94 ファイル・51.19 MB）：`biome_04_granfeld_hd2d_duet.tscn`（「渓谷石橋と工兵砦」24×18・3段）＋ `kit_sample.tscn`（「峠の関と石切り場」）＋ **60種再利用キット（`stage/kit.gd`）**。
- 4 つの描画最適化（不透明コア立体針葉樹・窓開き時限定カットシェーダー切替・軽量凹凸読取・水面付近限定計算）により、5大黄金ルール＋南側視界確保＋Adreno 安全規約＆デッドロック防止（違反 0・外部依存 0・Tripo 重複 0）を守りつつ前作比約 2 倍の高速化を達成。
- GTX 960（VSync なし）：PC 1080p 通常 **147.2〜179.8 fps**（軽量 **250.0〜291.8 fps**）、スマホ模擬 `1872×864` 900p 通常 **212.8〜242.2 fps（最大 5.20 ms！）**（軽量 720p **259.3〜293.9 fps**）、`kit_sample` **160.0 / 266.7 fps**。
- **承認ルール2種**：①落石止め（敵味方操作可・行動終了、岩を落として本道 8 マスを封鎖する代わりに砦直通の歩兵専用 2 マス斜面を開通、退避無傷）、②踏み車の昇降台（作業場高さ 0 ↔ 稜堡高さ 2 を騎兵含む乗員ごと昇降、操作者は同乗不可、全 4 状態で閉じ込め 0・落下即死なし）。

リポジトリ直下のPowerShellで再実行する。

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
foreach ($suite in 'run_tests','run_campaign_tests','run_official_tests','run_trade_tests','test_map_k7','test_map_r4','test_map_v8','test_map_v8_conquest') {
    & $godot --headless --path godot_project --script "res://tests/$suite.gd"
    if ($LASTEXITCODE -ne 0) { throw $suite }
}
```

## 2027-01-01 全章共通 BattleCore — 名目命中予測と単独装備（Claude Code 引き継ぎ）

`SPEC.md` の `f18479e` に準拠。第1章を含む全章で共通の `res://scripts/core/battle.gd` を使う。

### 予測パネルと攻撃順

- `battle.preview(id, to, target, slot = -1, art = "", canto = Grid.NONE, nominal = true)` と `Actions.forecast_from(state, unit, to, target, slot, art_id = "", nominal = true)` は命中率が正なら全弾命中・非必殺、0% は外れで計算する。互換引数に `false` を指定しても乱数は読まない。実戦の命中・必殺・HP・演出は `act()` 確定後の `state.events` と実状態から取得する。
- 右パネルは `plan.can_reply` を確認し、`plan.counter.damage / hit / crit / follow` を使う。名目上の先制撃破などで `countered == false` でも、`can_reply && attack.hit < 100` なら「外した場合の反撃」として表示できる。攻撃順は `countered` と `counter.strikes` を使う。リスクだけの反撃は `strikes = []`、`total = 0` で HP に加算しない。射程外・丸腰・既にブレイク中・初撃で確実にブレイクする場合などは反撃欄を空にする。

### 「持ち物」から待機する手順

- 行動可能なら隣接者や消耗品の有無にかかわらず「持ち物」を開ける。仮選択は UI 側に保持し、`battle.preview(id, to, Grid.NONE, slot)` で確認する。「戻る」は仮選択を破棄するだけで移動・装備・履歴・時戻し回数は不変。待機確定時だけ `battle.act(id, to, Grid.NONE, slot)` を呼ぶ。移動、装備、待機で履歴は1件。
- 待機の `plan.slot` は入力値を維持する。`-1` は装備と並びを維持、`0` 以上は元の所持枠の武器を先頭に移して `equipped = 0`、`Battle.UNEQUIP`（`-3`）は並びを維持して `equipped = -1`。`Battle.ACCESSORY`（`-2`）は輸送隊用。先頭移動後は所持枠を再取得する。消耗品は従来の `act(id, to, to, item_slot)` を使う。
- 移動を確定して行動を残す場合だけ `battle.equip_from(id, to, slot)` を使う。武器枠または `Battle.UNEQUIP` を渡す。変更なしは `false`。成功時はその場でも `move_locked = true`、`acted = false`。交換・輸送隊の確定後も移動先は現在地に固定。丸腰から攻撃するには武器枠を明示する。装備可能な武器を持ちながら外している場合は宝箱・交換・輸送隊でも丸腰を維持する。
- 丸腰は反撃・通常ブレイクなし。特効ダメージは有効。中断は既存の形式2と同じ保存項目を使う。コマンド定数 `-3` は装備値に保存しない。

### 検証

直上の PowerShell で Windows / Godot 4.8 stable headless を実行。8本とも終了コード0、失敗・エラー・警告各0。初回のサンドボックス内では証明書ストアと `user://` 保存が失敗したため、変更前後とも通常権限で検証した。

| スイート | 結果 |
| --- | --- |
| `run_tests` | 48件 / 2,014検証。第1章はマウス・タッチ入力の両方で5ターン勝利 |
| `run_campaign_tests` | 20件 / 1,648検証 |
| `run_official_tests` | 16件 / 1,307検証。16シードで予測不変、外れ・通常命中・必殺の実戦再現 |
| `run_trade_tests` | 14件 / 324検証。単独持ち替え・丸腰待機、敵AIと実反撃、再開と時戻しを比較 |
| `test_map_k7` / `test_map_r4` | K7 は7・8ターン、R4 は両経路8ターン勝利 |
| `test_map_v8` / `test_map_v8_conquest` | 922検証 / 816検証。両マップとも橋・迂回の両経路で勝利 |

固定シード0の命中62%で、予測は11ダメージ・敵HP 0、実戦は2RN [83, 83] で外れて敵が反撃・追撃。中断再開後の時戻しから同じ入力で乱数・イベント・状態が一致。乱数生成器を外しても予測可能。第1章の操作テストは4ターン目の手斧の先頭移動を反映し、5ターン目に鉄の斧を新しい枠から選択する。シーン・データ・アセット・書き出し設定は変更なし。新しいパネルとメニューの接続・Galaxy 実機確認は今回の範囲外。

## 2027-01-02 MAP_V8 の戦闘予測と「持ち物」（Claude Code・監督の検収待ち）

`2d29139` の共通コアを `godot_project/scenes/map_v8_hd2d/` の画面につないだ。コア・データ・焼き込み済み素材（`res/`）・他シーン・`export_presets.cfg` は変更なし、3D の再焼き込みもなし。

- **予測**：矢印と HP バーは当たった場合の値。当たれば反撃されないが、外すと反撃される相手には、右パネルに琥珀色で「外した場合の反撃」（ダメージ・命中・必殺・×2）を出す。矢印と HP には足さない。丸腰は予測・詳細・情報帯とも「装備なし」。
- **持ち物**：「道具」を置き換えた。品物を持つ行動可能な味方なら単独で開け、「装備する」「装備を外す」「使う」を選べる。移動確定前は仮装備で、「待機」で移動と 1 つの履歴に確定、「戻る」で移動ごと取り消す。交換・輸送隊の後は現在地のまま変更する。時戻し履歴は「装備を外して待機」などと表示。
- **決めたこと**：交換画面の「装備する」も、移動確定前は仮装備にそろえた。仮装備のまま橋・荷馬車・交換・輸送隊・「使う」に進むと、仮装備だけを取り消して知らせる。
- 起動：`& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --path godot_project res://scenes/map_v8_hd2d/map_v8_hd2d.tscn -- --conquest`（通常版は `--normal`）。
- **検証**：新しい実入力試遊 `--run=nominal`（82 項目）・`gear`（161）・`bare`（120）が、暗夜・通常 × PC 1920×1080・スマホ模擬 1872×864 の全 12 本で失敗 0・エラー 0。既存の自動試遊と 8 スイートも失敗 0・エラー 0。写しから書き出した `.pck`（155 MB）の `--main-pack` 起動は暗夜 7 本・通常 5 本とも失敗 0・エラー 0。
- 通常版の試遊結果は、コア更新で敵の選ぶ手が変わり、生存が跳ね橋 9 → 8 人、北の迂回 10 → 9 人になった（画面なしのテストでも同じ差）。
- **未確認**：Galaxy S26 Ultra 実機、APK、人が遊んだときの手応え、今回の版の FPS。
- 画面写真は `docs/screenshots/map_v8_hd2d/23`〜`31`。詳細は `scenes/map_v8_hd2d/README.md`。
- **Galaxy S26 Ultra 用 APK v2 実機検証 PASS（2027-01-02、`builds/alveria_map_v8_conquest_v2.apk`・`173.28 MB`・`version/code=3`）**：`--export-pack` → `--main-pack --mobile-test --conquest` にて `nominal`（82/82）・`bare`（120/120）失敗 0・エラー 0、`apksigner` v2/v3 署名 PASS・`project.godot` 差分 0 復元。監督による Galaxy S26 Ultra 実機にて名目予測＆統合「持ち物」（単独持ち替え・丸腰待機）の正常動作を確認 PASS！

## 08 アルタン草原連合 HD-2D 見本＆69種部品箱（2027-01-02 / Claude Duet・監督承認｜🎉 全大陸バイオーム 100% コンプリート！！）

- `godot_project/scenes/biome_08_altan_hd2d_duet/`（99 ファイル・39.03 MB）：`biome_08_altan_hd2d_duet.tscn`（「大草原の白馬営と浅瀬の渡し」24×18・3段）＋ `kit_sample.tscn`（「夏営地の水場と車陣」）＋ **69種再利用キット（`stage/kit.gd`）**。
- グランフェルド版 4 最適化＋不透明クッション＆少数穂板（マス表示時に自動で草が伏せる `duck_grass`）、5大黄金ルール＋南側視界確保＋Adreno 安全規約＆デッドロック防止（違反 0・外部依存 0・Tripo 重複 0）を完全遵守。
- GTX 960（VSync なし）：PC 1080p 通常 **114.3〜174.0 fps**（最重の俯瞰＋野火炎上中でも **114.3 fps / 最大 9.41 ms**、軽量 **190.3〜274.4 fps**）、スマホ模擬 `1872×864` 900p 通常 **151.8〜223.3 fps（夕陽＋野火で最大 7.66 ms！）**（軽量 720p **196.4〜269.4 fps**）、`kit_sample` **115.3 / 203.6 fps**。
- **承認ルール2種（約16,000通り検証・閉じ込め0）**：①穂草の野火（回避+15、風下2・横1マス/T延焼、風下3マス煙の弓魔命中-20提案、馬防柵を焼き落とし4マス新ルート開通、旗・草波・煙で風向き伝達）、②白馬の早駆け（敵味方操作可・行動終了、群れが浅瀬を渡り2列幅で歩兵退避＆次T移動-2提案［騎兵無効］＋穂草を踏み倒して防火帯化！）。本番微調整メモ：夕方の浅瀬は少し青緑寄りに調整可、穂草色も少し黄緑寄り可。

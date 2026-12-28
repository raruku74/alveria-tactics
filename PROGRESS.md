# Alveria Tactics — Project Progress (`PROGRESS.md`)

Last Updated: `2026-12-23`

## Current phase — Phase 1.5, Chapter 1 playable on the 3D diorama (awaiting Director review)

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

- [x] **Tripo 3D Priority-S Chapter 1 Prop Set 100% Complete (`2026-12-23`, 25 GLBs total in `godot_project/assets/props/`)**: All 18 Priority-S props (`#08`–`#25`) plus initial 7 (`#01`–`#07`) are ready on disk, including the final 8 dressing/lighting props (`prop_bridge_lamp_pillar_01.glb`, `prop_frame_ruin_corner_01.glb`, `prop_wall_torch_01.glb`, `prop_wooden_hoist_01.glb`, `prop_barrel_cluster_01.glb`, `prop_crate_sack_stack_01.glb`, `prop_weapon_rack_01.glb`, `prop_battle_debris_shields_01.glb`)
- [x] **Protagonist Elias Lindenfeld Production Unit Assets Approved & Synced (`2026-12-23`)**:
  - Transparent portrait cutout verified (`tools/cutout_portrait.py` -> `godot_project/assets/portraits/elias_default.png`, `683×1024`, zero white halo/pockets)
  - Official `64×64px` pixel animation pack extracted (`tools/extract_elias_anims.py`, `0.00%` leak, ground-locked `foot_y=60`) and exported to `godot_project/assets/sprites/elias/`: `elias_ref1_se.png`, `elias_idle_se_4f.png` / `_8f.png`, `elias_walk_se_4f.png` / `_8f.png`, `elias_attack_se_4f.png` (pure steel blade, zero baked slash arcs for `Trail3D`), and `elias_sprite_meta.json` (1-frame `Down` deferred)
  - Synced to Notion Master Note & `SPEC.md`. Next: **Phase 1.5 Integration** (connect Codex Phase 1 core battle engine into Claude Code's 3D `ch01_diorama`, wire Elias real sprites + portrait, and upgrade river water shader & lighting contrast)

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
  - **要対応**：`export_presets.cfg` の `Android_Ch01` が `scripts/campaign/*` を除外している。APK を作る前に外す
  - 未確認：Galaxy S26 Ultra 実機。成長率・経験値・所持金・報酬・品揃えは仮の数値。スキル効果と転職後のドット絵は未対応
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 23〜31

- [x] **第1章 縦貫デモの UX 仕上げ：ユニット詳細・新商店・成長方式の移設 (`godot_project/scenes/ch01_playable_hd2d/`, `2026-12-27`, 監督の試遊待ち)** — guide: [README](godot_project/scenes/ch01_playable_hd2d/README.md)
  - 戦闘：情報帯か「詳細」（I / X）で敵味方のユニット詳細シート。前後切り替え、味方の成長率タブ、敵将の盾と予告技
  - 商店：お届け先（6人＋輸送隊）、種類の絞り込み、縦スクロール一覧、装備後の比較。仲間へ直接購入し、満杯・道具・離脱時は事前に案内して輸送隊へ送る
  - 成長方式：拠点メニューから外し、新しい記録の古地図で選択。成長率は部隊編成と詳細シートで確認
  - Launch: `Godot_v4.8-stable_win64.exe --path godot_project res://scenes/ch01_playable_hd2d/ch01_playable_hd2d.tscn`
  - 検証：回帰 47/1,989 と 20/1,648、実入力の通し 1920×1080（17,591）と 1872×864 `--mobile-test`（17,567）、敗北・中断再開・記録消去と固定成長を両サイズ、すべて失敗0・エラー0。平均 81.4 fps / 115.7 fps、16.7ms超 0（GTX 960）
  - 未確認：Galaxy S26 Ultra 実機（スマホの結果は PC での模擬）。今回の変更を入れた APK は未作成
  - Screenshots: `docs/screenshots/ch01_playable_hd2d/` の 32〜44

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

### 石橋の騎乗演習（2026-12-28 / Codex）

- [独立ラボ](godot_project/scenes/mount_lab_codex/mount_lab.tscn) を Godot 4.8 で F6。1〜6 で選択、Space で攻撃、M で移動、H で高さ、R で反転、S で 0.35 倍、W で翼補助、L で軽量、D で昼夕、軍馬では C でセリアとエリアスを交代。横画面タッチにも対応。
- 鞍と腰を全6種・3モーション・14コマ・左右で照合。攻撃の7番と騎手の2番を同期し、既存の武器軌跡・火花と 0.05 秒の停止を再生。[体格比較](docs/screenshots/mount_lab_codex/scale.png)・[翼の比較](docs/screenshots/mount_lab_codex/wings.png)・[連続コマと GIF、検証手順](godot_project/scenes/mount_lab_codex/README.md)。
- GTX 960、標準、VSync・上限解除、予熱後に全種の攻撃と移動を実測。1920×1080 は 298.22 fps、1872×864 の PC スマホ模擬は 419.45 fps。各 7,186 項目で失敗・エラー・警告 0。戦闘 47 件・1,989 項目、キャンペーン 20 件・1,648 項目も失敗・エラー 0。
- 配備済みの未追跡素材に依存。Galaxy 実機、物理タッチ、出音の聴取は未確認。独立シーンのみで本編への接続は行っていない。

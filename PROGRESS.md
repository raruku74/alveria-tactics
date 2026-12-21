# Alveria Tactics — Project Progress (`PROGRESS.md`)

Last Updated: `2026-12-21`

## Current Phase: Phase 0 — Environment & Foundation Setup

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
- [ ] **HD2D-PhaseB (Implemented — Awaiting Approval)**: Ported renderer-independent screen-space HD-2D post-processor (`hd2d_post_process.gdshader` + Inspector-exposed `HD2DPostProcessor` with Tilt-Shift DoF, Warm Bloom, Vignette, Color Grading, Low-Spec toggle, Space A/B compare)

### Next Up (Phase 0 Remaining)
- [ ] Run Godot 4.8 built-in Android SDK Manager (install `java-sdk-17`, `android-sdk`, `debug.keystore` + `4.8.stable` export templates) and verify `prop_inspection_lab.tscn` APK on Galaxy S26 Ultra
- [ ] Connect GitHub Private repo remote (`origin`) and push `main`
- [ ] **Tripo 3D Pro Asset Sprint (Pro 3,000 cr by `2027-01-17`)**:
  - Continue through `docs/alveria_prop_master_list.md` (`#08`–`#60`, 53 props remaining) using unified `H3.0 (30 cr)` mode & 35–45° oblique reference art

### Upcoming (Phase 1 — Codex Handoff)
- [ ] Hand off to Codex 6.3 Astra Ultra using the prompt in `docs/android_apk_setup_and_phase1_handoff.md` to implement core SRPG battle vertical slice (`scripts/core/` separated from `scripts/presentation/`, 100% data-driven `data/` JSON) for Chapter 1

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

### Next Up (Phase 0 Remaining)
- [ ] Connect GitHub Private repo remote (`origin`) and push `main`
- [ ] Configure Godot 4.8 built-in Android SDK Manager & verify blank horizontal APK on Galaxy S26 Ultra
- [ ] **Tripo 3D Pro Asset Sprint (Deadlines: 105 cr by `2027-01-01`, Pro 3,000 cr by `2027-01-17`)**:
  - Generate & inspect 2 low-poly `.glb` prototype props (`prop_lantern_post_01.glb` + `prop_wooden_barricade_01.glb`) using the Image-to-3D reference illustrations & `docs/tripo3d_prototype_guide.md`
  - Batch-generate 50-60 diorama props & faction landmarks into `assets_raw/tripo_3d/` before `2027-01-17`

### Upcoming (Phase 1 — Codex Handoff)
- [ ] Initialize main Godot 4.8 project in `godot_project/` (`gl_compatibility`, landscape 16:9, PC mouse + Android touch)
- [ ] Implement core SRPG battle vertical slice (`scripts/core/` separated from `scripts/presentation/`) for Chapter 1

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

### Next Up (Phase 0 Remaining)
- [ ] Connect GitHub Private repo remote (`origin`) and push `main`
- [ ] Configure Godot 4.8 built-in Android SDK Manager & verify blank horizontal APK on Galaxy S26 Ultra
- [ ] **Tripo 3D Pro Asset Sprint (Pro 3,000 cr by `2027-01-17`)**:
  - Finalize 50-60 diorama props & faction landmarks checklist (Standard Quad vs H3.0 split) and batch-generate into `assets_raw/tripo_3d/` before `2027-01-17`

### Upcoming (Phase 1 — Codex Handoff)
- [ ] Initialize main Godot 4.8 project in `godot_project/` (`gl_compatibility`, landscape 16:9, PC mouse + Android touch)
- [ ] Implement core SRPG battle vertical slice (`scripts/core/` separated from `scripts/presentation/`) for Chapter 1

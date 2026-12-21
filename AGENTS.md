# Alveria Tactics — AI Collaboration & Engineering Rules (`AGENTS.md`)

This project (`D:\alveria-tactics`) is a personal-play **HD-2D Tactical SRPG** built with **Godot Engine 4.8 (Standard / GDScript)** targeting both **PC (Windows)** and **Android landscape (Galaxy S26 Ultra)**.

> **Master Source of Truth (Planning)**: Notion page `HD-2D タクティクスRPG 制作マスターノート（個人開発）`.
> **Spoiler Protection**: NEVER read, summarize, or expose the private Notion subpage `【秘匿】ストーリー` unless the user explicitly asks to open it.

---

## 1. Local Toolchain (Installed & Verified)

- **Godot Engine**: `D:\tools\godot-4.8\Godot_v4.8-stable_win64.exe` (`4.8.stable`, Standard / GDScript, MIT License)
- **Git**: `C:\Git\cmd\git.exe` (`2.55.0`)
- **Python**: `Python 3.13` with `Pillow` & `NumPy` installed
- **Installed Agent Skill**: `.agents/skills/nb3-pixel-character-craft` (Nano Banana 3 true-pixel character sprites, CC0 mannequins, Python extract/assemble tools)
- **HD-2D Reference Repo**: `reference/hd2d-nano-banana-3-pipeline` (Godot 4 HD-2D shaders: Sharp-Bilinear, 3-step normal relighting, tilt-shift DoF, water reflection, 3D mist, lantern cones, grounded cast shadows, opaque depth-cutout Z-sort fix)
- **PC Specs**: Intel Core i7-6700K / 24 GB RAM / NVIDIA GeForce GTX 960 (Windows)
- **Mobile Target**: Samsung Galaxy S26 Ultra (Snapdragon 8 Elite Gen 5 / Adreno 840, horizontal landscape touch UI, direct APK sideload)

---

## 2. 4-Member Studio Role Split

- **User**: Producer / Director (final decisions, playtesting on PC & Galaxy S26 Ultra)
- **ChatGPT (チャッピー)**: Story, worldbuilding, nations, history, dialogue drafts
- **Antigravity / Gemini 4 Neon (XHigh)**: Art direction (portraits, `nb3-pixel-character-craft` pixel pipeline), Tripo 3D prop curation, HD-2D shaders & combat VFX tuning, architecture & `SPEC.md` curation, design review
- **Codex 6.3 Astra Ultra (persistent)**: Lead Programmer — core SRPG battle engine (grid, A*, range, combat formulas, 2RN, hybrid Break, AI, Turn Rewind, save/load, data-driven JSON/Resource loaders, PC mouse + Android touch UI, automated headless tests)

---

## 3. Non-Negotiable Engineering Rules

1. **GDScript Only (Typed)**: Always use static type annotations (`var hp: int`, `func calc_damage(...) -> int`) in Godot 4.8 GDScript. Do NOT introduce C# / .NET dependencies.
2. **Renderer**: Target `gl_compatibility` (or `mobile`) so both the GTX 960 PC and Galaxy S26 Ultra run smoothly at 60 FPS with zero Vulkan/driver surprises.
3. **Strict Logic / Presentation Separation**:
   - Put pure battle rules, grid math, combat forecasts, Break/Shield state, AI scoring, Turn Rewind command history, and growth calculations in `godot_project/scripts/core/` with **zero dependency on 3D nodes, VFX, or UI**.
   - Put 3D diorama rendering, `Sprite3D` animation, shaders, camera zoom, `Trail3D`, and `GPUParticles3D` in `godot_project/scripts/presentation/` and `godot_project/scenes/`.
4. **100% Data-Driven Content**:
   - Jobs, characters, weapons/tomes/staves, combat arts, skills, nations, support conversations, and stage maps MUST live in structured data files (`godot_project/data/` JSON or Godot `.tres` Resources), never hardcoded into battle logic.
5. **Relay Workflow & Git Safety**:
   - Never have Antigravity and Codex edit the same files concurrently.
   - Commit cleanly to Git before handing off between agents, and update `PROGRESS.md` at the end of every work session.
6. **Godot 4 Cutout Z-Sort Rule (Critical)**:
   - For all 2D `Sprite3D` / cutout cards in 3D HD-2D scenes, NEVER assign `ALPHA = 1.0` in spatial cutout shaders (which pushes meshes into the transparent queue and breaks Z-sorting). Use `if (alb.a < 0.5) discard;` with `depth_draw_opaque`.
7. **3D Props (Tripo 3D — Official Production Standard)**:
   - Keep characters strictly 2D pixel-art `Sprite3D`.
   - Use Tripo 3D `.glb` meshes strictly for low-poly 3D diorama props & landmarks stored in `assets_raw/tripo_3d/` (raw masters + `refs/` Image-to-3D concept art) and imported into `godot_project/assets/props/`.
   - **Generation Tier Split**:
     - **Standard Quad Low-Poly (~80–85% of props)**: General battlefield & town props (`~3,500–4,000 tris`, ~400–500 KB, single `1024×1024` BaseColor texture).
     - **H3.0 / HD Quad (~15–20% of props)**: Hero props, interactive objects (chests, altars, thrones), and major faction landmarks (gates, statues, great trees, siege engines) where close-up combat zoom benefits from `Normal` map relief (`~3,500–4,500 tris`, ~1.2–1.5 MB).
   - **Godot 4.8 HD-2D Matte Material Override (Mandatory)**:
     - Never leave raw Tripo PBR metallic/roughness untouched in twilight `gl_compatibility` scenes (raw metallic turns black under dark sky & causes specular glare).
     - Apply uniform HD-2D matte override on all imported Tripo props: `metallic = 0.0`, `metallic_texture = null`, `roughness_texture = null`, `roughness = 0.86` (`0.86–0.88`), `metallic_specular = 0.18`, and for H3.0 keep `normal_scale = 0.55`.
   - **Grid & Grounding Standard**: `1 tactical tile = 1.0 m × 1.0 m`, bottom-center grounded at `Y min = 0.0`, front facing `+Z`.

---

## 4. Folder Layout

- `godot_project/` — Main Godot 4.8 game project
- `assets_raw/maps/` — Official world map master (`alveria_world_map_v4_master.jpg`, keep unedited!)
- `assets_raw/portraits/` — Character watercolor/painterly portraits (raw masters)
- `assets_raw/sprites/` — Raw NB3 sprite sheets before Python extraction
- `assets_raw/tripo_3d/` — Downloaded low-poly `.glb` map props & landmarks from Tripo 3D
- `docs/` — Supplementary specs, prop checklists, character sheets
- `tools/` — Custom Python helpers (palette locking, sprite/prop batch tools)
- `reference/` — External reference repos (gitignored)

---

## 5. スマホリモート運用ルール (Mobile Remote Workflow — Mandatory)

- **リモート操作前提**: ユーザーはスマホ（Galaxy S26 Ultra）からリモートで Antigravity を操作している。
- **プロンプトは必ずチャットにも直接貼る**: Tripo 3D や Nano Banana 3（NB3）などで使うプロンプトは、ファイルに保存するだけでなく、**毎回チャット上にもそのままコピーできるコードブロックで貼る**こと。
- **画像は必ず画面から確認・保存できる形で出す**: スマホから Tripo 3D にアップロードする用の見本イラストや、確認用レンダリング画像を作成した時は、**必ずチャットまたは UserFacing アーティファクトに画像を埋め込んで表示する**こと（アーティファクトに埋め込む場合は必ずアーティファクトディレクトリ配下にコピーしてから絶対パスで埋め込む）。

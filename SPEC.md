# Alveria Tactics — Core Game Specification (`SPEC.md`)

Last synced from Notion Master Note: `2026-12-29`

> Note: Numeric tables marked `(provisional)` will be re-balanced after final chapter count, map scale, and recruitment pacing are locked in with the Story team.

---

## 1. High-Level Pillars

- **Visuals (Upgraded `2026-12-26` Official Standard — True 1080p HD-2D)**: *Octopath Traveler II* / *Triangle Strategy* authentic HD-2D aesthetic — **native Full-HD (`1080p`) 3D monumental architecture & environments** (Godot 4.8 `gl_compatibility`, baked ray-traced lighting + realtime sun shadows, no 270p world downscaling, no chunky 1px 3D black outlines) × **crisp nearest-neighbor true-pixel 2D characters (`64×64` heroes / `128×64` wide enemies)** × painterly watercolor portraits.
  - **Anti-Miniature Monumental Scale**: Logical grid stays `1 tile = 1.0m, 1 step = 1.0m`; character visual height is locked at **~`1.0m` across ALL zoom levels** (never inflated in wide view) while architecture scales to true monumental proportions (5m gates, 8–15m towers, 7.8m Great Torii, 6.4m shrines, deep gorges/seas extending past map borders).
  - **Anti-Standee Grounding & Auto-Cutaway**: Deep foot contact shadow (AO) + directional sun shadow + ambient/furnace/lantern light tinting on sprites (zero floating outline when visible; subtle occlusion silhouette only when behind walls). Tall foreground gates/furnaces use **automatic architectural cutaway (`H`)** during tile overlay or interior control.
  - **Default Quality Profile & Mobile Graphics Standard (Verified on PC GTX 960 & Real Galaxy S26 Ultra `2026-12-27`)**:
    - **PC (`1920×1080`)**: Default `MSAA 2×`, `2048` shadow atlas, moderate reflection resolution (`80–120+ FPS` on GTX 960) + Low-Spec (`L`) toggle.
    - **Android / Galaxy S26 Ultra (`3120×1440` OLED / Adreno 840 — Proven `84–120 FPS` zero-glitch on APK v2)**:
      - **3D Internal Resolution**: Default **`900p`** (`1950×900` = 312 PPI Retina, 61% pixel reduction) with user setting **`高画質 1080p / 標準 900p / 省電力 720p`**; **2D UI, text & portraits ALWAYS stay native `3120×1440`**.
      - **FPS Cap**: Default **`60 FPS`** on mobile (keeps GPU half-idle for cool thermals & battery) + optional `120 FPS` setting.
      - **Adreno GLES3 Safe Shader Law (Mandatory for all future 3D maps)**: Set `world.msaa_3d = MSAA_DISABLED` on Android `SubViewport`s; **NEVER use `hint_depth_texture` or `hint_screen_texture`** on Android (avoids Adreno mid-frame FBO copy & GMEM depth-wipe bug); use native **`Environment.BG_SKY` (`shader_type sky`)** for sky domes; use `2048` shadow atlas (`1024` low), disable shadows on far off-board background meshes, and `1/3` scale planar water mirrors. *(Supersedes earlier `270p PixelGrid` miniature-diorama standard `765b5e7`.)*
- **Camera & Battle View**: Fixed-angle perspective 3D camera (`FOV ~36°`, playfield razor-sharp with blur/haze restricted strictly to distant background beyond the playfield; pan/zoom + combat camera zoom-in, NO 360-degree rotation). Map-native combat (no separate FE battle scene) with 3-tier combat VFX.
- **Target Difficulty**: Hardcore tactical puzzle difficulty comparable to (or slightly below) *FE Fates: Conquest* / *Thracia 776*. Full information transparency; NO hidden stats, NO unfair blind-kill traps, NO lazy stat-bloat tuning.
- **Campaign Loop**: Linear high-difficulty campaign (no grinding / no free skirmish maps; estimated 20-30 chapters + optional Gaiden / character maps; final chapter target **Lv35-40**). Between chapters: Camp/Hub screen (5-layer HD-2D backdrop), Battle Prep, Armory/Shop, Convoy, Class Change, Support Conversations.
- **Controls & Battle UI Standard (PC Mouse + Galaxy S26 Ultra Landscape Touch — Updated `2027-01-01`)**: Direct tile tap/click with **2-step confirmation** (1st tap = preview move & full combat forecast; 2nd tap = execute). **Layout follows commercial *Fire Emblem Engage* UX (`assets_raw/visual_refs/pack_chatgpt/03_forecast_fe.webp`, `03_attack_order_fe.webp`, `03_enemy_phase_fe.webp`, `05_mini_ui_fe_engage.jpg`)** — full-viewport battlefield (no bulky permanent sidebars), crisp floating bottom/corner forecast & attack-order timeline, on-map mini HP/weapon/shield bars — skinned in Alveria's somber twilight navy & antique-gold palette. Edge quick buttons: Danger Zone toggle, Turn Rewind, End Turn. **Modal Close UX Standard (`2026-12-28` Galaxy S26 Ultra feedback)**: Place a dedicated **`✕` close icon button in the TOP-RIGHT corner** of all modals/sheets (Trade, Convoy, Unit Detail, Items, Rewind, Settings) instead of bottom-left "閉じる" text buttons for effortless landscape thumb ergonomics.
  - **Nominal-Hit Combat Forecast Law (No RNG Precognition — Locked `2027-01-01` from Galaxy Playtest)**: `battle.preview()` / Combat Forecast MUST ALWAYS calculate **nominal non-crit hits (`nominal = true`)** and NEVER peek or leak live RNG hit/miss/crit outcomes into forecast damage numbers or HP bars (while keeping deterministic 2RN RNG strictly on `act()` execution to prevent rewind RNG-scumming). Even when a nominal lethal strike prevents enemy counter in the timeline, the enemy panel still displays counter Might/Hit/Crit if the enemy can legally counter when missed.
  - **Unified `持ち物` (Items/Equip/Unequip) Before Wait Standard (Locked `2027-01-01` from Galaxy Playtest)**: Every ready unit can open **`持ち物`** at any time (even alone, without consumables or adjacent allies) to **swap equipped weapon (`装備する`)**, **unequip to unarmed (`装備を外す`, `equipped = -1` for Conquest-style no-counter choke-point tanking)**, or **use a consumable (`使う`)** before `待機`. Changing/unequipping one's own weapon before confirming `待機` must allow cleanly canceling the move (revert move & temp equip) unless Trade/Convoy has already committed movement.
- **Official Playable Map Scale Standard (Confirmed `2026-12-24` — Real FE Benchmarks & Shape Variety)**: Vary dimensions & silhouettes per chapter so `MOV 7–8` Cavalry/Fliers and `MOV 4` Heavy Armor keep true FE tactical tradeoffs (camera-pan assumed):
  - **Prologue / Ch.1**: `12×14`–`16×14` (matches FE Engage Ch.1 `10×14`, PoR Ch.1 `12×16`, FE7 Ch.1 `15×10`)
  - **Standard Mid/Late Chapters**: `20×16`–`24×20` (matches FE Engage Ch.4/12, PoR Ch.7, FE7 Dragon's Gate)
  - **Wide Horizontal Maps (Coast / Road / Steppe)**: `26×14`–`30×16` (great synergy with landscape S26 Ultra & cavalry flanking)
  - **Deep Castle / Siege Maps**: `18×24`–`20×26` (multi-gate push toward throne)
  - **Large Desert / Endgame Setpieces**: `26×24`–`30×26` (or *Path of Radiance* Ch.17-style multi-stage linked sectors for massive campaigns without hurting FPS)

---

## 2. Core Battle Rules & Formulas (Confirmed)

- **Turn Structure**: Player Phase / Enemy Phase alternating (FE-style).
- **Permadeath & Rewind**: Classic permadeath (lost units permanently leave; inventory auto-sent to Convoy; story-essential NPCs use "Injured Retreat" = functionally lost). **Turn Rewind: flat 3 uses per chapter**, action-level rewind, **fixed/deterministic RNG** (prevents save-scum rerolling; see Section 7).
- **Unit Stats (9)**: `HP`, `STR` (力), `MAG` (魔力), `SKL` (技), `SPD` (速さ), `LCK` (幸運), `DEF` (守備), `RES` (魔防), `MOV` (移動力).
- **Attack Speed & Follow-up (FE3H style)**:
  - `AS = SPD - max(0, weapon_weight - floor(STR / 5))`
  - Follow-up (Double Attack) triggers at **`AS >= target_AS + 4`**.
- **Damage**:
  - Physical: `STR + weapon_might - target_DEF`
  - Magic: `MAG + tome_might - target_RES`
  - Effective Damage (Bow -> Flier, Wind -> Flier, Armorslayer -> Armor, Horseslayer -> Cavalry, Light -> Monster): **`weapon_might * 3`**
- **Hit / Avoid / Crit**:
  - `Hit = weapon_hit + SKL * 2 + floor(LCK / 2)`
  - `Avoid = AS * 2 + LCK + terrain_avoid + min(15, skill_and_equip_avoid_sum)` (**Approved `2026-12-25` [BAL-R04]**: Skill + Accessory/Equipment Avoid bonuses cap at `+15` total; Terrain Avoid such as Forest `+20` remains separate)
  - Actual Hit uses **2RN** (average of two 0-99 rolls).
  - `Crit = weapon_crit + floor(SKL / 2) - target_LCK` -> **`damage * 3`** + dark-flash & portrait cut-in.
- **Triangles (Advantage: +1 to +2 Might, +15 Hit / Disadvantage: inverse)**:
  - Physical Weapons: **Sword > Axe > Lance > Sword** (Eastern weapons share proficiency & triangle slots: **Katana = Sword**, **Naginata = Lance**, **Yumi = Bow** differentiated by stat profiles. **Bow, Crossbow, Shuriken/Hidden (暗器), and Brawling (格闘)** are **triangle-neutral physical** differentiated by mechanics: Flier-effective, Armor-pierce/no follow-up, Range 1-2 debuff, Shove/Swap/Multi-hit)
  - Anima Magic: **Fire > Wind > Thunder > Fire** (plus **Ice** adopted for slow/freeze; **Earth rejected** due to overlap with Engineer obstacles)
  - Grand Magic: **Anima (Fire/Wind/Thunder + Ice) > Light > Dark > Anima** (unified Mage class with **character-specific elemental aptitudes**; **Light and Dark are strictly mutually exclusive per character**)
- **Elevation Bonus (Confirmed 2026-12-17, verify in Ch.1)**:
  - High ground (`height_diff >= +1`, non-cumulative): **+1 Damage, +10 Display Hit**; **Bows ONLY gain +1 Max Range** (min range, magic range, crit unchanged).
  - Low ground (`height_diff <= -1`, non-cumulative): **-5 Display Hit ONLY** (no damage penalty).
  - Evaluated per attacker for both attacks and counterattacks; reflected in combat forecast.
- **Terrain Effects**:
  - Forest: `Avoid +20`, `DEF +1`, `Move Cost 2`
  - Fortress: `Avoid +20`, `DEF +2`, `Heal 20% Max HP at start of ally phase`
  - Pillar / Rubble: `Avoid +20`, `DEF +1`
- **Movement Types**:
  - Infantry, **Cavalry** (Canto / 再移動: **max 2 tiles AND within remaining movement**, shared by allies & enemies), **Flier** (ignores cliffs/water, Bow & Wind weakness).
- **Hybrid Break System (FE Engage x Octopath Traveler — Confirmed)**:
  - **Normal Enemies & Allies (Engage style)**: Landing a weapon/magic triangle advantage or effective hit inflicts **Break** (cannot counter in this combat AND through the end of the next 1 combat). Enemies CAN Break allies.
  - **Heavy Armor Class Trait**: **Break Immune** (normal rules).
  - **Bosses & Major Foes (Octopath Shield style)**: **3-5 Shields** (Heavy Armor bosses ~4-5 shields; avoid excessive stacking of high DEF + narrow weakness + damage reduction). **Shield system supersedes Heavy Armor Break Immunity.** Breaking all shields triggers **`SHIELD BREAK!!`**: cannot counter for the remainder of the turn + **1.5x incoming damage** (+ optional suspension of boss-specific passive). *(BAL-R04 **Provisional Candidates**: max 1 shield broken per unit per combat; while shields remain, incoming damage is halved and `×3` effective bonus is suppressed — effective weapons still break 1 shield, both lift immediately on `SHIELD BREAK!!`, and combat forecast explicitly displays the reason.)*

---

## 3. Progression, Classes & Growth (Design Step 1 — Confirmed; v2 Tree Approved `2026-12-22`)

- **Class Freedom**: **Aptitude Branching (Type C)** — each character has a base class + 2-3 aptitude branches.
- **3-Tier Continuous Level Progression (Classic FE Promotion Timing; Cap Lv50, 100 EXP/Lv)**:
  - **Base (Tier 1)**: Lv1+, weapon rank cap `B`, class growth sum `+25% to +35%`
  - **Advanced (Tier 2)**: **Lv15-20 anytime** with required rank `C` & Advanced Seal, rank cap `A`, class growth sum `+35% to +45%` (classic early power spike vs hold-to-Lv20 tradeoff)
  - **Master (Tier 3)**: **Lv30+** & scarce Master Seal, rank cap `S`, class growth sum `+45% to +55%` (endgame elite awakening for a few aces; final chapter expected **Lv35-40**)
    - Single-weapon Master: Rank `A` (250)
    - Standard Dual Master: Main `B` + Sub `C` (190)
    - Special Dual Master (e.g., Spellblade / 魔剣士): `B + B` (260; via intermediate 魔法剣士 + aptitude ×1.15)
- **Promotion Stat Floor (Anti-Abuse)**: Applied **ONLY on the first promotion into each tier** (Base->Advanced, Advanced->Master). Never re-applied on lateral class changes. Applies only to `HP` and the class's key stats, set slightly below average expected growth.
- **Growth Modes**:
  - **Random (Default)**: If a level-up rolls **0 stat gains**, re-roll **once** (if still 0, accept as-is; 1-stat gains are NOT rescued).
  - **Fixed (Selectable at New Game)**: FE Engage cumulative internal point carry-over (100+ -> +1); no 0-pin re-roll rule.
  - Effective growth = `character_growth (300-360% sum) + class_growth_bonus`. Stat caps = `class_cap + character_cap_modifier (-2 to +3)`.
- **Weapon Proficiency (`E -> S`, provisional)**:
  - Thresholds: `E->D: 20`, `D->C: 40 (60)`, `C->B: 70 (130)`, `B->A: 120 (250)`, `A->S: 180 (430)`.
  - Gain per action: Hit (attack/counter) `+2`, Follow-up `+1`, Miss `+1`, Kill `+1`, Combat Art `+1`, Heal/Support Staff `+3`. Aptitude bonus: `×1.15` (float retained internally).
- **Skill Slots (Total 5)**: `1 Personal Skill` (fixed) + `1 Class Skill` (active only while in class, non-transferable) + `3 Free Equippable Slots` (filled by Class Mastery Skills earned at class mastery MAX: provisional Base `25` / Advanced `40` / Master **`20-25`** valid actions; anti-farming guard on heal/dance/engineer actions).
- **Approved Class Tree v2 (`docs/alveria_class_tree_v2.png`, 14 Base Motion Sets @ `64x64px`)**:
  - **Lord (Unique)**: ロード -> マスターロード -> 覇王 / 聖王 (provisional)
  - **Sword Infantry**: 剣士 -> ソードマスター -> 剣聖 / 魔法剣士 (+from 魔道士) -> 魔剣士 [Unique/Secret]; 傭兵 -> 勇者 -> 英雄 / **レンジャー (Infantry Sword+Bow, forest/mountain agile) -> 遊撃将** (重剣士 omitted)
  - **Lance / Axe / Pirate**: ソルジャー -> ハルバーディア (absorbs 方陣 skill) -> 聖槍使い; 戦士 -> ウォーリア -> 斧雄士 / バーサーカー (+from 海賊) -> ウォーマスター (+from グラップラー); **海賊 -> 海兵 -> 海戦将**
  - **Heavy Armor (Break Immune)**: アーマーナイト -> ジェネラル -> 将帥 (マーシャル) / **大盾兵 [Unique/Raguseria] -> 城塞騎士** (cross-promotes to グレートナイト)
  - **Cavalry (Canto max 2)**: ソシアルナイト -> パラディン -> ゴールドナイト / **グレートナイト (+from アーマー) -> 重装騎将** / **ボウナイト (+from アーチャー) -> 白銀騎将**; **軽騎兵 -> 遊牧騎兵 -> 大草原の騎将** (Altan Steppes agile horse archer)
  - **Flier (Ignores terrain; Bow & Wind weak; indoor limit)**: ペガサスナイト [F-only] -> ファルコンナイト -> 神天馬騎士 / ダークペガサス -> 夜天騎士; ドラゴンナイト -> ドラゴンマスター -> 神竜騎士 / レヴナントナイト -> 黒翼騎士 (Griffin omitted)
  - **Bow / Crossbow (High ground +1 max range)**: アーチャー -> スナイパー -> 神射手 / **城塞弩兵 [Unique/Raguseria: heavy crossbow, pierce, no follow-up] -> 重弩将** (cross-promotes to ボウナイト)
  - **Thief / Brawler**: 盗賊 -> ローグ -> 密偵 / アサシン・トリックスター -> **影刃 (ファントム: Sword A + Staff C, preserves Trickster staves)**; **格闘士 -> グラップラー -> ウォーマスター / モンク -> マスターモンク**
  - **Magic / Staff (Char elemental aptitude; Light/Dark mutually exclusive)**: 魔道士 (Anima+Ice) -> 賢者 -> 大賢者 / マージナイト -> ダークナイト (cross to 魔法剣士); ダークマージ -> ソーサラー -> ドルイド; 僧侶/シスター -> ビショップ (Light, Monster-effective) -> 聖者 / バトルモンク -> 聖戦士; トルバドール -> ヴァルキリー -> ホーリーナイト
  - **Unique / Special**: **工兵 -> 築城兵 -> 築城技師長 / 攻城兵 -> 攻城技師長**; 踊り子 (Special Lv1-50, no CC)
  - **Eastern / Mizunagi (FE Fates inspired)**: 侍 -> 剣豪/兵法者 (unique 3-weapon Katana/Naginata/Yumi master) -> 剣聖(和装); 薙刀武者 -> 婆娑羅 -> 槍聖(和装); 和弓兵 -> 弓武者 -> 弓聖(和装); 水軍武者 -> 水軍組頭 -> 水軍大将; **忍び (Shio-kage, standalone 暗器 Range 1-2 debuff) -> 上忍/遠見衆 -> 影頭領** *(Eastern Master classes share base templates with Western counterparts as regional visual/skill variants)*
  - **Omitted / Absorbed / Regional**: Griffin, Villager, Heavy Swordsman omitted; Phalanx & Standard-Bearer absorbed into skills; Port Engineer / Strait Guard / Snow Ranger / Lake Shield are existing classes + nation skills/skins; Skier / Sled Supply are map gimmicks.

---

## 4. Skills, Combat Arts & Enemy Policy (Design Step 2-1 — Confirmed; 2-2/2-3 Pending Story)

- **Skill Philosophy**: Passive, conditional, terrain, and formation/synergy skills (usable by both allies & enemies). **NO strong RNG proc skills (Luna/Astra/Lethality/Pavise)**. Keep standard Hit/Crit RNG.
- **Weapon Durability & Physical Combat Arts**:
  - Weapons, tomes, and staves have finite durability.
  - Combat Arts learned by character at weapon ranks `D/C/B/A/S` (3 equippable art slots) + Unique Weapon Arts.
  - Durability cost (provisional): Normal Art `3`, Advanced Art `4-5`, Ultimate Art `6-8`. Generally no follow-up; crit modifier per art.
  - **Magic Differentiation**: No separate "Magic Combat Arts" subsystem — magic variety lives in **tomes & staves** (AoE, pierce, knockback, slow, siege range, shield-shred, etc.). Pure mages retain exclusive access to top-tier tomes vs Spellblades.
- **Enemy Combat Arts & Anti-Blind-Kill Rules**:
  - Normal/Elite/Commander/Boss regular arts: finite use count + full condition/range/power/uses visible on inspection (no telegraph needed; player oversight is fair game).
  - **Boss/Major Foe Ultimate Arts ONLY**: **1-turn telegraph stance + target area highlight**. Counterplayable by breaking all shields (forces cancel!) or repositioning.
- **Faction Tactical Identity**: Enemy loadouts, skills, and AI behavior reflect their nation/faction (Knights, Mercenaries, Mages, Mountain Engineers, Nomadic Cavalry, Royal Guard, Eastern Island Samurai/Katana & Naginata variants).
- **Conquest-Grade Tactical Difficulty Standard ("ルナ寄りハード標準" & Anti-Turtle Design Law — Director Locked `2026-12-31`)**:
  - **Primary Design Target**: **Hard+ / Soft-Lunatic (*FE Fates: Conquest* Hard〜Lunatic midpoint, leaning Lunatic)** — fair 100%-visible tactical puzzles where every turn demands active planning (NO lazy HP×2 sponges, NO blind ambush same-turn spawns).
  - **Enemy Density & Interlocking Mixed Squads**: Mid/late chapters field **1.8×–2.5× the player's unit count** (e.g., 10 allies vs 18–26 total enemies including telegraphed waves), organized into **3–5 unit `squad_linked` mixed kill-zones** (Physical + Magic + Bow/Crossbow + Debuff/Staff) so mindless single-tank baiting fails.
  - **Stat Parity (Anti-Solo Sweep)**: Individual enemy combat power equals or slightly edges allies in ATK/SPD/durability — allies rarely one-round foes alone and must combine **Triangle Break, Combat Arts, Effective Weapons, and 2-unit focus fire** while respecting a 2–3 hit lethal threshold on frontliners (1–2 hits on backline).
  - **Anti-Turtle Time Pressure & Dynamic Map Tension (TOP PRIORITY)**: Actively break slow 1-by-1 bait-and-heal turtling via **tight turn limits**, **telegraphed rear/flank pursuit `charge` squads** (always 1-turn floor preview, zero same-turn action), **side-objective urgency** (thieves racing for chests/villages), and **enemy-operable map gimmicks** (drawbridges, turrets/ballistae, sluices) that force forward risk.
  - **Mid-to-Late Conquest Skills & Disruption Staves**: Keep early chapters clean (pure positioning/break/terrain + light squads); from **mid-to-late chapters**, actively deploy visible tactical disruptors: `shuriken` (DEF/RES/SPD debuff), `ice_tome` (MOV-2), `dark_tome` (RES-3), `freeze_staff` (MOV 0), `armorslayer` / `horseslayer`, `poison_strike` (蛇毒: post-combat non-lethal 20% fixed damage on initiation), `seal_def` (守備封じ), and `lunge` (切り込み: post-combat melee position swap when both survive & tiles passable; immune on wagons/immobile bosses).
  - **Difficulty Scaling Philosophy**: Scale Normal -> Hard -> Lunatic primarily via **enemy squad coordination, skills, staves, effective loadouts, and tighter pressure**, NOT raw stat-sponge inflation.
- **Monsters**: 4-6 base families (+ palette swaps -> 12-18 types); Light magic effective against monsters; Large Monster Bosses remain **1x1 tile logical footprint** rendered at **1.5-2x sprite scale** with multi-shield boss rules.

---

## 5. Weapons, Tomes, Staves & Accessories (Design Step 3 — Confirmed `2026-12-22`)

- **Inventory & Equipment Slots (FE3H style)**: **5 item slots** (weapons, tomes, staves, consumables) + **1 dedicated Accessory slot** (Shield / Ring / Guard charm) = **6 total**.
- **Breakage (Durability 0) & Forging**:
  - **Standard weapons / tomes / staves**: **Permanently destroyed at 0 durability (non-repairable)** to preserve classic FE resource tension.
  - **Personal weapons & S-rank Regalia ONLY**: Remain in inventory as **Broken** (severely reduced Mt) and can be repaired at base camp for high gold cost.
  - **Forging**: **None** (omitted to preserve tight high-difficulty math).
- **Engineer Field Repair Limits (Anti-Cheese)**:
  - **1 use/map (Base Engineer)** / **2 uses/map (Advanced & Master)**.
  - Restores **25% of max durability (min +3, max +8)** only.
  - Applies ONLY to **standard physical weapons with >= 1 durability remaining** (cannot revive destroyed weapons; excludes tomes, staves, Brave weapons, personal weapons, and S-rank Regalia).
- **Classic FE Weapons, Personal Gear & Conquest-Style Balance Guards (Finalized `2026-12-27`)**:
  - **Standard Physical (`E`–`S`, Classic FE Naming)**: Training (`E`/45) -> Iron (`D`/40) -> Steel (`C`/35), Javelin/Hand Axe (`C`/20), Effective (`C`/18), Killer (`C`/20) -> Silver (`B`/25), Magic Weapons (`B`/20, **`サンダーソード`**), Longbow (`B`/Range 2-3), Brave (`B`/20) -> High 1-2 (`A`/15-20, **`スレンドスピア` / `トマホーク`**) -> Alveria S-rank Regalia (17 confirmed, 20-30 uses: `王家の剣 / 八潮の霊刀 / 白峰の神槍 / 八重桜の霊薙刀 / 巌砕の神斧 / 星落としの神弓 / 木霊の霊弓 / 白岩の神弩 / 潮影の秘刃 / 獅子心の神甲 / 始まりの炎典 / 蒼天の風典 / 鳴神の雷典 / 千湖の氷典 / 白百合の聖典 / 宵闇の禁典 / 陽だまりの神杖`).
  - **Personal Weapons (`2026-12-27` Finalized)**:
    - **Elias's Starting Personal Sword (`レイピア`)**: Iron-Sword baseline Might + **Cavalry & Armor effectiveness only** (breaks to Broken at 0 uses, repairable at Camp).
    - **Other Character Personal Gear** (Alma's Six-Petal Ice Tome, Therese's `白百合の杖`, Sakunosuke's `夕凪`, Satsuki's `花時雨`, etc.): Distinct look/name + Broken-repairable; matches standard same-tier stats, with **baseline tier (Iron/Steel/Silver) scaled to recruitment timing** so late-join personal gear stays usable.
  - **Javelin / Hand Axe (Updated `2026-12-25` Approved [BAL-R04])**: **Cannot follow-up and cannot crit** (FE Conquest rule; prevents 1-2 range juggernauting). **Official middle-ground Might locked: Javelin `Mt 4`, Hand Axe `Mt 5`** (live `weapons.json` updates during next core engine pass).
  - **Brave Weapons**: **2x strike on Player Phase (initiation) ONLY** (single strike on counter).
  - **Eastern Weapons (FE Fates stat flavors, shared Sword/Lance/Bow slots)**: Katana (`Mt +1 / SPD +1 / DEF -1 / RES -1`), Naginata (`Mt -1 / DEF +1 / RES +1`), Yumi (`Mt +1 / RES +1 / Hit -5`).
  - **Heavy Crossbow (Castle Crossbowman, triangle-neutral)**: **No follow-up**, high Mt/Wt; includes Armor-Piercing (`B`, ignores % DEF) & Siege Crossbow (`A`, Range 2-3, bonus when stationary).
  - **Shuriken / Hidden Weapons (Shinobi, triangle-neutral)**: **Range 1-2**, applies post-combat stat debuffs (DEF/RES/SPD, decays 1/turn, max-value non-stacking).
  - **Brawling / Gauntlets (triangle-neutral, FE3H style)**: **2x strike on initiation ONLY** (light, low Mt; strong vs mages, weak vs high-DEF armor; capped against excessive boss shield shredding).
- **Tomes & Staves (Classic FE Naming + All-6-Element Siege Magic 3–10, Finalized `2026-12-27`)**:
  - **Anima**: Fire (`ファイアー -> エルファイアー -> ボルガノン -> 煉獄の書`, Siege 3-10 **`メティオ` [`Mt 8 / Hit 60 / Wt 18`]**), Wind (`ウインド -> エルウインド -> トルネード -> エクスカリバー`, Siege 3-10 **`テンペスト`**), Thunder (`サンダー -> エルサンダー -> トロン[1-3] -> 天雷の書`, Siege 3-10 **`サンダーストーム`**), **Ice** (`アイス -> エルアイス -> ブリザード -> フィンブル -> コキュートス`, Siege 3-10 **`ヘイルストーム`**).
  - **Light** (`ライト -> シャイン -> ディヴァイン -> オーラ`, Siege 3-10 **`パージ`**) & **Dark** (`ミィル -> ミアズマ -> リザイア[drain, no follow-up] -> ルナ -> フェンリル`, Siege 3-10 **`スライム`**) — strictly mutually exclusive per character.
  - **Staves**: Healing (**`ライブ -> リライブ -> リカバー[full heal] -> リブロー -> リザーブ`**), Utility (`レスト`, `トーチ`, `マジックシールド`, `ハマーネ`), **Tactical Staves (`フリーズ`, `レスキュー`, `ドロー`, `サイレス`, `スリープ`, `ワープ`)** — scarce with **2–4 uses**. *(BAL-R04 **Provisional Candidate**: dedicated MAG-vs-RES Status Staff hit formula — do not equip enemies with status staves until implemented in Godot core.)*
- **Consumables & Secret-Shop Stat Boosters (`2026-12-27` Finalized)**:
  - **Standard Items**: `傷薬`, `調合薬`, `特効薬`, `毒消し`, `聖水`, `たいまつ`, `扉の鍵`, `宝箱の鍵`, `上級転職証`, `最上級転職証`, `メンバーカード`.
  - **Permanent Stat Boosters (Secret Shops / Scarce Chests & Rewards ONLY)**: `天使の衣 (HP)`, `力のしずく (STR)`, `精霊の粉 (MAG)`, `秘伝の書 (SKL)`, `はやての羽 (SPD)`, `女神の像 (LCK)`, `竜の盾 (DEF)`, `魔よけ (RES)`, `ブーツ (MOV +1, ultra-rare)`.
  - Official finalized catalog saved at `docs/balance/weapons_items_master_official.json`.
- **Shields, Rings & Charms (1 Dedicated Slot)**:
  - Shields (`DEF +1..+4` with `Wt +1..+4`, Magic Shield `RES +3 / Wt +2`).
  - Rings (`Wt 0`: Hit/Avoid/Crit +10, STR/MAG/SPD +2, Renewal +5 HP/turn, March Ring `MOV +1` [rare], Miracle Ring [1x/map survive lethal from >=50% HP]).
  - Anti-Effectiveness Charms (rare): Sky Guard (Flier), Iron Guard (Armor), Steed Guard (Cavalry).

---

## 6. Base Hub, Shops, Economy & Convoy (Design Step 6 — Confirmed `2026-12-22`)

- **Hub Format (FE Path of Radiance / Radiant Dawn style)**: **Menu-driven Camp/Base Hub over a 5-layer HD-2D parallax backdrop** (NO 3D walking exploration; keeps solo dev scope tight and mobile play snappy).
  - Hub Actions: Battle Prep (deploy, gear, skills, Combat Arts, Class Change), Armory/Item Shop & Broken Regalia Repair, Convoy management, Base & Support Conversations (`C`–`S`), Alveria Antique World Map status view.
- **Shop Stock Rules (FE Conquest style)**:
  - **Unlimited basic stock** (scaled by story progress): Iron/Steel weapons, basic E–C tomes, Heal staves, Vulneraries, Keys (prevents soft-locks).
  - **Strictly limited stock** for power/tactical items: Effective weapons, Killer, Silver, Brave, Tactical Staves, Promotion Seals, Shields & Rings — maximizing value of chests, villages, enemy drops, and Thief stealing.
- **Gold Economy & Secret Shops**:
  - Linear non-grinding gold sources: (1) Chapter clear rewards & secondary objective bonuses (villages saved, turn/defense bonuses), (2) Chests & village bullion, (3) Enemy drops & stealing, (4) Selling unused gear (**50% buy price, scaled proportionally by remaining durability**).
  - **Secret Shops**: 1–2 hidden endgame map shops unlocked via the classic **Member Card**.
- **In-Battle Trade & Convoy Access (FE Awakening / Fates style)**:
  - **Trade (`交換` / 持ち物交換)**: Any unit can freely trade items with an adjacent ally during their turn (follows classic FE flow: after trading, movement is locked for that turn while Attack / Item / Wait remain available; tracked cleanly in Rewind & Auto-Suspend).
  - **In-Battle Convoy (`輸送隊`)**: Accessible during maps **ONLY by the Protagonist and allies adjacent to the Protagonist**.

---

## 7. Difficulty, Permadeath, Rewind & Fairness Rules (Design Step 7 — Confirmed `2026-12-22`)

- **Difficulty Structure**: Single primary **High-Difficulty Tactical mode** (comparable to *FE Fates: Conquest* Hard to light Lunatic) tuned with full craft. No separate multi-difficulty enemy re-layouts; optional auto-scaled relaxed mode (global enemy stat reduction + extra rewinds) only if desired later.
- **Turn Rewind**:
  - **Flat 3 uses per chapter** (every chapter).
  - **1-action granularity** (undo individual unit actions).
  - **Fixed / Deterministic RNG** (FE3H / Engage style: repeating the exact same action sequence produces the exact same Hit/Crit roll, forcing tactical rethinking instead of RNG fishing).
- **Permadeath & Game Over**:
  - Fallen units are permanently lost; their items automatically return to the **Convoy** to prevent soft-locks on keys or unique gear.
  - Falling of the Protagonist (or chapter-critical VIP) triggers **Game Over** (immediate Rewind trigger allowed if uses remain).
  - Select story-critical side characters use **"Injured Retreat"** (permanently un-deployable = functionally identical to permadeath, while keeping story cutscenes intact).
- **Suspend Save & Retry**:
  - **Auto-Suspend Save** after every single action (1 overwrite-only slot; protects against phone calls/crashes on Galaxy S26 Ultra without allowing RNG reload exploits).
  - Standard save allowed during Battle Prep + **1-tap Map Retry** back to Battle Prep.
- **Hard Fairness Rules**:
  - **NO same-turn acting reinforcements** (reinforcements appear and remain inactive until the following enemy phase).
  - **No blind-kill traps or hidden stats/skills**; no stat-bloat tuning.
  - **Curb stray mob crit accidents**: LCK crit-avoid actively protects standard combat; high-crit threats (Killer weapons, Berserkers) are clearly telegraphed via weapon info & UI icons.

---

## 8. Enemy AI & Map Gimmicks (Design Step 8 — Confirmed `2026-12-22`)

- **5 Enemy AI Archetypes (Inspectable via UI)**:
  1. **Aggressive / Charge**: Advances toward player squad from turn 1.
  2. **Range-Triggered**: Activates when a player enters attack range.
  3. **Squad-Linked (FE Conquest style)**: Triggering 1 unit activates the entire linked squad (3–4 units); squad links are inspectable on tap.
  4. **Guard / Formation Hold**: Defends forts, bridges, or boss vicinity without breaking formation.
  5. **Objective-Driven**: Chest thieves (loot & escape), village raiders, healers & status-staff specialists.
- **Smart Coordinated Execution Order**:
  - Target Priority: **Lethal Kill > Break / Uncountered Attack > Highest Damage**.
  - **Coordinated Turn Order**: Debuffers (Shuriken/Miasma), Status-Staff users (Sleep/Freeze/Silence), and Breakers act **FIRST**, followed by high-damage finishers.
  - **0-Damage Wall Avoidance (FE Conquest style)**: Enemies avoid futile 0-damage attacks against heavy armor unless applying debuffs/Break or fully path-blocked.
- **Mid-to-Late Game Siege Magic & Status Staff Tactics**:
  - Enemy mages fire finite-use **Siege Tomes** (Meteor, Bolting, Purge) from safe perches; enemy clerics/bishops cast finite-use **Status Staves** (Sleep, Silence, Freeze, Entrap) while nearby attackers immediately follow up on incapacitated targets.
  - Designed for classic FE counterplay: **baiting & draining finite enemy uses** with high-RES units / Pure Water / Ward, clearing with Restore, counter-Silencing, or assassinating via Fliers / Warp (all enemy ranges & remaining uses inspectable).
- **Reinforcement Policy**:
  - **NO same-turn acting reinforcements** (appear and wait 1 turn).
  - **NO red spawn-tile warning markers** (avoids over-prepared cheese); instead use **dialogue/story telegraphing** from enemy commanders/scouts for directional tension.
- **Map Gimmicks**:
  - **Classic FE**: Doors & Chests, Villages, Seize / Defend / Escape objectives, Drawbridges & Switches, Ballistae & Heavy Crossbow Turrets.
  - **Alveria Signatures**: Engineer barricades / ladders / temporary bridges / gate-breaking; **Ice magic freezing shallows** (passable for several turns); **Fire magic burning wooden barricades**; High Winds (flier limits); **Rising/Falling Tides** (shallows appear & flood across turns); **Snow Slide Slopes (`雪滑り坂`, Approved `2026-12-28`)**: entering from upper ledge slides down the entire slope column for **total move cost 1**; climbing up costs **2 per tile** (may stop mid-slope); **Cavalry impassable**.
  - **Fog of War (Limited)**: Featured in **1–2 maps** (e.g., fog-specialist enemy commander), letting Torches, Torch Staff, and Thief/Spy vision shine.

---

## 9. Combat VFX 3-Tier Direction & Stage 1 Prototype

- **VFX Tiers**:
  1. **Normal Attack**: Fast camera zoom + tilt-shift boost, sharp `Trail3D` slash/projectile, 0.05s hitstop, spark particles, brief `OmniLight3D` flash.
  2. **Combat Arts & High Magic**: Subtle scene dim + skill banner + bold elemental `Trail3D` / 3D flame pillar / lightning / screen shockwave distortion.
  3. **Crit & Break**: Critical hits use approved **Pattern B "Twilight Act" (`黄昏の一幕`)** (spotlight on the 2 active combatants directly on the 3D diorama map + painterly `01_serious.png` portrait + vertical `必殺` calligraphy -> light particles into strike; `cast.json` `"cutin": "B"`, target tuning ~0.70s). Combat Arts / Ultimates differentiate with **Pattern A "Issen"** or bespoke cinematic VFX (`silver_pierce`, `blizzard`); **Pattern C "Zantetsu"** reserved as ultra-rare candidate. `BREAK!!` / `SHIELD BREAK!!` shatters 12 3D shield fragments with crisp callout & hitstop.
  - **2-Layer Map-Native VFX Architecture (`VfxPlayer`)**: Weapon VFX orient dynamically along 3D `emit_pos -> target_pos` (automatically supporting high/low ground on the diorama map) layered cleanly with 4 reusable `mount_type` approach profiles (`infantry`, `cavalry`, `pegasus`, `wyvern`) so future mounted/flier classes require zero weapon VFX duplication.
  - Dedicated **VFX Lab test scenes** (`vfx_lab.tscn` & `vfx_lab_claude.tscn`) for rapid visual tuning + Low-Spec parity.
- **Chapter 1 (Prologue / Vertical Slice — Design Step 9 Approved `2026-12-23`)**: **"Twilight Stone Bridge & High-Ground Fortress"**
  - **Shared Master Data & Blueprint**: `godot_project/data/maps/ch01_twilight_bridge.json` / `docs/ch01_tactical_map_v1.png`
  - **Grid & World Coordinate Contract**: **15 × 12 tiles** (`x=0..14` West->East, `y=0..11` North/Fortress->South/Start; `1 tile = 1.0m`, `1 elevation step = 1.0m`; tile `(x,y)` center = `Vector3(x + 0.5, elevation, y + 0.5)`). Shared by both Claude Code (3D diorama) and Codex (core battle logic) for zero-rework parallel work.
  - **3-Tier Elevation & 2-Route Layout**: Tier 0 South Bank & 3-wide Stone Bridge (`x=6..8, y=7..9`) over deep valley -> Tier 1 Courtyard (`y=4..6`, pillars, supply cart, breakable barricade) -> Tier 2 Ramparts & Boss Fort (`y=0..2`, frontal gate stairs `(7,3)` vs East infantry ladder flank `(11,3)` to chest `(11,1)` & high-ground ambush).
  - **Victory / Defeat**: Defeat High-Ground Boss at `(7,1)` (3 Shields + 1-turn telegraphed ultimate) / Protagonist fallen. Provisional 11 enemies (Squad A linked 3, Squad B linked 3 incl. Break-immune Armor, High-Ground Archer & Mage 2, Boss + 2 Guards); fully JSON-swappable once story script locks.
  - **Starting 6-Unit Squad (Official Roster & Assets, Synced `2026-12-25`)**:
    1. **Elias Lindenfeld (`エリアス`)** — Lord (Sword): 4 lossless cutouts + **100% full `64×64px` anims** (`elias`)
    2. **Celia Hagen (`セリア`)** — Soldier (Lance): 4 lossless cutouts + **100% full `64×64px` anims** (`celia`)
    3. **Bernhard "Bern" Kruger (`ベルン`)** — Armor Knight (Axe, Break Immune): 4 lossless cutouts + **100% full `64×64px` anims** (`bern`)
    4. **Lutz Falk (`ルッツ`)** — Archer (Bow): 4 lossless cutouts + **100% full `64×64px` anims** (`lutz`)
    5. **Alma Ferner (`アルマ`)** — Mage (Ice + Thunder; provisional `units_ch01.json` still Fire/Wind/Thunder until data sync): 4 lossless cutouts + **100% full `64×64px` anims** (`alma`, NB3-face preserved × Chappy hybrid rig `14f` idle/walk/attack + `32f` Snowflake Grimoire cast, `foot_y=60`, 0 semi-alpha/magenta) — **6/6 Starting Heroes 100% Complete!**
    6. **Therese Weber (`テレーゼ`)** — Cleric (Staff / Light): 4 lossless cutouts + **100% full `64×64px` anims** (`therese`, NB3-face preserved × Chappy rig + symmetrical right-eye catchlight across all 74 frames)
    - All **32 cast portraits (50 lossless cutouts)** exported via `tools/cutout_portrait.py --batch` -> `godot_project/assets/portraits/<char>/` + `portraits_manifest.json`. `ch01_battle` & `ui_showcase_claude` auto-detect sprite sheets & portraits cleanly.
  - **Audio & Typography Pack (Approved `2026-12-25`, Installed `2026-12-27` in `godot_project/assets/audio/` & `assets/fonts/`, `ALVERIA-SOUND-R01` v3)**: 11 BGM OGGs (seamless loops via `sound_table.json` + one-shot Victory/Game Over + separate Bright Daily & Somber dialogue themes) + 97 SE WAVs across 79 slots (0 clipping, `<10ms` head trim) + 5 font families (7 TTFs, SIL OFL). Docs archived in `docs/sound/ALVERIA-SOUND-R01/`, raw SEs in `assets_raw/sound/ALVERIA-SOUND-R01/raw/`.
  - **10-Region Biome Direction & True 1080p HD-2D Pilots (`2026-12-26`, `ALVERIA-BIOME-R01`)**: Locked `1.0m` standard elevation step (`elevation_step_m` kept per map JSON) and scoped Valgant's black-iron/red-banner palette to front-line fortresses/smelters (Aurelium capital stays gold/terracotta). Both True 1080p HD-2D pilots verified error-free on GTX 960 (`1920×1080`, VSync off):
    - **02 Valgant Iron Gate (`scenes/biome_02_valgant_hd2d_claude/`, `d975ff1`)**: Normal **108–128 FPS**, Low-Spec **141–170 FPS**, auto-cutaway (`H`), 12 Tripo props + 10 auto-lighting `TripoSlots`.
    - **10 Mizunagi Torii Tide (`scenes/biome_10_mizunagi_hd2d_duet/`)**: Normal **53.5–56.3 FPS** (4×MSAA + 4096 shadow + planar sea mirror), Low-Spec **118.5–129.8 FPS** -> locked balanced default (`MSAA 2×`, `2048` shadow, lighter mirror) for future maps.
    - **05 Zaharia Lapis-Gate Oasis (`scenes/biome_05_zaharia_hd2d_duet/`, Approved `2026-12-28`, QA 100/100)**: 22×16 3-tier oasis & modular 35-part reusable kit (`stage/kit.gd` + `kit_sample.tscn`), 100% Adreno GLES3 mobile-safe (0 `hint_depth_texture` / `hint_screen_texture`, auto `MSAA_DISABLED` on mobile + `smooth_edges`, `Environment.BG_SKY`, auto-cutaway `H` + palm leaf peek). GTX 960 (`gl_compatibility`, VSync off): PC 1080p Normal **149.7–170.0 FPS** (Low-Spec **261.2–301.2 FPS**), Mobile-Test `1872×864` 900p Normal **198.6–236.4 FPS** (Low-Spec 720p **268.6–314.0 FPS**), `kit_sample.tscn` **187.4–189.5 FPS** (Low-Spec **326.4 FPS**).
    - **09 Nervika Frost Granary & Frozen Lake (`scenes/biome_09_nervika_hd2d_duet/`, Approved `2026-12-28`, Galaxy S26 Ultra Verified PASS `2026-12-29`, QA 100/100)**: 22×16 3-tier winter village & modular 39-part Nordic reusable kit (`stage/kit.gd` + `kit_sample.tscn`), 100% Adreno GLES3 mobile-safe (0 depth/screen textures, auto-sized phone HUD, restrained circular peek-window auto-cutaway that leaves buildings intact on tile-overlay, approved Snow-Slide Slope gimmick). GTX 960 (`gl_compatibility`, VSync off): PC 1080p Normal **140.6–152.7 FPS** (Low-Spec **239.2–257.3 FPS**), Mobile-Test `1872×864` 900p Normal **187.9–203.9 FPS** (Low-Spec 720p **248.0–264.0 FPS**), `kit_sample.tscn` **166.6–166.7 FPS** (Low-Spec **286.8 FPS**). Real Galaxy S26 Ultra (`alveria_nervika_test.apk`): locked **60 FPS** at `1950×900` MSAA OFF, zero HUD clipping, circular peek-window verified.
    - **01 Leordia Bell Bridge & Wheat Town (`scenes/biome_01_leordia_hd2d_duet/`, Approved `2026-12-30` — 5th Biome Kit / 50% of 10 Regions)**: 24×18 3-tier half-timbered river town + modular 51-part reusable kit (`stage/kit.gd` + `kit_sample.tscn` Windmill Village), Morning Mist / Clear Day / Honey Dusk, 100% Adreno GLES3 mobile-safe (0 depth/screen textures, dual-building peek cutaway). GTX 960 (`gl_compatibility`, VSync off): PC 1080p Normal **128.8–133.2 FPS** (wide flood+fire **118.7 FPS**, Low-Spec **139.4–152.9 FPS**), Mobile-Test `1872×864` 900p Normal **133.1–147.6 FPS** (Low-Spec 720p **135.9–148.1 FPS**), `kit_sample.tscn` **130.0–131.4 FPS** (Low-Spec **218.5 FPS**). **Approved 3 Rules**: (1) River Normal/Flood/Low — flood blocks shallow & islet, Bell Bridge always passable, stranded units step to nearest bank with 0 damage; (2) Wheatfield `+10` Avoid, fire spreads 1 tile/turn & burns 2 turns into scorched ground (`0` avoid); (3) Doors/Chests/Visit — single-use keys end unit's turn (future Thief lockpick skill planned), strongroom interior stays hidden until door opens, interior enemies act starting the following turn.
    - **03 Riverna Republic & Free City Lagseria (`scenes/biome_03_riverna_hd2d_duet/`, Approved `2026-12-31` — 6th Biome Kit / 60% of 10 Regions)**: 24×18 3-tier Mediterranean harbor & canal city + modular **63-part reusable kit** (`stage/kit.gd` + `kit_sample.tscn` Salt Pans Cove), Morning Sea Mist / Clear Day / Golden Dusk, first biome kit built from day 1 with ALL 4 HD-2D Readability Golden Rules (cohesive `2×2`/`3×2`/`3×3`/L-shaped white-plaster & terracotta buildings, calm low-contrast stone quays/piers, `shade_lift` + all-unit wall-behind silhouettes + circular peek cutaway, zero persistent floating world text pills — glowing amber/jade floor frames only), 100% Adreno GLES3 safe & deadlock-free (0 `hint_depth/screen_texture`, 0 `WorkerThreadPool`, 0.2MB baked mirror reflection). GTX 960 (`gl_compatibility`, VSync off): PC 1080p Normal **121.1–153.5 FPS** (Low-Spec **214.6–254.4 FPS**), Mobile-Test `1872×864` 900p Normal **165.8–206.7 FPS** (`max 7.28ms`! Low-Spec 720p **214.0–255.8 FPS**), `kit_sample.tscn` **121.2 / 201.5 FPS**. **Approved 2 Rules**: (1) Canal Drawbridge (winches on both banks, enemy & ally operable, ends turn); (2) Moored Ship Gangplank alternate crossing (deck & quay bollards, ends turn, cavalry impassable on ship). Standard maps step stranded units harmlessly to nearest bank/deck (0 damage, 0 trap tiles); escort maps (e.g. `MAP_V8`) may lock toggle while bridge is occupied.
    - **06 Sylvarain Kingdom (`scenes/biome_06_sylvarain_hd2d_duet/`, Approved `2026-12-31` — 7th Biome Kit / 70% of 10 Regions)**: 24×18 3-tier emerald ancient forest, misty marsh & moonstone sanctuary + modular **60-part reusable kit** (`stage/kit.gd` + `kit_sample.tscn` Old Forest Gate Road), Morning Mist God-Rays / Clear Noon Forest / Moonlight & Crystal Lamps (with fireflies), featuring **new volumetric 3D tree canopies (`lump()` + `tuft()`)** that look richly three-dimensional even in close-up upward views, ALL 4 HD-2D Readability Golden Rules + **new South-Foreground Open Sightline Rule** (tall Crescent Hall, Moon Ring & Millennium Trees on North/East/West; South completely open water & boardwalks; branch-by-branch foliage fade + circular arch cutaway + front HP rings; 0 floating text pills; 0 overlap with Tripo 52 props), 100% Adreno GLES3 safe & deadlock-free (0 `hint_depth/screen_texture`, 0 `WorkerThreadPool`, 0 `get_image()`, 0.2MB baked mirror). GTX 960 (`gl_compatibility`, VSync off): PC 1080p Normal **91.0–95.7 FPS** (Low-Spec **155.6–161.1 FPS**), Mobile-Test `1872×864` 900p Normal **118.9–127.7 FPS** (`max 11.34ms` even at night w/ both gimmicks ON! Low-Spec 720p **151.8–162.0 FPS**), `kit_sample.tscn` **97.7 / 154.1 FPS**. **Approved 2 Rules**: (1) **Marsh Freeze** (ice mage freezes 26 shallow/deep marsh tiles for 3 turns: `water -> ice -> thin -> water`, move cost 1 on ice vs 2 shallow / 3 cavalry; stranded units step unharmed to nearest bank); (2) **Mist-Clearing Crystal Lamp & Hidden Root Bridge** (enemy/ally operable, ends turn; clears valley mist & raises 3-tile infantry-only root flank bridge; 0 trap tiles across all 6 combinations; zero fire-burning-forest).
    - **04 Granfeld Federation (`scenes/biome_04_granfeld_hd2d_duet/`, Approved `2027-01-01` — 8th Biome Kit / 80% of 10 Regions)**: 24×18 3-tier alpine granite gorge, 2-arch viaduct, suspension bridge, engineer fort & snow-peak sea of clouds + modular **60-part reusable kit** (`stage/kit.gd` + `kit_sample.tscn` Mountain Pass Quarry), Morning Cloud Sea / Clear Alpine Noon / Alpenglow Dusk, applying **4 GPU draw optimizations** (opaque-core volumetric spruce/larch crowns, on-demand cutaway shader swap, lighter bump reads, water-level-clamped shading) for nearly 2× Sylvarain FPS, ALL 5 HD-2D Readability Golden Rules + South-Foreground Open Sightline Rule (fort/tower/hut/cliffs on North & East/West; South open gorge & rope bridge; 0 floating text pills; 0 Tripo overlap), 100% Adreno GLES3 safe & deadlock-free (0 `hint_depth/screen_texture`, 0 `WorkerThreadPool`, 0 `get_image()`). GTX 960 (`gl_compatibility`, VSync off): PC 1080p Normal **147.2–179.8 FPS** (Low-Spec **250.0–291.8 FPS**), Mobile-Test `1872×864` 900p Normal **212.8–242.2 FPS** (`max 5.20ms`! Low-Spec 720p **259.3–293.9 FPS**), `kit_sample.tscn` **160.0 / 266.7 FPS**. **Approved 2 Rules**: (1) **Rock-Stopper Gate** (enemy/ally operable, ends turn; drops boulders to block 8 tiles of lower main road WHILE opening a 2-tile infantry climb ramp straight into the fort; stranded units step unharmed); (2) **Treadwheel Lift** (2-tile platform carrying units including cavalry between Level 0 workshop and Level 2 bastion; operator cannot ride alone; 0 trap tiles & 0 lethal falls across all 4 states).
  - **Production Anonymous Tactical Maps & Real-Device Lessons (`2026-12-30`–`31`)**:
    - **`MAP_K7` (`data/maps/map_k7.json` + `scenes/map_k7_hd2d/`, Approved & Galaxy S26 Ultra Full Clear PASS `2026-12-30`)**: 18×14 autumn-dusk stone mountain fort, dual-route verified (Frontal 7T & East Barricade/Ladder/Chest/Shield-Break 8T), 32 baked Tripo props, GTX 960 `122.9–141.5 FPS`, real Galaxy S26 Ultra full playthrough cleared (`builds/alveria_map_k7_v3.apk`, `175.51 MB`, fixed export-only `WorkerThreadPool` ABBA deadlock between `Cast.open()` `.ctex` `get_image()` and `Kit._stack()`, verified via `--main-pack` Route A `461/461` PASS).
    - **`MAP_R4` (`data/maps/map_r4.json` + `scenes/map_r4_hd2d/` + `BattleCore` generic defense/diversion/reinforcement extension `dc39874` / `64b7bfe`, Galaxy S26 Ultra Real-Device Verified PASS `2026-12-31`)**: 21×15 arid irrigation village, 2-point 8-turn defense, 1-turn telegraphed sluice water shift (with safe shallow-ford protection) & 3-wave telegraphed reinforcements (`same_turn_action=false`), 21 baked Tripo props, 10 official full-anim heroes, all 6 Godot suites `0 failures`, GTX 960 `106.0–142.2 FPS`, `--main-pack` `647/647` PASS, and **Galaxy S26 Ultra (`builds/alveria_map_r4_v1.apk`, `177.96 MB`) real-device controls, FPS, thermals, 8-turn defense feel, and Auto-Suspend resume all verified PASS**.
    - **`MAP_V8` (`data/maps/map_v8.json` + `scenes/map_v8_hd2d/` + `BattleCore` generic escort & operable drawbridge extension `a1ac47b` / `196c7c9` / roof-fade `e4301f7`, Galaxy S26 Ultra Real-Device Verified PASS `2026-12-31`)**: 24×15 warm harbor port city (rainy early dawn), 2-wagon escort to `2×2` pier goal within 12 turns, operable `2×2` canal drawbridge (`lever (8,8)`), zero `1×1` isolated buildings (`42` building tiles strictly `2×2`/`2×3`/L-shaped city blocks = 7 cohesive buildings), 2-wide thoroughfares/pier/north-detour, `persistent_floating_labels=false` (anchor/lever/route floor marks + tap top-left panel), 14 baked Tripo props tucked cleanly against buildings/quays, 10 official full-anim heroes + 3D covered wagons, auto roof-fade above `0.55m` (`H` ON, stencil-masked crisp sprites) + vivid dark-outlined side silhouettes (`H` OFF), all 7 Godot suites `0 failures`, GTX 960 PC 1080p `113.2 FPS` / Mobile-Test `133.1 FPS` (`640/640` independent touch PASS, `--main-pack` PASS), and **Galaxy S26 Ultra (`builds/alveria_map_v8_v1.apk`, `173.18 MB`) real-device visual & playability PASS** (Director praised readability & feel; led directly to locking the Conquest Hard+/Soft-Lunatic difficulty benchmark & prototyping `MAP_V8 暗夜テスト版`).
    - **Locked Mobile Export & True HD-2D Map Readability Golden Rules (from `MAP_K7` + `MAP_R4` + `MAP_V8` Reviews `2026-12-30`–`31`)**:
      1. **Export-Pack Deadlock Ban**: Never call `Texture2D.get_image()` from `WorkerThreadPool` threads on exported `.ctex` builds (load GPU textures directly on main thread) and never block main thread with `WorkerThreadPool.wait_for_group_task_completion()` alongside async loaders.
      2. **Mandatory `--main-pack` Pre-APK Boot Check**: Always run an exported `.pck` boot test on PC before delivering any Android APK.
      3. **Off-Board Framing & Camera Clamp**: Tighten camera pan bounds near playable borders and richly dress off-board margins (terraces, rocks, trees, distant buildings) so non-fort areas match hero architecture quality.
      4. **Multi-Tile Cohesive Architecture & Visual Hierarchy ("Subtraction Art")**: In village/town maps, cluster `house` tiles into **`2×2` / `2×3` / L-shaped cohesive multi-tile buildings** (human-scaled doors, stepped terraces, courtyards) instead of scattered isolated `1×1` miniature cubes that fragment sightlines. Keep walkable lanes/plazas calm & low-contrast (visual rest space) and group decorative crop/foliage beds into clean zones rather than noisy high-contrast 1-tile checkerboards, plus bevel/curb canal edges so traversable routes read in `<1s` even in wide overview.
      5. **Unit Pop in Deep Shadow & Behind Walls**: Apply subtle ambient/rim lift so units standing inside sharp midday building shadows still pop cleanly on mobile screens, draw subtle translucent silhouettes for **all** units standing behind buildings (not only the selected unit), and draw subtle translucent border outlines for occluded reachable move-range tiles.
      6. **Zero Constant Floating World Text Pills & Clear Landmark Focus**: Do **NOT** float persistent dark text banners (`増援 あと1ターン`, `敵 T3`, `分水施設`, `下流倉庫`) over the 3D battlefield (they add wide-view clutter and cover character faces). Instead: (a) use **pure diegetic glowing floor sigils/corner brackets** for reinforcement tiles (keeping tall trees/palms clear of spawn/objective tiles!), (b) make defense/seize objectives **unmistakable 3D landmarks** (banners/canopies/gatehouses), and (c) show exact names & turn counts cleanly inside the top-left terrain panel on tap/hover.
      7. **South-Foreground Open Sightline & Foreground Roof-Fade Rule (from `MAP_V8` Review `2026-12-31`)**: Because the HD-2D camera looks South -> North, **place tall 2-story buildings and walls primarily on the North (back) and East/West flanks, NOT along the South foreground blocking primary combat lanes** (use open quays, low walls, water, or low single-story eaves along the south edge!). Whenever a foreground building must stand south of walkable combat tiles, **fade its obstructing roof cleanly (or open cutaway automatically for any unit behind it)** and render crisp team-colored silhouettes + HP rings clearly on top so units behind houses are NEVER hard to read!
  - **Tripo 3D Generic Props Inventory (`52` Approved GLBs in `godot_project/assets/props/`, Bulk Sprint COMPLETE `2026-12-29`)**: Existing 25 core props (`PROP-01`–`25`, avg `5,385` tris) + **Batch 1 (12 Generic Props, `GEN-01`–`12`, avg `5,308` tris, `docs/tripo_batch1_all12_catalog.png`)** + **Batch 2 (15 Generic Props, `GEN-13`–`27`, Chappy Art-Approved `2026-12-29`, 15/15 first-shot PASS, avg `5,095` tris, `docs/tripo_batch2_all15_catalog.png`)** (`prop_wash_tub_01`, `prop_anvil_hammer_01`, `prop_tent_roll_01`, `prop_censer_01`, `prop_grindstone_01`, `prop_wax_candles_01`, `prop_pannier_pair_01`, `prop_signal_horn_01`, `prop_cheese_board_01`, `prop_hand_quern_01`, `prop_field_drum_01`, `prop_copper_ewer_01`, `prop_sewing_hamper_01`, `prop_arrow_case_01`, `prop_rocking_cradle_01`; all `1 mesh / 1 mat / 1024px` matte `R=0.90, M=0`, bottom-center `y=0`, Y-up, no auto-collision, verified beside `PROP-22` on neutral 1m grid in Godot 4.8). **Placement Notes**: `GEN-19` full-size (`1.16m`) OK, or **`scale 0.85`** (`0.986m`) parallel to grid to fit strictly inside 1 tile; tune `GEN-21` saturation, `GEN-23` drum-head brightness, and `GEN-18` lit-state brightness at placement time without altering raw GLBs. **Reserve Policy**: Bulk Tripo sprint complete at 52 props; keep remaining **`1,600 cr`** in reserve for future on-demand needs. Always use **Image-to-3D** from white-background 3/4 hand-painted matte references (27/27 consecutive first-shot hits). Architecture, terrain, and natural environments remain code/kit-generated.
  - Supports: `C -> B -> A` (multiple partners) + `S` (1 partner only: romance / paired ending & bond bonus).
- **World Map (Alveria Continent)**: Official master `assets_raw/maps/alveria_world_map_v4_master.jpg` (16:9, ~2,700 x 1,500 km). Render high-sat master via Godot antique-map shader (`sat -18%`, `contrast -5%`, parchment `8-12%`, vignette `10-15%`, sepia `~5%`) + dynamic borders/cities/routes/frontlines layers.
- **Story Dialogue Presentation & Art Unification (Approved `2026-12-23`, 100% JSON-driven)**:
  - **3-Layer Story Flow**: (1) Chapter intro narration & route arrows over the antique Alveria World Map shader; (2) Pre/post-battle, Hub & Support bust-portrait conversations over backdrop (with skip/log/auto); (3) In-map camera zoom-in dialogue on the True 1080p HD-2D 3D battlefield for reinforcement telegraphs & boss showdowns.
  - **Backdrop Split**: ChatGPT's warm regional landscape art is used as-is for Hub, Supports, peaceful interludes, and an in-game **Alveria Gallery/Encyclopedia**; tense battlefield dialogues use 10–15 dedicated somber war backdrops (or Godot desaturation/fog/dusk/ember shader over town art).
  - **Portrait 3-Tier Scope & Style Unification (Updated `2026-12-23` — Quota Load Balancing)**: **ChatGPT** owns final in-game bust portraits using the locked **Elias Master Style** (`assets_raw/portraits/elias_default_raw.jpg`: painterly JRPG watercolor-impasto, crisp ink outlines, pure `#FFFFFF` background) so portraits naturally match regional landscapes and preserve Antigravity's image quota for Tripo refs & `64x64px` sprites. Local Python (`tools/cutout_portrait.py`) handles zero-quota alpha cutout & sizing. Major cast (15–25; top 10–12 priority) get 2–4 expressions; chapter bosses/sub-leaders/special townsfolk (e.g., village baker) get 1 fixed portrait; mobs/villagers reuse 6–8 generic portraits. Start with Ch.1's 7–8 characters first.
  - **Sprite Quota Economy, Universal Enemy Pack, Generic Mounts & Animation Workflow (Updated `2026-12-28`)**: 14 base class motion sets (`64x64px` heroes + `128x64px` wide-weapon universal enemies + `144x96px` generic mounts) cover mobs & secondary units at minimal image-gen quota. All 9 core Imperial enemy classes (`enemy_soldier`, `enemy_fighter`, `enemy_armor`, `enemy_mercenary`, `enemy_myrmidon`, `enemy_archer`, `enemy_mage`, `enemy_cleric`, `enemy_boss`) are approved & exported in `godot_project/assets/sprites/enemies/` (`enemies_manifest.json`, `128×64`, right-facing `SE`, `foot_y=60`, `14f` idle/walk/attack + `32f` dedicated attack, 100% hard alpha via `tools/import_chappy_enemies.py`). All **6 Generic Riderless Mount `ref1` Pixel Masters** (`mount_01_warhorse`, `mount_02_pegasus`, `mount_03_imperial_wyvern` [strictly 4-legs + 2-wings `四脚二翼`], `mount_04_armored_warhorse`, `mount_05_dark_pegasus`, `mount_06_revenant_dragon` [strictly 4-legs + 2-wings `四脚二翼`]) are approved & exported in `godot_project/assets/sprites/mounts/` (`mounts_manifest.json`, `144×96`, right-facing `SE`, `foot_y=91`, 0% magenta leak, 0 semi-alpha, pixel-identical saddle anchor `(67,25)` across all 4 equines, extracted via `tools/extract_mounts.py`; handoff pack archived at `assets_raw/mounts/Alveria_Mounts_Ref1_6Pack.zip`).
  - **Approved Character & Mount Animation Division of Labor (`2026-12-28` — Zero Puppet Look + 50% NB3 Quota Economy)**:
    - **All Named Heroes (`#007+`, including mounted/flying classes)**: First generate unified **`64×64px` on-foot `ref1`** via NB3 (`pitch=16.0`, `56px` height, `foot_y=60`, `tools/extract_ref1_wave.py`) so Camp/event/dismount/mounted upper-body proportions stay 100% consistent.
    - **Melee & Bow Named Heroes**: Do **NOT** use Python cut-out puppet rigging for walk/attack (causes moonwalk legs and stiff stick-arm swings). Instead, generate a **single NB3 `2×4` combo sheet (1 shot = Row 1: 4-frame Walk + Row 2: 4-frame Attack/Cast)** -> total **only 2 NB3 shots per full Octopath-grade hero** (`ref1` + `2×4` Walk/Attack; `idle` reuses `ref1` + subtle 1px breath). **Rule**: Reference ONLY the hero's own `ref1_se.png` when the weapon class differs so weapons/stances never bleed across characters. **APPROVED & deployed (`2026-12-29`, 10 full-animation heroes total — Starting 6 + Wave 2A 4/4 COMPLETE!)**: `#007` Miriam (`sprites/miriam/`, open-grimoire cast), `#008` Rocco (`sprites/rocco/`, axe chop), `#010` Sakunosuke (`sprites/sakunosuke/`, katana slash), and `#011` Finn (`sprites/finn/`, Western steel rogue dagger), all `64×64`, `ymax=60`, `0` semi-alpha / `0%` leak!
    - **Magic & Staff Heroes (Alma/Therese/Miriam style)**: Standing tome/staff casts work cleanly with NB3 `ref1` (1 shot) + Chappy face-preserving rig (or NB3 `2×4` when extra expressiveness is desired).
    - **Mounts (6/6 COMPLETE `2026-12-28`!)**: Ground horses (`01_warhorse`, `04_armored_warhorse`) use Chappy's galloping/rearing 14f strips + Codex's 3D charge (`mount_lab_codex`, `d51f9b6`). ALL 4 flying mounts (`02_pegasus`, `03_imperial_wyvern`, `05_dark_pegasus`, `06_revenant_dragon`) now have **APPROVED & installed NB3 `2×2` Mid-Air Wing-Flap strips (`flight_se_4f.png`, `144×112`, 4 frames, `0` semi-alpha / `0%` leak, dragons strictly 4-legs + 2-wings)** ready to pair with Codex's 3D mid-air hover & diagonal dive-strike (`mount_actor.gd` + `mount_strike.gd`).
  - **Protagonist Elias Lindenfeld Production Assets (Approved `2026-12-23`)**:
    - Transparent portrait: `godot_project/assets/portraits/elias_default.png` (`683×1024`, extracted via zero-quota `tools/cutout_portrait.py` from ChatGPT's Elias Master Style #1).
    - `64×64px` Pixel Sprite Pack (`godot_project/assets/sprites/elias/`, `foot_y = 60`, SE facing, `flip_h = true` for SW left, `0.00%` magenta leak, extracted via `tools/extract_elias_anims.py`): `elias_ref1_se.png`, `elias_idle_se_4f.png` / `_8f.png`, `elias_walk_se_4f.png` / `_8f.png`, `elias_attack_se_4f.png` (pure physical steel blade — zero baked slash VFX for Godot `Trail3D`), and `elias_sprite_meta.json`. (1-frame `Down` sprite deferred for later quota refresh.)

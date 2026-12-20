# Alveria Tactics — Core Game Specification (`SPEC.md`)

Last synced from Notion Master Note: `2026-12-21`

> Note: Numeric tables marked `(provisional)` will be re-balanced after final chapter count, map scale, and recruitment pacing are locked in with the Story team.

---

## 1. High-Level Pillars

- **Visuals**: *Octopath Traveler* / *Triangle Strategy* HD-2D aesthetic (painterly watercolor portraits + true-pixel 48x48 `Sprite3D` characters + low-poly 3D diorama terrain & Tripo 3D props + HD-2D shaders).
- **Camera & Battle View**: Fixed-angle 3D diorama (subtle parallax/pan + combat camera zoom-in, NO 360-degree rotation). Map-native combat (no separate FE battle scene) with 3-tier combat VFX.
- **Target Difficulty**: Hardcore tactical puzzle difficulty comparable to (or slightly below) *FE Fates: Conquest* / *Thracia 776*. Full information transparency; NO hidden stats, NO unfair blind-kill traps, NO lazy stat-bloat tuning.
- **Campaign Loop**: Linear high-difficulty campaign (no grinding / no free skirmish maps; estimated 20-30 chapters + optional Gaiden / character maps; final chapter target Lv32-38). Between chapters: Camp/Hub screen (5-layer HD-2D backdrop), Battle Prep, Armory/Shop, Convoy, Class Change, Support Conversations.
- **Controls (PC Mouse + Galaxy S26 Ultra Landscape Touch)**: Direct tile tap/click with **2-step confirmation** (1st tap = preview move & full combat forecast; 2nd tap = execute). Edge quick buttons: Danger Zone toggle, Turn Rewind (with remaining uses), End Turn (with unmoved-unit confirmation).

---

## 2. Core Battle Rules & Formulas (Confirmed)

- **Turn Structure**: Player Phase / Enemy Phase alternating (FE-style).
- **Permadeath & Rewind**: Classic permadeath (lost units permanently leave). Limited-use **Turn Rewind** per map (protects against mis-taps while keeping tactical stakes high).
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
  - `Avoid = AS * 2 + LCK + terrain_avoid`
  - Actual Hit uses **2RN** (average of two 0-99 rolls).
  - `Crit = weapon_crit + floor(SKL / 2) - target_LCK` -> **`damage * 3`** + dark-flash & portrait cut-in.
- **Triangles (Advantage: +1 to +2 Might, +15 Hit / Disadvantage: inverse)**:
  - Physical Weapons: **Sword > Axe > Lance > Sword**
  - Anima Magic: **Fire > Wind > Thunder > Fire**
  - Grand Magic: **Anima (Fire/Wind/Thunder) > Light > Dark > Anima**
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
  - **Bosses & Major Foes (Octopath Shield style)**: **3-5 Shields** (Heavy Armor bosses ~4-5 shields; avoid excessive stacking of high DEF + narrow weakness + damage reduction). **Shield system supersedes Heavy Armor Break Immunity.** Breaking all shields triggers **`SHIELD BREAK!!`**: cannot counter for the remainder of the turn + **1.5x incoming damage** (+ optional suspension of boss-specific passive).

---

## 3. Progression, Classes & Growth (Design Step 1 — Confirmed)

- **Class Freedom**: **Aptitude Branching (Type C)** — each character has a base class + 2-3 aptitude branches.
- **3-Tier Continuous Level Progression (Cap Lv50, 100 EXP per level)**:
  - **Base (Tier 1)**: Lv1+, weapon rank cap `B`, class growth sum `+25% to +35%`
  - **Advanced (Tier 2)**: Lv10+ & required rank `C` & Advanced Seal, rank cap `A`, class growth sum `+35% to +45%`
  - **Master (Tier 3)**: Lv25+ & Master Seal, rank cap `S`, class growth sum `+45% to +55%`
    - Single-weapon Master: Rank `A` (250)
    - Standard Dual Master: Main `B` + Sub `C` (190)
    - Special Dual Master (e.g., Spellblade / 魔剣士): `B + B` (260; requires intermediate class able to wield both + aptitude ×1.15)
- **Promotion Stat Floor (Anti-Abuse)**: Applied **ONLY on the first promotion into each tier** (Base->Advanced, Advanced->Master). Never re-applied on lateral class changes. Applies only to `HP` and the class's key stats, set slightly below average expected growth.
- **Growth Modes**:
  - **Random (Default)**: If a level-up rolls **0 stat gains**, re-roll **once** (if still 0, accept as-is; 1-stat gains are NOT rescued).
  - **Fixed (Selectable at New Game)**: FE Engage cumulative internal point carry-over (100+ -> +1); no 0-pin re-roll rule.
  - Effective growth = `character_growth (300-360% sum) + class_growth_bonus`. Stat caps = `class_cap + character_cap_modifier (-2 to +3)`.
- **Weapon Proficiency (`E -> S`, provisional)**:
  - Thresholds: `E->D: 20`, `D->C: 40 (60)`, `C->B: 70 (130)`, `B->A: 120 (250)`, `A->S: 180 (430)`.
  - Gain per action: Hit (attack/counter) `+2`, Follow-up `+1`, Miss `+1`, Kill `+1`, Combat Art `+1`, Heal/Support Staff `+3`. Aptitude bonus: `×1.15` (float retained internally).
- **Skill Slots (Total 5)**: `1 Personal Skill` (fixed) + `1 Class Skill` (active only while in class, non-transferable) + `3 Free Equippable Slots` (filled by Class Mastery Skills earned at class mastery MAX: provisional Base `25` / Advanced `40` / Master `30-35` valid actions; anti-farming guard on heal/dance/engineer actions).
- **Special / Unique / Secret Classes**: Protagonist Unique Lord line, Dancer (Special, Lv1-50), **Engineer / 工兵** (2-tier: Engineer -> Advanced Engineer; barricades, high-ground ladders, field weapon durability repair), **Spellblade / 魔剣士** (Master/unlockable class).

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
- **Monsters**: 4-6 base families (+ palette swaps -> 12-18 types); Light magic effective against monsters; Large Monster Bosses remain **1x1 tile logical footprint** rendered at **1.5-2x sprite scale** with multi-shield boss rules.

---

## 5. Combat VFX 3-Tier Direction & Stage 1 Prototype

- **VFX Tiers**:
  1. **Normal Attack**: Fast camera zoom + tilt-shift boost, sharp `Trail3D` slash/projectile, 0.05s hitstop, spark particles, brief `OmniLight3D` flash.
  2. **Combat Arts & High Magic**: Subtle scene dim + skill banner + bold elemental `Trail3D` / 3D flame pillar / lightning / screen shockwave distortion.
  3. **Crit & Break**: Watercolor portrait **strip cut-in** + dark flash + strong shake on Crit; 3D shattering shield fragments + brief slow-mo on **`BREAK!!`** / **`SHIELD BREAK!!`**.
  - Dedicated **VFX Lab test scene** for rapid visual tuning + Lightweight VFX toggle.
- **Chapter 1 (Prologue / Vertical Slice)**: **"Twilight Stone Bridge & High-Ground Fortress"**
  - Victory: Defeat High-Ground Boss (3+ shields).
  - Starting 6-Unit Squad (3M/3F): Swordsman (Protagonist), Lancer (F), Heavy Armor Axe (M, Break Immune), Archer (M), Mage Fire/Wind/Thunder (F), Cleric (F).
  - Supports: `C -> B -> A` (multiple partners) + `S` (1 partner only: romance / paired ending & bond bonus).
- **World Map (Alveria Continent)**: Official master `assets_raw/maps/alveria_world_map_v4_master.jpg` (16:9, ~2,700 x 1,500 km). Render high-sat master via Godot antique-map shader (`sat -18%`, `contrast -5%`, parchment `8-12%`, vignette `10-15%`, sepia `~5%`) + dynamic borders/cities/routes/frontlines layers.

# アルヴェリア大陸 3D プロップ量産マスターリスト（Tripo 3D Pro 3,000 cr スプリント）

作成日: `2026-12-21`  
目標期限: **`2027-01-17`**（Pro 3,000 cr 消化）  
正式ルール（`AGENTS.md` 準拠・実測改訂済み）:
- **全モデル `HDモデル → H3.0 - 高速・バランス`（30 cr）統一**: スマートメッシュ（100 cr）や P1.0（35 cr）より安く高精細・超軽量（約 420〜550 KB / 3,800〜8,800 tris）。3,000 cr で最大 100 モデル生成可能！
- **Godot 4.8 必須マット補正**: 全モデル共通 `metallic = 0.0`, `metallic_texture = null`, `roughness_texture = null`, `roughness = 0.86`, `metallic_specular = 0.18`（Normal マップ付きは `normal_scale = 0.55`）
- **総数**: **60 個**（**完了 7 個** + 残り 53 個｜予想消費 **残り約 1,590 cr**・リロール予備 1,200 cr 以上確保）

---

## Tier A：第 1 章「黄昏の石橋と高台の砦」＋全章汎用バトル小物（18 個）

| No | ファイル名（`assets_raw/tripo_3d/`） | プロップ名 | 種別 | タイル目安 | 用途・優先度 | 状態 |
| :-: | :--- | :--- | :-: | :-: | :--- | :-: |
| 01 | `prop_lantern_post_01.glb` | 石のランタン街灯 | Standard | 1×1 (2.0x) | 第1章石橋・街の光源 | **完了** |
| 02 | `prop_wooden_barricade_01.glb` | 木製バリケード | Standard | 1×1 (1.0x) | 第1章防衛線＆工兵設置物 | **完了** |
| 03 | `prop_treasure_chest_01_hd.glb` | 中世の宝箱 | **H3.0** | 1×1 (0.68x) | 戦場宝箱・イベント近接 | **完了** |
| 04 | `prop_fortress_gate_01_hd.glb` | 石造の砦門アーチ（空洞＋開き木扉・厚壁版） | **H3.0** | 3×2 (3.2x) | **第1章最優先**・高台砦の主役門 | **完了** |
| 05 | `prop_iron_brazier_01.glb` | 鉄製かがり火台（ブレイジャー） | **H3.0** | 1×1 (0.78x) | **第1章最優先**・橋と砦の暖色光源 | **完了** |
| 06 | `prop_wooden_ladder_01.glb` | 木製ハシゴ（高台・工兵用） | **H3.0** | 1×1 (1.42x) | **第1章最優先**・高台昇降＆工兵 | **完了** |
| 07 | `prop_stone_rubble_pillar_01.glb` | 崩れた石柱・瓦礫ブロック | **H3.0** | 1×1 (1.05x) | **第1章最優先**・回避+20/守備+1 地形（色味微調整のみ） | **完了** |
| 08 | `prop_crate_sack_stack_01.glb` | 積み木箱＆麻袋セット | Standard | 1×1 | 砦・港・街の汎用遮蔽物 | 未着手 |
| 09 | `prop_barrel_cart_01.glb` | 木樽＆補給荷車 | Standard | 2×1 | 街道・橋の補給隊・遮蔽物 | 未着手 |
| 10 | `prop_weapon_rack_01.glb` | 武器ラック（剣・槍・盾立て） | Standard | 1×1 | 砦・駐屯地・キャンプ画面 | 未着手 |
| 11 | `prop_command_tent_01_hd.glb` | 軍用指揮テント | **H3.0** | 2×2 | 野営ハブ・敵本陣ランドマーク | 未着手 |
| 12 | `prop_stone_signpost_01.glb` | 石の道標・街道マイルストーン | Standard | 1×1 | 街道・分岐点マップの目印 | 未着手 |
| 13 | `prop_stone_parapet_wall_01.glb` | 崩れた石壁・低い欄干パーツ | Standard | 1×1 | 石橋・砦の縁・モジュール配置 | 未着手 |
| 14 | `prop_broadleaf_tree_01.glb` | 広葉樹（塊状デフォルメ樹） | Standard | 1×1 | 森タイル（回避+20/守備+1/移動2） | 未着手 |
| 15 | `prop_pine_tree_01.glb` | 針葉樹・松（山岳・高地用） | Standard | 1×1 | 高台・山岳マップの森タイル | 未着手 |
| 16 | `prop_mossy_boulder_01.glb` | 苔むした大岩クラスター | Standard | 1×1 | 通行不可・崖・川の岩場 | 未着手 |
| 17 | `prop_campfire_pot_01.glb` | 野営の焚き火＆鉄鍋セット | Standard | 1×1 | キャンプ画面・野営マップ光源 | 未着手 |
| 18 | `prop_breakable_crate_01.glb` | 壊せる補給木箱（鉄バンド） | Standard | 1×1 | 破壊ギミック・進路開拓 | 未着手 |

---

## Tier B：主要 7 か国・文化＆戦場プロップ（28 個：各国 4 個）

### 1. レオルディア王国（騎士道・麦穂の誓い・黄金麦穂祭）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 19 | `prop_leoldia_banner_01.glb` | 黄金麦穂の騎士軍旗スタンド | Standard | 王国領の城下・関所・陣地 |
| 20 | `prop_leoldia_knight_statue_hd.glb` | 石造の古騎士像（台座付き） | **H3.0** | 王都・城塞広場のランドマーク |
| 21 | `prop_leoldia_wheat_wagon_01.glb` | 麦俵を積んだ農村荷馬車 | Standard | 穀倉地帯・村落防衛マップ |
| 22 | `prop_leoldia_stone_well_01.glb` | 屋根付き石造りの井戸 | Standard | 村・城下町マップの定番小物 |

### 2. ヴァルガント帝国（皇軍・鉄鋼産業・重装要塞）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 23 | `prop_valgant_iron_banner_01.glb` | 黒鉄の帝国軍旗＆鷹紋柱 | Standard | 帝国要塞・占領地の象徴 |
| 24 | `prop_valgant_field_forge_hd.glb` | 軍用移動鍛冶炉＆鉄床 | **H3.0** | 産業・軍団基地の主役プロップ |
| 25 | `prop_valgant_pavise_wall_01.glb` | 鉄鋲張りの重装移動盾・鉄柵 | Standard | 帝国軍の前線防衛バリケード |
| 26 | `prop_valgant_ballista_hd.glb` | 帝国式攻城バリスタ（大型弩） | **H3.0** | 遠距離ギミック・要塞攻略戦 |

### 3. リヴェルナ共和国（大評議会・海運・金融・運河港）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 27 | `prop_riverna_harbor_crane_hd.glb` | 港湾の木製クレーン＆交易荷 | **H3.0** | 交易港マップの主役ランドマーク |
| 28 | `prop_riverna_market_stall_01.glb` | 商業都市の天幕付き露店屋台 | Standard | 市場・市街戦マップの遮蔽物 |
| 29 | `prop_riverna_mooring_bollard_01.glb` | 運河の係留柱・ロープ・鉄錨 | Standard | 港・運河沿いタイルの装飾 |
| 30 | `prop_riverna_fountain_01.glb` | 石造りの広場噴水 | Standard | 共和国市街・評議会広場 |

### 4. グランフェルド連邦（七州・山岳防衛・街道・工兵）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 31 | `prop_granfeld_watchtower_hd.glb` | 山岳関所の石造見張り台ベース | **H3.0** | 峠・山岳防衛戦の拠点 |
| 32 | `prop_granfeld_mountain_fence_01.glb` | 峠の丸太防衛柵・関所バー | Standard | 山道・関所マップの封鎖線 |
| 33 | `prop_granfeld_engineer_kit_01.glb` | 工兵資材箱＆つるはし・杭束 | Standard | 連邦工兵部隊の補給ポイント |
| 34 | `prop_granfeld_cairn_beacon_01.glb` | 山岳の石積みケルン＆狼煙台 | Standard | 霧・高地マップの視界目印 |

### 5. シルヴァレイン王国（森林戦・月白弓・古樹）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 35 | `prop_sylvarain_moon_stele_hd.glb` | 月白の古代石碑・森の祭壇 | **H3.0** | 聖域・森林防衛の主役オブジェクト |
| 36 | `prop_sylvarain_tree_stand_01.glb` | 森の弓兵用・木製見張りやぐら | Standard | 森林戦の高所弓ポジション |
| 37 | `prop_sylvarain_vine_arch_01.glb` | 蔦の絡まる白い石の古柱アーチ | Standard | エルフ／森林遺跡の門 |
| 38 | `prop_sylvarain_herb_shelf_01.glb` | 森の薬草乾燥棚＆ランタン籠 | Standard | 森林集落・癒し手の拠点 |

### 6. アルタン草原連合（五大部族・白馬・遊牧ゲル）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 39 | `prop_altan_yurt_tent_hd.glb` | 遊牧部族の円形天幕（ゲル） | **H3.0** | 草原拠点・首都オルディン |
| 40 | `prop_altan_hitching_post_01.glb` | 馬繋ぎ柵・鞍・革水袋 | Standard | 騎馬隊陣地・草原集落 |
| 41 | `prop_altan_horsetail_banner_01.glb` | 五大部族の馬尾旗（トゥグ） | Standard | 草原連合の陣旗・指揮点 |
| 42 | `prop_altan_hearth_pit_01.glb` | 草原の石囲い焚き火台 | Standard | 野営・サルナ祭の光源 |

### 7. ザハリア王朝（砂漠兵站・七省制・星読祭）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 43 | `prop_zaharia_armillary_hd.glb` | 星読の真鍮天球儀と石台座 | **H3.0** | 王朝宮殿・星読祭ランドマーク |
| 44 | `prop_zaharia_sandstone_arch_01.glb` | 砂岩の日干し煉瓦アーチ門 | Standard | 砂漠都市・オアシス砦 |
| 45 | `prop_zaharia_bazaar_canopy_01.glb` | 彩色織物の日除け天幕 | Standard | 砂漠の宿場・兵站基地 |
| 46 | `prop_zaharia_water_jars_01.glb` | 兵站用の素焼き大水甕＆荷袋 | Standard | 砂漠マップの補給物資 |

---

## Tier C：東方島嶼「瑞凪自治領」＆「自由都市ラグセリア」（10 個）

### 瑞凪自治領（八汐諸島：花守京・潮見城・緋岳島・八汐水軍）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 47 | `prop_mizunagi_torii_gate_hd.glb` | 朱塗りの鳥居／和風城門アーチ | **H3.0** | 花守御所・常葉島の象徴 |
| 48 | `prop_mizunagi_stone_lantern_01.glb` | 苔むした和風の石灯籠 | Standard | 花守京の運河街・参道の光源 |
| 49 | `prop_mizunagi_sakura_tree_hd.glb` | 満開の桜の大木（塊状フォルム） | **H3.0** | 花守京の並木・春の戦場 |
| 50 | `prop_mizunagi_jinmaku_banner_01.glb` | 和風陣幕＆双波紋の幟旗 | Standard | 潮見城・鳴海家＆八汐水軍陣地 |
| 51 | `prop_mizunagi_river_boat_01.glb` | 提灯付きの和風荷舟 | Standard | 運河・朝凪港・千帆津の接舷戦 |
| 52 | `prop_mizunagi_katana_forge_01.glb` | 緋岳島の鍛冶炉＆刀掛け | Standard | 緋岳島「火と鉄の里」マップ |
| 53 | `prop_mizunagi_waterwheel_01.glb` | 運河の木製水車 | Standard | 花守京の運河・穂波村 |

### 自由都市ラグセリア（双鍵紋・白岩島・港共和国）
| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 54 | `prop_lagseria_lighthouse_hd.glb` | 双鍵紋の白岩港湾灯台ベース | **H3.0** | 白岩島防衛戦の主役ランドマーク |
| 55 | `prop_lagseria_olive_balustrade_01.glb` | オリーブ鉢植え＆白い石欄干 | Standard | ラグセリア市街・執政官広場 |
| 56 | `prop_lagseria_coastal_supply_01.glb` | 海峡警備隊の補給木箱＆錨砲架 | Standard | 港湾防衛・海峡マップ |

---

## Tier D：終盤・ボス戦・特殊ギミック用ランドマーク（4 個）

| No | ファイル名 | プロップ名 | 種別 | 用途 |
| :-: | :--- | :--- | :-: | :--- |
| 57 | `prop_ancient_altar_hd.glb` | 古代神殿の刻印祭壇・魔法台座 | **H3.0** | 終盤神殿・制圧目標 |
| 58 | `prop_royal_throne_hd.glb` | 王宮の石と真鍮の玉座 | **H3.0** | 玉座制圧・ボス決戦マップ |
| 59 | `prop_fortress_wood_door_01.glb` | 鉄鋲張りの両開き砦扉（破壊用） | Standard | 扉破壊・鍵開けギミック |
| 60 | `prop_ancient_monolith_01.glb` | 古びた封印石・戦場慰霊碑 | Standard | イベント・増援封鎖ポイント |

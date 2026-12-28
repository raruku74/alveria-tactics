# Alveria Tactics 音・フォント調達リスト

調査日: 2026-12-25　調査番号: ALVERIA-SOUND-R01（v3）

## 結論

- 80枠すべてに、すぐ鳴らせるファイルを入れた。戦闘SE 50、UI 10、マップ 9、BGM 11（予備1曲を含む）。書き出したファイルは108個。
- フォントは5書体、7ファイルを入れた。
- 本作は個人プレイ専用（配布なし、非商用）なので、今の選曲のまま使うとラルクが決めた（2026-12-25）。素材はすべて無料で使える。クレジット表示が要るのは、ゲームを人に渡す時。
- 試聴して採用が決まった曲（ラルク、2026-12-25）: `bgm_ch01_dusk_battle`、`bgm_battle_tense`、`bgm_council`、`bgm_sortie_prep`、`bgm_victory`、`bgm_gameover`、`bgm_talk_somber`。試聴用MP3に入れたSEも、`se_hit_armor` と `se_ice_large` を除いてOK。
- v3で変えた枠（試聴待ち）: `bgm_boss`、`bgm_camp`、`bgm_oldmap_narration`、`bgm_talk_daily`（追加）、`se_hit_armor`、`se_ice_large`、`se_wind_large`。
- 選定は、題名、作者の説明、測定値で行った。**私は音を聴けないので、v3で変えた枠と、試聴用MP3に入れていないSEが場面に合うかは未確認。** 合わない枠は、各表の「差し替え候補」から選べる。

## ライセンスの早見表

| ライセンス | 元素材の数 | 自分だけで遊ぶ | ゲームを人に渡す時 |
|---|---|---|---|
| CC0 | 41 | 自由 | 自由。クレジット不要 |
| CC BY 4.0 / 3.0 | 51 | 可 | クレジットと、加工したことの表示が必要 |
| CC BY-SA 4.0 / 3.0 | 9 | 可 | 上に加え、加工した音も同じライセンスで公開 |
| GNU GPL v2 以降 | 31 | 可 | GPLの条件（ライセンス文の添付、元データの提供など）に従う |
| SIL OFL 1.1（フォント） | 7 | 可 | OFL.txt を添える。フォント単体の販売は禁止 |

元素材は 132 個。クレジットが要る素材を含む枠は 71、CC0だけの枠は 9。

**注意（人に渡す場合）:** GPLの音がゲーム全体の条件にどう影響するかは、解釈が分かれる可能性があり、ここでは判断していない。`se_katana_slash`、`map_chest_open`、`map_barricade_break` は、GPLとCC BY 4.0の音を1つに混ぜている。公開や配布を決めた時は、GPLの枠を先に差し替えるのが無難（提案、未承認）。

## 入れた音の一覧

「元素材」の番号は、下の「元素材 132 個」の表に対応する。長さは書き出し後。複数ファイルの枠は最初の1つ。

### 戦闘SE（50枠）

| id | 用途 | ファイル数 / 長さ | 元素材 | ライセンス | 作り方 | 差し替え候補（手動） |
|---|---|---|---|---|---|---|
| `se_sword_slash` | 剣・斬撃。剣の通常攻撃が当たった時 | 1 / 0.4秒 | 1 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[剣で斬る2](https://soundeffect-lab.info/sound/battle/)」 |
| `se_katana_slash` | 刀・斬撃。刀（剣枠）の攻撃。瑞凪の武器用 | 1 / 0.6秒 | 2, 3 | CC BY 4.0、GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[刀で斬る5](https://soundeffect-lab.info/sound/battle/)」 |
| `se_spear_thrust` | 槍・突き。槍、薙刀の攻撃が当たった時 | 1 / 0.3秒 | 4 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[刀で斬る4（突くイメージ）](https://soundeffect-lab.info/sound/battle/)」 |
| `se_axe_heavy` | 斧・重撃。斧の攻撃が当たった時 | 1 / 0.3秒 | 5, 6 | GNU GPL v2+、CC0 | 重ねて作成 | 効果音ラボ「[斧で斬る1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_bow_shoot` | 弓・発射から命中。弓、和弓の攻撃 | 1 / 0.7秒 | 7 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[弓矢を放つ／弓矢が刺さる](https://soundeffect-lab.info/sound/battle/)」 |
| `se_crossbow_shoot` | 重弩・発射。重弩、固定砲台の攻撃 | 1 / 1.0秒 | 8, 9 | GNU GPL v2+、CC0 | 重ねて作成 | Kenney Impact Sounds「[パック内から選ぶ](https://kenney.nl/assets/impact-sounds)」 |
| `se_shuriken_throw` | 手裏剣・投げる。暗器の攻撃 | 1 / 0.6秒 | 10 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[手裏剣を投げる](https://soundeffect-lab.info/sound/battle/battle2.html)」 |
| `se_fist_punch` | 格闘・拳。格闘、籠手の1撃目 | 4 / 0.5秒 | 11, 12, 13, 14 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[重いパンチ1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_fist_kick` | 格闘・蹴り。格闘の2撃目、追撃 | 3 / 0.5秒 | 15, 16, 17 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[重いキック1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_javelin_throw` | 投槍。手槍の間接攻撃 | 1 / 0.6秒 | 18, 4 | GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[ナイフを投げる](https://soundeffect-lab.info/sound/battle/battle2.html)」 |
| `se_handaxe_throw` | 投斧。手斧の間接攻撃 | 1 / 0.5秒 | 19 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[ブーメラン](https://soundeffect-lab.info/sound/battle/battle2.html)」 |
| `se_weapon_miss` | 空振り。攻撃を外した時、かわした時 | 3 / 0.2秒 | 20, 21, 22 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[剣の素振り2](https://soundeffect-lab.info/sound/battle/)」 |
| `se_combat_art` | 戦技の発動。暗転と技名バナーに合わせる | 1 / 2.8秒 | 23, 24 | CC0 | 重ねて作成 | 効果音ラボ「[超必殺技発動](https://soundeffect-lab.info/sound/battle/)」 |
| `se_magic_cast` | 魔法・詠唱。魔法陣が出る時（全属性で共用） | 1 / 2.1秒 | 25 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[魔法陣を展開](https://soundeffect-lab.info/sound/battle/)」 |
| `se_fire_small` | 炎魔法・下級。ファイアーなど | 1 / 0.9秒 | 26 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[火炎魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_fire_large` | 炎魔法・上級。ボルガノン、メティオなど | 1 / 1.9秒 | 26, 27 | GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[火炎魔法3](https://soundeffect-lab.info/sound/battle/)」 |
| `se_wind_small` | 風魔法・下級。ウインドなど | 1 / 1.3秒 | 28 | CC BY-SA 4.0 | 1音を整形 | 効果音ラボ「[風魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_wind_large` | 風魔法・上級。エクスカリバー、トルネードなど | 1 / 2.1秒 | 29, 28, 30, 31, 32 | CC0、CC BY-SA 4.0 | 重ねて作成 | 効果音ラボ「[風が吹く4（竜巻発生）](https://soundeffect-lab.info/sound/animal/)」 |
| `se_thunder_small` | 雷魔法・下級。サンダーなど | 1 / 1.4秒 | 33, 34 | CC0、GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[雷魔法2](https://soundeffect-lab.info/sound/battle/)」 |
| `se_thunder_large` | 雷魔法・上級。トロン、サンダーストームなど | 1 / 5.4秒 | 34, 35 | GNU GPL v2+、CC0 | 重ねて作成 | 効果音ラボ「[雷魔法4](https://soundeffect-lab.info/sound/battle/)」 |
| `se_ice_small` | 氷魔法・下級。アイスなど | 1 / 0.7秒 | 36, 37 | CC0 | 重ねて作成 | 効果音ラボ「[氷魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_ice_large` | 氷魔法・上級。ブリザード、コキュートス、浅瀬の凍結 | 1 / 3.0秒 | 36, 38, 39, 40, 41, 42 | CC0、CC BY 4.0 | 重ねて作成 | 効果音ラボ「[氷魔法3](https://soundeffect-lab.info/sound/battle/)」 |
| `se_light_small` | 光魔法・下級。ライトなど | 1 / 1.5秒 | 43 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[回復魔法4（神聖な光）](https://soundeffect-lab.info/sound/battle/)」 |
| `se_light_large` | 光魔法・上級。ディヴァイン、パージ、オーラ | 1 / 2.4秒 | 44, 45 | GNU GPL v2+、CC0 | 重ねて作成 | 効果音ラボ「[聖魔法](https://soundeffect-lab.info/sound/battle/)」 |
| `se_dark_small` | 闇魔法・下級。ミィル、ミアズマなど | 1 / 1.0秒 | 46 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[重力魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_dark_large` | 闇魔法・上級。ルナ、フェンリルなど | 1 / 4.5秒 | 47, 48 | GNU GPL v2+、CC0 | 重ねて作成 | 効果音ラボ「[暗黒魔法](https://soundeffect-lab.info/sound/battle/)」 |
| `se_dark_drain` | 闇魔法・吸収。リザイアでHPを吸う時 | 1 / 1.0秒 | 49, 46 | CC0、GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[HP吸収魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_heal` | 回復杖。ライブなど単体回復 | 1 / 1.8秒 | 50 | CC BY-SA 3.0 | 1音を整形 | 効果音ラボ「[回復魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_heal_area` | 回復杖・範囲。リザーブなど範囲回復 | 1 / 2.1秒 | 50, 42 | CC BY-SA 3.0、CC0 | 重ねて作成 | 効果音ラボ「[回復魔法3](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_cure` | 治療杖。レストで状態異常を治す | 1 / 1.8秒 | 51, 52 | GNU GPL v2+、CC0 | 重ねて作成 | 効果音ラボ「[ステータス治療1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_sleep` | 状態異常杖・スリープ。スリープ、フリーズなど動きを止める杖 | 1 / 1.7秒 | 53 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[毒魔法2](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_silence` | 状態異常杖・サイレス。サイレスで魔法を封じる | 1 / 2.9秒 | 54 | CC BY-SA 4.0 | 1音を整形 | 効果音ラボ「[魔法反射](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_warp` | 移動杖。ワープ、レスキュー、ドロー | 1 / 0.7秒 | 55 | CC BY 3.0 | 1音を整形 | 効果音ラボ「[ワープ](https://soundeffect-lab.info/sound/battle/)」 |
| `se_staff_shield` | 補助杖。マジックシールド、能力上昇 | 1 / 2.0秒 | 56 | CC BY-SA 4.0 | 1音を整形 | 効果音ラボ「[ステータス上昇魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_debuff` | 能力低下。暗器のデバフ、ミアズマの弱体 | 1 / 0.9秒 | 57 | CC0 | 1音を整形 | 効果音ラボ「[毒魔法1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_hit_flesh` | 被弾・軽装。布、革の相手に当たった時 | 3 / 0.5秒 | 58, 59, 60, 61, 62 | CC BY 4.0、CC0 | 重ねて作成 | 効果音ラボ「[打撃2](https://soundeffect-lab.info/sound/battle/)」 |
| `se_hit_armor` | 被弾・鎧。重装、金属鎧に当たった時 | 5 / 0.8秒 | 63, 64, 6, 65, 66, 32, 67 | CC BY 4.0、CC BY 3.0、CC0 | 重ねて作成 | 効果音ラボ「[ロボットを強く殴る1](https://soundeffect-lab.info/sound/battle/)」 |
| `se_hit_nodamage` | ノーダメージ。0ダメージではじかれた時 | 1 / 0.7秒 | 68 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[盾で防御](https://soundeffect-lab.info/sound/battle/)」 |
| `se_effective_hit` | 特効ヒット。特効武器、弓の飛行特効が当たった時 | 1 / 1.7秒 | 69, 70 | GNU GPL v2+、CC0 | 重ねて作成 | 効果音ラボ「[斧で斬る2（クリティカル）](https://soundeffect-lab.info/sound/battle/)」 |
| `se_critical_flash` | 必殺・キラーン。帯カットインの光る瞬間 | 1 / 0.7秒 | 71, 72 | CC0、CC BY 4.0 | 重ねて作成 | 効果音ラボ「[きらーん2（刃物）](https://soundeffect-lab.info/sound/anime/)」 |
| `se_critical_hit` | 必殺・命中。必殺の一撃が当たる瞬間 | 1 / 2.2秒 | 73, 39 | CC BY 4.0、CC0 | 重ねて作成 | 効果音ラボ「[必殺技ヒット](https://soundeffect-lab.info/sound/battle/)」 |
| `se_break` | BREAK・砕ける。相性有利や特効で反撃を封じた時 | 1 / 1.1秒 | 41, 6, 74 | CC BY 4.0、CC0 | 重ねて作成 | 効果音ラボ「[ガラスが割れる2](https://soundeffect-lab.info/sound/battle/)」 |
| `se_shield_crack` | シールド削り。ボスのシールドが1枚減った時 | 1 / 0.9秒 | 75, 40 | CC BY 4.0 | 重ねて作成 | 効果音ラボ「[ガラスにひびが入る](https://soundeffect-lab.info/sound/battle/)」 |
| `se_shield_break` | SHIELD BREAK・大破。ボスのシールドが0になった時 | 1 / 3.2秒 | 76, 41, 40, 67 | CC0、CC BY 4.0 | 重ねて作成 | 効果音ラボ「[岩が真っ二つに割れる](https://soundeffect-lab.info/sound/battle/)」 |
| `se_unit_defeat` | 撃破。敵のHPが0になり消える時 | 1 / 1.3秒 | 9, 77 | CC0 | 重ねて作成 | 効果音ラボ「[倒れる](https://soundeffect-lab.info/sound/battle/)」 |
| `se_ally_lost` | 味方のロスト。味方が永久離脱する時 | 1 / 3.6秒 | 78 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[絶望](https://soundeffect-lab.info/sound/anime/)」 |
| `se_weapon_broken` | 武器の破損。耐久が0になり武器が消える時 | 1 / 0.4秒 | 65, 79 | CC BY 4.0、CC0 | 重ねて作成 | 80 CC0 RPG SFX「[Metalの3種から選ぶ](https://opengameart.org/content/80-cc0-rpg-sfx)」 |
| `se_level_up` | レベルアップ。レベルアップ画面が出る時 | 1 / 1.8秒 | 80 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[レベルアップ](https://soundeffect-lab.info/sound/anime/)」 |
| `se_stat_up` | 能力上昇のピン。能力が1つ上がるたび | 5 / 0.5秒 | 81, 82, 83, 84, 85 | CC0 | 1音を整形 | 効果音ラボ「[決定ボタンを押す13](https://soundeffect-lab.info/sound/button/)」 |
| `se_class_change` | クラスチェンジ。転職の光と新しい姿が出る時 | 1 / 3.8秒 | 86, 87, 88 | CC0、CC BY 4.0 | 重ねて作成 | Kenney Music Jingles「[パック内から選ぶ](https://kenney.nl/assets/music-jingles)」 |

### UI SE（10枠）

| id | 用途 | ファイル数 / 長さ | 元素材 | ライセンス | 作り方 | 差し替え候補（手動） |
|---|---|---|---|---|---|---|
| `ui_cursor_move` | カーソル移動。マス、項目の移動 | 1 / 0.0秒 | 89 | CC0 | 1音を整形 | 効果音ラボ「[カーソル移動12](https://soundeffect-lab.info/sound/button/)」 |
| `ui_confirm` | 決定。決定、2タップ目の実行 | 1 / 0.2秒 | 90 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[決定ボタンを押す14](https://soundeffect-lab.info/sound/button/)」 |
| `ui_cancel` | キャンセル。戻る、選択の取り消し | 1 / 0.2秒 | 91 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[キャンセル8](https://soundeffect-lab.info/sound/button/)」 |
| `ui_error` | 不可ブザー。移動、攻撃できない時 | 1 / 0.6秒 | 92 | CC0 | 1音を整形 | 効果音ラボ「[ビープ音5](https://soundeffect-lab.info/sound/button/)」 |
| `ui_menu_open` | メニューを開く。行動メニュー、戦闘予測パネル | 1 / 0.4秒 | 93 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[メニューを開く4](https://soundeffect-lab.info/sound/button/)」 |
| `ui_danger_toggle` | 危険エリア表示。敵の攻撃範囲の一括表示 | 1 / 0.3秒 | 94 | CC0 | 1音を整形 | 効果音ラボ「[警告音1](https://soundeffect-lab.info/sound/button/)」 |
| `ui_phase_player` | 自軍フェーズ。自軍フェーズの帯が出る時 | 1 / 1.8秒 | 95 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[ラッパのファンファーレ](https://soundeffect-lab.info/sound/anime/)」 |
| `ui_phase_enemy` | 敵軍フェーズ。敵軍フェーズの帯が出る時 | 1 / 3.2秒 | 96 | GNU GPL v2+ | 1音を整形 | 効果音ラボ「[ほら貝](https://soundeffect-lab.info/sound/anime/)」 |
| `ui_time_rewind` | 時戻し。1行動巻き戻す時 | 1 / 1.8秒 | 88, 29, 97 | CC0 | 重ねて作成 | 効果音ラボ「[スローモーション突入](https://soundeffect-lab.info/sound/battle/)」 |
| `ui_item_get` | アイテム入手。宝箱、村、ドロップの入手 | 1 / 2.4秒 | 98 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[アイテムを入手1](https://soundeffect-lab.info/sound/anime/)」 |

### マップSE（9枠）

| id | 用途 | ファイル数 / 長さ | 元素材 | ライセンス | 作り方 | 差し替え候補（手動） |
|---|---|---|---|---|---|---|
| `map_chest_open` | 宝箱を開ける。宝箱を開けた時 | 1 / 1.4秒 | 99, 100 | CC BY 4.0、GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[宝箱を開ける](https://soundeffect-lab.info/sound/anime/)」 |
| `map_chest_close` | 宝箱を閉じる。中身を取り終えた時 | 1 / 1.4秒 | 101 | CC BY 4.0 | 1音を整形 | Kenney RPG Audio「[パック内から選ぶ](https://kenney.nl/assets/rpg-audio)」 |
| `map_barricade_break` | バリケード破壊。木のバリケード、柵が壊れた時 | 1 / 1.4秒 | 102, 5, 103 | CC BY 4.0、GNU GPL v2+ | 重ねて作成 | 効果音ラボ「[パンチで壁を破壊](https://soundeffect-lab.info/sound/battle/)」 |
| `map_gate_break` | 城門の破壊。城門、扉が破られた時 | 1 / 3.0秒 | 104, 102 | CC BY-SA 4.0、CC BY 4.0 | 重ねて作成 | 効果音ラボ「[建物が大きく崩れる1](https://soundeffect-lab.info/sound/battle/)」 |
| `map_foot_infantry` | 足音・歩兵。歩兵の移動（1歩ずつ鳴らす） | 5 / 0.4秒 | 105, 106, 107, 108, 109 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[土の上を歩く](https://soundeffect-lab.info/sound/various/)」 |
| `map_foot_stone` | 足音・歩兵（石畳）。石橋、砦の床の移動 | 5 / 0.2秒 | 110, 111, 112, 113, 114 | CC BY 4.0 | 1音を整形 | 効果音ラボ「[革靴で歩く](https://soundeffect-lab.info/sound/various/)」 |
| `map_foot_armor` | 足音・重装。重装の移動（1歩ずつ鳴らす） | 4 / 0.2秒 | 115, 116, 117, 118, 119 | CC BY 3.0、CC0 | 重ねて作成 | 効果音ラボ「[鎧の騎士が歩く](https://soundeffect-lab.info/sound/battle/)」 |
| `map_foot_horse` | 足音・騎馬。騎馬の移動 | 1 / 0.9秒 | 120 | GNU GPL v2+ | 1音を整形 | Freesound（CC0）「[R13-10-Horse Gallop.wav](https://freesound.org/people/craigsmith/sounds/479682/)」 |
| `map_foot_flying` | 羽ばたき・飛行。飛行の移動 | 1 / 0.7秒 | 121 | GNU GPL v2+ | 1音を整形 | Freesound（CC0）「[Wing Flap 1.wav](https://freesound.org/people/_stubb/sounds/389634/)」 |

### BGM（11枠）

| id | 用途 | ファイル数 / 長さ | 元素材 | ライセンス | 作り方 | 差し替え候補（手動） |
|---|---|---|---|---|---|---|
| `bgm_ch01_dusk_battle` | 第1章・夕暮れの戦場。第1章マップの通常曲 | 1 / 169.7秒 | 122 | GNU GPL v2+ | 「The City Falls」／ループ（加工済み） | OpenTracks（旧DOVA-SYNDROME）「[英雄たちの戦場／巽 良太](https://opentracks.com/bgm/detail/13539)」 |
| `bgm_battle_tense` | 緊迫した戦場。増援、敵の攻勢、城門前 | 1 / 241.6秒 | 123 | GNU GPL v2+ | 「Siege of Laurelmor」／ループ（加工済み） | PeriTune「[BattleField4](https://peritune.com/blog/2019/02/15/battlefield4/)」 |
| `bgm_boss` | ボス戦。敵将との決戦 | 1 / 179.4秒 | 124 | CC BY-SA 4.0 | 「Juggernaut」／ループ（加工済み） | PeriTune「[EpicBattle_Deity](https://peritune.com/blog/2022/05/09/epicbattle_deity/)」 |
| `bgm_camp` | 拠点・野営地。焚き火の拠点メニュー | 1 / 80.7秒 | 125 | GNU GPL v2+ | 「Traveling Minstrels」／ループ（加工済み） | PeriTune「[Poema2](https://peritune.com/blog/2020/11/13/poema2/)」 |
| `bgm_talk_somber` | シリアス・切ない会話。支援会話や、重い場面の会話 | 1 / 190.7秒 | 126 | CC BY-SA 3.0 | 「Town Theme」／ループ（加工済み） | PeriTune「[Snowy_Village2](https://peritune.com/blog/2021/01/08/snowy_village2/)」 |
| `bgm_council` | 緊迫した軍議。作戦室、開戦前の会話 | 1 / 206.0秒 | 127 | GNU GPL v2+ | 「Into the Shadows」／ループ（加工済み） | 魔王魂「[戦術的構想](https://maou.audio/bgm_fantasy12/)」 |
| `bgm_oldmap_narration` | 古地図のナレーション。大陸地図と戦況の語り | 1 / 86.6秒 | 128 | CC BY-SA 4.0 | 「Return to Wesnoth」／ループ（加工済み） | PeriTune「[Misty_Hollow](https://peritune.com/blog/2024/10/23/misty_hollow/)」 |
| `bgm_sortie_prep` | 出撃準備（予備枠）。編成、装備の画面 | 1 / 136.1秒 | 129 | GNU GPL v2+ | 「Loyalists」／ループ（加工済み） | OpenTracks（旧DOVA-SYNDROME）「[作戦会議／shimtone](https://opentracks.com/bgm/detail/8579)」 |
| `bgm_victory` | 勝利ファンファーレ。敵将を倒した時（ループなし） | 1 / 5.3秒 | 130 | CC BY 4.0 | 「Victory Orchestral 03」／1回だけ | PeriTune「[Result_Celtic](https://peritune.com/blog/2021/03/18/result_celtic/)」 |
| `bgm_gameover` | ゲームオーバー。主人公の撃破、敗北（ループなし） | 1 / 13.0秒 | 131 | GNU GPL v2+ | 「Defeat 2」／1回だけ | 効果音ラボ「[呪いの旋律](https://soundeffect-lab.info/sound/anime/)」 |
| `bgm_talk_daily` | 明るい日常会話。パン屋、仲間との談笑 | 1 / 179.2秒 | 132 | CC BY-SA 3.0 | 「Harvest Festival」／ループ（加工済み） | PeriTune「[Village_Fete](https://peritune.com/blog/2024/04/12/village_fete/)」 |

### 使い回している音

次の素材は2つの枠で使っている。似て聞こえたら、片方を差し替える。

- spear.ogg: `se_spear_thrust`、`se_javelin_throw`
- axe.ogg: `se_axe_heavy`、`map_barricade_break`
- impact-heavy-hard.wav: `se_axe_heavy`、`se_hit_armor`、`se_break`
- impact-deep-firm.wav: `se_crossbow_shoot`、`se_unit_defeat`
- flame-big.ogg: `se_fire_small`、`se_fire_large`
- gust.wav: `se_wind_small`、`se_wind_large`
- reverse-whoosh-long-strong.wav: `se_wind_large`、`ui_time_rewind`
- impact-deep-hard.wav: `se_wind_large`、`se_hit_armor`
- lightning.ogg: `se_thunder_small`、`se_thunder_large`
- freeze.ogg: `se_ice_small`、`se_ice_large`
- cinematic-slam-big.wav: `se_ice_large`、`se_critical_hit`
- GLASBrk_GlassBottleBreak_OS_01.ogg: `se_ice_large`、`se_shield_crack`、`se_shield_break`
- GLASBrk_WindowPaneSmallBreak_OS_01.ogg: `se_ice_large`、`se_break`、`se_shield_break`
- shimmer-long-soft.wav: `se_ice_large`、`se_staff_heal_area`
- magic-dark.ogg: `se_dark_small`、`se_dark_drain`
- heal.ogg: `se_staff_heal`、`se_staff_heal_area`
- METLImpt_MetalObjDrop_OS_01.ogg: `se_hit_armor`、`se_weapon_broken`
- METLImpt_MetalObjDrop_OS_04.ogg: `se_hit_armor`、`se_shield_break`
- shimmer-long-sparkle.wav: `se_class_change`、`ui_time_rewind`
- WOODImpt_LargeWoodDrop_OS_01.ogg: `map_barricade_break`、`map_gate_break`

## 手動で入れる候補

ログインが必要、一括ダウンロードを提供していない、または元ファイルの再配布が禁止、のどれかなのでZIPには入れていない。ページのURLは上の表の「差し替え候補」にある。保存名は `raw/manual/<id>.mp3`（wav / ogg / flac / m4a も可）。置いてから整形スクリプトを動かすと、音量までそろえて差し替わる。

| 配布元 | 候補の数 | 費用と登録 | クレジット | 元ファイルの再配布 | 根拠 |
|---|---|---|---|---|---|
| 効果音ラボ | 64 | 無料、登録なし。一括DLの提供なし | 不要 | 禁止。AI学習への利用も禁止 | https://soundeffect-lab.info/agreement/ |
| PeriTune | 7 | 無料 | 必要（CC BY 4.0、「PeriTune」）。候補は2026年2月以前の曲 | CC BY 4.0 の範囲で可 | https://peritune.com/about/ |
| OpenTracks（旧DOVA-SYNDROME） | 2 | 無料。DLにアカウント登録が必要と表示 | 原則不要 | 禁止。AI学習への利用も禁止 | https://opentracks.com/help/articles/license/ |
| 魔王魂 | 1 | 無料 | 任意（「音楽：魔王魂」） | 禁止 | https://maou.audio/rule/ |
| Freesound（CC0） | 2 | 無料。DLにログインが必要 | 不要（CC0の音だけ選んだ） | 可 | 各音のページ |
| Kenney | 3 | 無料、登録なし | 不要（CC0） | 可。今回の環境から取得できず未収録 | 各パックのページ |
| 80 CC0 RPG SFX | 1 | 無料（OpenGameArt） | 不要（CC0） | 可。今回の環境から取得できず未収録 | https://opengameart.org/content/80-cc0-rpg-sfx |

DOVA-SYNDROMEは2026年9月15日にOpenTracksへ名前が変わった（告知: https://opentracks.com/news/detail/7 ）。

### ほかに確認した候補

- CC0の効果音パック: [Kenney RPG Audio](https://kenney.nl/assets/rpg-audio)（50音）、[Impact Sounds](https://kenney.nl/assets/impact-sounds)（130音）、[Interface Sounds](https://kenney.nl/assets/interface-sounds)（100音）、[Music Jingles](https://kenney.nl/assets/music-jingles)（85音）
- 時戻しの別案: [SFX Reverse time](https://freesound.org/people/xkeril/sounds/715070/)（CC0、ログインが必要）
- 剣の素振りの別案: [Fast Sword Swing](https://freesound.org/people/qubodup/sounds/60004/)（CC0、ログインが必要）
- ボス曲の別案: [Primal Carnage](https://www.scottbuckley.com.au/library/primal-carnage/)（Scott Buckley、CC BY 4.0）。力強い掛け声の入る大編成の曲という説明
- 拠点の別案: [Silvan Sanctuary](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/silvan_sanctuary.ogg)（Mattias Westlund、GNU GPL v2+）
- 明るい日常会話の別案: [Solstice Festival](https://github.com/0ad/0ad/blob/61a3b9507d974084e6badb88a0826bd89a6d5b8b/binaries/data/mods/public/audio/music/Solstice_Festival.ogg)（0 A.D.、CC BY-SA 3.0）

## フォント

配布元はすべて Google Fonts の公式リポジトリ。ライセンスは SIL OFL 1.1。用途は提案で、未承認。

| 書体 | ファイル | 向く用途（提案） | 文字の過不足 | 入手元 |
|---|---|---|---|---|
| Shippori Mincho（しっぽり明朝） | `ShipporiMincho-Regular.ttf`、`ShipporiMincho-Bold.ttf` | 会話文、章題、古地図のナレーション | 丸数字の⑩以降、℃、㎡、全角の＞と｜がない | [1](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/shipporimincho/ShipporiMincho-Regular.ttf)、[2](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/shipporimincho/ShipporiMincho-Bold.ttf) / [OFL](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/shipporimincho/OFL.txt) |
| Zen Antique | `ZenAntique-Regular.ttf` | 章題、技名バナー、BREAKの大きな文字 | 全角ダッシュ「―」、全角の～、㉑以降がない | [1](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/zenantique/ZenAntique-Regular.ttf) / [OFL](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/zenantique/OFL.txt) |
| BIZ UDPGothic | `BIZUDPGothic-Regular.ttf`、`BIZUDPGothic-Bold.ttf` | 数値、能力表、戦闘予測など小さい文字 | 制作ノートの日本語はすべて表示できる。予備フォントにも向く | [1](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/bizudpgothic/BIZUDPGothic-Regular.ttf)、[2](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/bizudpgothic/BIZUDPGothic-Bold.ttf) / [OFL](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/bizudpgothic/OFL.txt) |
| DotGothic16 | `DotGothic16-Regular.ttf` | ドット絵に合わせる見出し、ダメージ数字 | 制作ノートの日本語はすべて表示できる | [1](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/dotgothic16/DotGothic16-Regular.ttf) / [OFL](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/dotgothic16/OFL.txt) |
| Cinzel | `Cinzel-Variable.ttf` | 英字のロゴ、BREAK、PHASEなど | 英数字だけ。日本語は入っていない | [1](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/cinzel/Cinzel%5Bwght%5D.ttf) / [OFL](https://github.com/google/fonts/blob/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl/cinzel/OFL.txt) |

過不足は、制作ノートに出てくる日本語2,066字とJIS第1水準の漢字2,965字で機械的に確かめた。日本語の4書体は、第1水準の漢字に欠けがない。絵文字はどの書体にもない。

## 元素材 132 個

URLは、調査した時点の版に固定した各ファイルのページ。元のファイル名のまま `raw/` に入れてある（BGMの元ファイルだけはZIPに入れず、URLで示した）。

| 番号 | ファイル | 作品 | 作者 | ライセンス | 根拠 |
|---|---|---|---|---|---|
| 1 | [sword-1.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/sword-1.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 2 | [WEAPSwrd_SwordScrape_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WEAPSwrd_SwordScrape_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 3 | [knife.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/knife.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 4 | [spear.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/spear.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 5 | [axe.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/axe.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 6 | [impact-heavy-hard.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-heavy-hard.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 7 | [bow.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/bow.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 8 | [crossbow.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/crossbow.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 9 | [impact-deep-firm.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-deep-firm.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 10 | [throwing-knife.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/throwing-knife.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 11 | [FGHTImpt_PunchHarder_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchHarder_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 12 | [FGHTImpt_PunchHarder_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchHarder_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 13 | [FGHTImpt_PunchHarder_OS_03.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchHarder_OS_03.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 14 | [FGHTImpt_PunchHarder_OS_04.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchHarder_OS_04.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 15 | [FGHTImpt_Kick_OS_03.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_Kick_OS_03.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 16 | [FGHTImpt_Kick_OS_04.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_Kick_OS_04.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 17 | [FGHTImpt_Kick_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_Kick_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 18 | [throw-1.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/throw-1.wav) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 19 | [hatchet.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/hatchet.wav) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 20 | [WHSH_WhooshMedium_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WHSH_WhooshMedium_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 21 | [WHSH_WhooshMedium_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WHSH_WhooshMedium_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 22 | [WHSH_WhooshMedium_OS_03.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WHSH_WhooshMedium_OS_03.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 23 | [riser-1s-strong.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/risers-and-fallers/riser-1s-strong.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 24 | [cinematic-metal-big.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/cinematic-hits/cinematic-metal-big.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 25 | [MAGSpel_MagicSpell_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MAGSpel_MagicSpell_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 26 | [flame-big.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/flame-big.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 27 | [explosion.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/explosion.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 28 | [gust.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/campaigns/Winds_of_Fate/sounds/gust.wav) | Battle for Wesnoth | Lukasz Wawrowski(inferno8) | CC BY-SA 4.0 | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 29 | [reverse-whoosh-long-strong.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/reverse-whooshes/reverse-whoosh-long-strong.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 30 | [whoosh-fast-hard.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/whooshes/whoosh-fast-hard.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 31 | [whoosh-slow-hard.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/whooshes/whoosh-slow-hard.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 32 | [impact-deep-hard.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-deep-hard.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 33 | [digital-static.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/digital/digital-static.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 34 | [lightning.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/lightning.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 35 | [cinematic-thunder-massive.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/cinematic-hits/cinematic-thunder-massive.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 36 | [freeze.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/powers/freeze.ogg) | Flare: Empyrean Campaign | Bart K（元音 Stephan） | CC0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 37 | [shimmer-short-soft.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-short-soft.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 38 | [shimmer-medium-bright.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-medium-bright.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 39 | [cinematic-slam-big.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/cinematic-hits/cinematic-slam-big.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 40 | [GLASBrk_GlassBottleBreak_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/GLASBrk_GlassBottleBreak_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 41 | [GLASBrk_WindowPaneSmallBreak_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/GLASBrk_WindowPaneSmallBreak_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 42 | [shimmer-long-soft.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-long-soft.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 43 | [magic-holy-1.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/magic-holy-1.ogg) | Battle for Wesnoth | Richard Kettering(Jetrel) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 44 | [magic-holy-3.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/magic-holy-3.ogg) | Battle for Wesnoth | Richard Kettering(Jetrel) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 45 | [shimmer-long-bright.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-long-bright.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 46 | [magic-dark.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/magic-dark.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 47 | [magic-dark-big.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/magic-dark-big.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 48 | [boom-drop-strong.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/booms-and-bass/boom-drop-strong.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 49 | [reverse-whoosh-medium-strong.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/reverse-whooshes/reverse-whoosh-medium-strong.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 50 | [heal.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/powers/heal.ogg) | Flare: Empyrean Campaign | remaxim | CC BY-SA 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 51 | [magic-holy-2.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/magic-holy-2.ogg) | Battle for Wesnoth | Richard Kettering(Jetrel) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 52 | [shimmer-short-sparkle.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-short-sparkle.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 53 | [slowed.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/slowed.wav) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 54 | [skill-counterspell.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/campaigns/The_Deceivers_Gambit/sounds/skill-counterspell.wav) | Battle for Wesnoth | (qubodup), (dalas) | CC BY-SA 4.0 | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 55 | [teleport.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/powers/teleport.ogg) | Flare: Empyrean Campaign | Brandon Morris (Augmentality) | CC BY 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 56 | [skill-shield.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/campaigns/The_Deceivers_Gambit/sounds/skill-shield.wav) | Battle for Wesnoth | (alonsotm), (dalas) | CC BY-SA 4.0 | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 57 | [faller-1s-strong.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/risers-and-fallers/faller-1s-strong.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 58 | [FGHTImpt_PunchRegular_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchRegular_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 59 | [impact-medium-firm.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-medium-firm.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 60 | [FGHTImpt_PunchRegular_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchRegular_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 61 | [impact-medium-hard.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-medium-hard.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 62 | [FGHTImpt_PunchRegular_OS_04.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchRegular_OS_04.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 63 | [WEAPSwrd_SwordClash_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WEAPSwrd_SwordClash_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 64 | [block.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/powers/block.ogg) | Flare: Empyrean Campaign | Brandon Morris (Augmentality) | CC BY 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 65 | [METLImpt_MetalObjDrop_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/METLImpt_MetalObjDrop_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 66 | [impact-heavy-firm.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-heavy-firm.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 67 | [METLImpt_MetalObjDrop_OS_04.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/METLImpt_MetalObjDrop_OS_04.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 68 | [METLImpt_HammerAnvil_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/METLImpt_HammerAnvil_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 69 | [mace.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/mace.ogg) | Battle for Wesnoth | Leonardo Magno Sampaio(leorock116) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 70 | [boom-hit-strong.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/booms-and-bass/boom-hit-strong.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 71 | [shimmer-short-bright.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-short-bright.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 72 | [WEAPSwrd_SwordScrape_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WEAPSwrd_SwordScrape_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 73 | [FGHTImpt_PunchHardest_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FGHTImpt_PunchHardest_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 74 | [boom-hit-medium.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/booms-and-bass/boom-hit-medium.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 75 | [METLImpt_MetalHitSurface_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/METLImpt_MetalHitSurface_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 76 | [cinematic-metal-massive.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/cinematic-hits/cinematic-metal-massive.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 77 | [appear-dissolve.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/appear-and-vanish/appear-dissolve.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 78 | [MUSCStngr_LossPiano_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MUSCStngr_LossPiano_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 79 | [impact-light-hard.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-light-hard.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 80 | [MUSCStngr_LevelUpOrchestral_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MUSCStngr_LevelUpOrchestral_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 81 | [tone-step-1.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/tones/tone-step-1.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 82 | [tone-step-2.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/tones/tone-step-2.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 83 | [tone-step-3.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/tones/tone-step-3.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 84 | [tone-step-4.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/tones/tone-step-4.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 85 | [tone-step-5.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/tones/tone-step-5.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 86 | [riser-2s-soft.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/risers-and-fallers/riser-2s-soft.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 87 | [MUSCStngr_LevelUpOrchestral_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MUSCStngr_LevelUpOrchestral_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 88 | [shimmer-long-sparkle.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/shimmers/shimmer-long-sparkle.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 89 | [click-tap-medium.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/interface/click-tap-medium.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 90 | [UIClick_WoodConfirm_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/UIClick_WoodConfirm_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 91 | [UIClick_WoodBack_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/UIClick_WoodBack_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 92 | [notification-error-soft.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/notifications/notification-error-soft.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 93 | [UIClick_WoodOpen_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/UIClick_WoodOpen_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 94 | [notification-attention-soft.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/notifications/notification-attention-soft.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 95 | [fanfare-short.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/fanfare-short.wav) | Battle for Wesnoth | J.W. Bjerk(Eleazar) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 96 | [horn-1.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/horn-signals/horn-1.ogg) | Battle for Wesnoth | Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 97 | [time-clock-fast.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/time/time-clock-fast.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 98 | [MUSCStngr_AcousticGuitarPositive_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MUSCStngr_AcousticGuitarPositive_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 99 | [MECHLock_DoorUnlockKey_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MECHLock_DoorUnlockKey_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 100 | [open-chest.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/open-chest.wav) | Battle for Wesnoth | Egoboo | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 101 | [DRWRWood_DrawerClose_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/DRWRWood_DrawerClose_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 102 | [WOODImpt_LargeWoodDrop_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/WOODImpt_LargeWoodDrop_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 103 | [cave-in.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/cave-in.ogg) | Battle for Wesnoth | Richard Kettering(Jetrel) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 104 | [golem-crush.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/campaigns/Heir_To_The_Throne/sounds/golem-crush.wav) | Battle for Wesnoth | (Artninja), (dalas) | CC BY-SA 4.0 | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 105 | [FEETHmn_ShoeDirtWalk_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeDirtWalk_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 106 | [FEETHmn_ShoeDirtWalk_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeDirtWalk_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 107 | [FEETHmn_ShoeDirtWalk_OS_03.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeDirtWalk_OS_03.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 108 | [FEETHmn_ShoeDirtWalk_OS_04.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeDirtWalk_OS_04.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 109 | [FEETHmn_ShoeDirtWalk_OS_05.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeDirtWalk_OS_05.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 110 | [FEETHmn_ShoeConcreteWalk_OS_01.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeConcreteWalk_OS_01.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 111 | [FEETHmn_ShoeConcreteWalk_OS_02.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeConcreteWalk_OS_02.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 112 | [FEETHmn_ShoeConcreteWalk_OS_03.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeConcreteWalk_OS_03.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 113 | [FEETHmn_ShoeConcreteWalk_OS_04.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeConcreteWalk_OS_04.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 114 | [FEETHmn_ShoeConcreteWalk_OS_05.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/FEETHmn_ShoeConcreteWalk_OS_05.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 115 | [step_metal1.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/steps/step_metal1.ogg) | Flare: Empyrean Campaign | Brandon Morris (Augmentality) | CC BY 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 116 | [impact-light-soft.wav](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/sounds/impacts/impact-light-soft.wav) | SFX Kit | Wyzowl | CC0 | [表記](https://github.com/wyzowl/sfx-kit/blob/92780e7ab0cdfb557497a988089c47f46e8c7412/LICENSE) |
| 117 | [step_metal2.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/steps/step_metal2.ogg) | Flare: Empyrean Campaign | Brandon Morris (Augmentality) | CC BY 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 118 | [step_metal3.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/steps/step_metal3.ogg) | Flare: Empyrean Campaign | Brandon Morris (Augmentality) | CC BY 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 119 | [step_metal4.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/soundfx/steps/step_metal4.ogg) | Flare: Empyrean Campaign | Brandon Morris (Augmentality) | CC BY 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits) |
| 120 | [horse-elf-canter.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/horse-elf-canter.wav) | Battle for Wesnoth | J.W. Bjerk(Eleazar) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 121 | [bat-flapping.wav](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/sounds/bat-flapping.wav) | Battle for Wesnoth | Richard Kettering(Jetrel), Lari Nieminen(zookeeper) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 122 | [the_city_falls.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/the_city_falls.ogg) | Battle for Wesnoth | Doug Kaufman(dkaufman) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 123 | [siege_of_laurelmor.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/siege_of_laurelmor.ogg) | Battle for Wesnoth | Doug Kaufman(dkaufman) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 124 | [juggernaut-louder.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/campaigns/Heir_To_The_Throne/music/juggernaut-louder.ogg) | Battle for Wesnoth | Scott Buckley | CC BY-SA 4.0 | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv)、[作者のページ](https://www.scottbuckley.com.au/2022/07/new-library-track-juggernaut/) |
| 125 | [traveling_minstrels.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/traveling_minstrels.ogg) | Battle for Wesnoth | Mattias Westlund(West) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 126 | [town_theme.ogg](https://github.com/flareteam/flare-game/blob/962c99a5bb213235b8abf00068e8f199ca1d6592/mods/fantasycore/music/town_theme.ogg) | Flare: Empyrean Campaign | remaxim | CC BY-SA 3.0 | [表記](https://github.com/flareteam/flare-game/wiki/Credits)、[作者のページ](https://opengameart.org/content/town-theme) |
| 127 | [into_the_shadows.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/into_the_shadows.ogg) | Battle for Wesnoth | Tyler Johnson | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 128 | [return_to_wesnoth.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/return_to_wesnoth.ogg) | Battle for Wesnoth | Mattias Westlund(West) | CC BY-SA 4.0 | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 129 | [loyalists.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/loyalists.ogg) | Battle for Wesnoth | Joseph G. Toscano(Zhaytee) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 130 | [MUSCStngr_VictoryOrchestral_OS_03.ogg](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/ogg/MUSCStngr_VictoryOrchestral_OS_03.ogg) | Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | [表記](https://github.com/facebookincubator/meta-open-sound/blob/a35af6ccc89efbb119778d41d12db03ecafb3889/corpora/oculus-audio-pack/LICENSE) |
| 131 | [defeat2.ogg](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/data/core/music/defeat2.ogg) | Battle for Wesnoth | Ryan Reilly(Rain) | GNU GPL v2+ | [表記](https://github.com/wesnoth/wesnoth/blob/a57a92f81c018871f16e26c1ab1528a42e99abb0/copyrights.csv) |
| 132 | [Harvest_Festival.ogg](https://github.com/0ad/0ad/blob/61a3b9507d974084e6badb88a0826bd89a6d5b8b/binaries/data/mods/public/audio/music/Harvest_Festival.ogg) | 0 A.D. | Omri Lahav / Wildfire Games | CC BY-SA 3.0 | [表記](https://github.com/0ad/0ad/blob/61a3b9507d974084e6badb88a0826bd89a6d5b8b/binaries/data/mods/public/audio/LICENSE.txt)、[作者のページ](https://www.moddb.com/games/0-ad/videos/0-ad-soundtrack-harvest-festival) |

補足:

- SFX Kit の音は、配布元の説明によると、AIを使って書いたコードで合成した音で、録音ではない。気になる場合は、該当する枠を差し替える。
- `Juggernaut` は、作者のページではCC BY 4.0。使ったのは Wesnoth が音量を上げた版で、Wesnoth の権利表ではCC BY-SA 4.0。厳しい方で記録した。
- 0 A.D. の曲をゲームごと渡す時は、作者名 Wildfire Games、CC BY-SA 3.0 へのリンク、http://www.wildfiregames.com/ へのリンクが要る。
- Wesnoth の音は、1ファイルごとの権利表（`licenses/wesnoth_copyrights_used.csv`）とファイルの指紋（MD5）が全件一致した。作者不明のものは使っていない。

## 未確認のこと

- v3で変えた枠と、試聴用MP3に入れていないSEの、聴いた時の合い具合。
- 魔王魂「戦術的構想」の個別ページ。曲名とURLは一覧ページで見た。
- Flare の `freeze.ogg` の元ページには、ライセンス表記を見つけられなかった。Flare公式の権利一覧にあるCC0の記載を根拠にした。
- 手動候補の音は、ダウンロードも測定もしていない。
- 配布元の規約は変わることがある。人に渡す前に、もう一度読み直す。

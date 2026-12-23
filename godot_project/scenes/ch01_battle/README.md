# 第1章 3D 統合バトル

`res://scenes/ch01_battle/ch01_battle.tscn` を直接起動する。3D ジオラマが盤面、`battle_prototype` が規則と右パネルを担当する。`scripts/core/`・`data/`・`tests/` と両シーンは部品としてそのまま使う。

## 操作

| 操作 | 内容 |
| --- | --- |
| タップ / 左クリック | 選択、予測、同じマスの再タップで確定 |
| ドラッグ、ピンチ / ホイール | 視点の移動、拡大縮小 |
| 右クリック / Esc | 一つ戻る |
| 左上のボタン（1〜4 キー） | 全体・戦場・石橋・砦の視点 |
| 軽量（L キー） | Low-Spec 切替 |
| 演出中のタップ | 早送り |
| 必殺（P キー） | カットインのプレビューを開閉。`Z` `X` `C` = 案 A / B / C、`1`〜`6` = エリアス・セリア・ベルン・ルッツ・アルマ・テレーゼ、`V` = スロー。戦闘の状態は変えない |

## 本番ドット絵と立ち絵

`assets/sprites/<char>/<char>_<idle|walk|attack>_se_<N>f.png` を置くと、次の起動から自動で使う（コード変更なし。N は 2〜16、大きい方を優先）。`<char>_sprite_meta.json` があれば fps・hit_frame・foot_y を読み、なければ foot_y 60、hit_frame は中央のコマ（4 コマなら 2）で動く。足りない動きは idle の 1 コマ目か `<char>_ref1_se.png` から、呼吸・歩み・踏み込みを作る。法線は起動時に描くので焼き込み不要。

立ち絵は `portraits_manifest.json` の `00_default.png`（カード・部隊欄）と `01_serious.png`（カットイン）。瞳・あご・髪の位置は `cast.json` の `faces`。絵を描き直したらここを測り直す。立ち絵のない敵は、ドット絵を拡大して同じ演出に載せる。

## 必殺カットイン

| 案 | 名前 | ヒットまで | 流れ |
| --- | --- | --- | --- |
| A | 一閃 | 0.86 秒 | 光の線、目元、裂け目から乗り出す。閉じた線が標的を斬る |
| B | 黄昏の一幕 | 0.95 秒 | 時が沈み、二人だけに光。顔が光の粒へほどける |
| C | 斬鉄（既定） | 0.68 秒 | 墨・紙・一色の衝撃コマ。筆の必殺ごと画面が斬れる |

通常プレイの案は `cast.json` の `"cutin"` で変える。

## 構成

| ファイル | 役割 |
| --- | --- |
| `ch01_battle.gd` | 部品の生成、4 シグナルの接続、画面比に応じた配置 |
| `battle_director.gd` | `events` を順に再生し、最後に `snapshot` へ合わせる。`events` が空なら全演出を中止して即時復元 |
| `battle_overlay.gd` | 戦術タイル（段差・階段・ハシゴの面に沿う） |
| `battle_props.gd` | バリケードと東宝箱の状態 |
| `battle_fx.gd`、`slash_arc.gd` | 斬撃（`Trail3D`）、火花、閃光、弾、破片 |
| `battle_marks.gd`、`battle_card.gd` | HP・武器・小隊・シールド表示、情報カード |
| `battle_hero.gd`、`battle_face.gd`、`battle_roster_faces.gd` | 立ち絵・名前・テーマ色、カードと部隊欄の顔 |
| `battle_sprite_bank.gd` | 本番シートの検出と、足りない動きの補完 |
| `battle_cutin.gd`、`cutin/`、`cutin_preview.gd` | 必殺カットインの時計、3 案、プレビュー |
| `cast.json` | ユニット ID と表示名・`char`（本番絵の名前）・仮駒の対応、カットインの既定 |
| `sprites/generate_battle_sprites.py` | 仮駒を生成 |
| `sprites/hero_sprite.gdshader`、`relight_normal.gdshader` | 夕景の光でも原画の色を保つ描画、法線の生成 |
| `cutin/make_lettering.py` | 「必」「殺」の筆文字と明朝の画像を生成 |

## 検証

`--` の後に指定する。検証中はプレイヤーの中断データを読み書きしない。

| 引数 | 内容 |
| --- | --- |
| `--shots=<dir>` | 初期配置、範囲、経路、危険範囲、各視点の画像 |
| `--play=<dir>` | `tests/chapter_route.gd` の 5 ターンを実タップで通し、毎行動後に表示と内部状態を照合 |
| `--rewind --out=<dir>` | バリケード破壊、宝箱、攻撃演出の途中での時戻し |
| `--boss --out=<dir>` | 奥義予告、シールドブレイク、奥義の中止（配置と残シールドを実行時に設定） |
| `--crit --out=<dir>` | 必殺カットイン（技を実行時だけ 200 に設定。`--plain` で通常攻撃） |
| `--party --out=<dir>` | 6 人を橋に並べた画面、全員のカード、プレビュー画面（配置は実行時に設定） |
| `--cutin --out=<dir>` | カットインの画像。`--pattern=A,B,C`、`--who=<unit id>,…`、`--at=0.2,0.6` または `all`（`--fixed-fps 60` と併用） |
| `--cutcheck` | プレビューのキー・ボタン、18 通りの再生、早送り、途中の時戻し |
| `--cutbench` | カットイン中の FPS（単独で実行する） |
| `--bench` | FPS（通常 / 軽量） |
| `--touch` | マウスの代わりにタッチで入力 |

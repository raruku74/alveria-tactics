# biome_05_zaharia_hd2d_duet ― 05 ザハリア王朝「瑠璃門のオアシス」【真1080p HD-2D 見本＆再利用キット】

状態：**実装済み（未承認）**。ALVERIA-PROTO-R04 第1版、2026-12-28。

特定の章とは関係のない、画作りの見本です。物語の内容は入っていません。数値と色はすべて提案です。

- 22×16マス、高さ0・1・2の3段（オアシスの水辺 → 砂岩の広場と瑠璃タイル → 門前の高台）。1マス1.0m、1段1.0m
- 3Dは原寸で描き、輪郭線はありません。ドット絵はキャラだけです（1ドット＝1/54m、身長は約1.0m）
- シーンは2つあります。**本編の見本**と、部品だけで組んだ小さな別マップ**「部品箱の見本」**です

## 起動

ZIPは2つに分かれています。**2つとも同じ場所に展開**して、1つのフォルダにまとめてください。

1. `scenes/biome_05_zaharia_hd2d_duet/` に置く（場所は `res://scenes/` の下に固定です）
2. `biome_05_zaharia_hd2d_duet.tscn` を開いて F6
3. 部品箱の見本は `kit_sample.tscn` を開いて F6

- Godot 4.8 Standard / `gl_compatibility`。取り込み待ちはありません（絵と形はすべて `res/*.res`）
- **フォルダの外は読みも書きもしません。** キャラの絵も中に入っています。`class_name`、autoload、プロジェクト設定も足していません
- スマホの描き方をPCで確かめるとき：`godot --path . res://scenes/biome_05_zaharia_hd2d_duet/biome_05_zaharia_hd2d_duet.tscn --resolution 1872x864 -- --mobile-test`

## 操作

| キー | ボタン | 動き |
|---|---|---|
| `Z` `X` `C` | 俯瞰／通常／見上げ | 1mが 51／81／90 画素（高さ1080の画面のとき）。見上げは広場から門と空を仰ぎます |
| `1` `2` `3` | 真昼／夕暮／月夜 | 灼熱の真昼、紅の砂漠夕暮れ、星砂の月夜・ランタン灯火 |
| `H` | 断面カット | 自動（初期設定）と切。切でもシルエットは見えます |
| `T` | マス表示 | 青＝移動、赤の斜線＝攻撃範囲 |
| `L` | 軽量モード | 下の表のとおり |
| 矢印、`WASD`、ドラッグ、1本指 | | 視点の移動 |
| ホイール、ピンチ | | 拡大と縮小（1m＝46〜200画素） |

門の前の兵が1人、門をくぐって裏へ回り、戻ってきます。断面カットが勝手に開閉するところを見るためのものです。止めるには `.gd` の `patrol_on` を `false` にします。

## スマホ安全規約と、守っている場所

| 規約 | 実装 | 場所 |
|---|---|---|
| スマホは `MSAA_DISABLED` 固定 | `mobile` または `--mobile-test` なら、設定に関係なく切。代わりに仕上げで軽い縁ならしを1回 | `stage/picture.gd` の `_msaa()`、`shaders/finish.gdshader` の `smooth_edges` |
| 3D内部は既定900p、UIは端末原寸 | 3Dは縦900本の `SubViewport`、UIは別の `CanvasLayer`。インスペクタの `mobile_lines` で1080／900／720 | `stage/picture.gd` の `lines()` |
| `hint_depth_texture` と `hint_screen_texture` を使わない | `shaders/` の38ファイルのどれにもありません（文字列検索で確認ずみ）。水の深さは高さとワールド座標、霞は距離から計算 | `shaders/air.gdshaderinc` の `sunk()` と `veil()` |
| 空は `Environment.BG_SKY` | `shader_type sky`。時計を使わないので、時間帯を変えたときだけ描き直します | `stage/kit.gd` の `sun_and_sky()`、`shaders/sky.gdshader` |
| 影の地図 2048／軽量1024 | そのとおり | `stage/stage.gd` の `SHADOW_MAP`、`set_low()` |
| 盤面外の遠景は影を落とさない | 遠い街、砂丘、岩山は `cast_shadow = OFF`。盤のすぐ隣の家と木の影は、PCの通常モードでだけ落とします | `tools/kit.py` の `GROUPS`、`stage/stage.gd` の `_outer` |
| 高い門やアーチの裏で自動断面カット | 門、左右の城壁、日除け布。ヤシの葉はキャラのまわりが丸く開きます | `stage/cuts.gd`、`shaders/cut.gdshaderinc`、`shaders/peek.gdshaderinc` |
| 60fps上限（本物のスマホだけ） | `Engine.max_fps`。シーンを閉じると元の値に戻します。インスペクタの `mobile_fps_cap` | `biome_05_zaharia_hd2d_duet.gd` の `_ready()` |

## 描画の量（1920×1080、画面で数えた値。影と水の映り込みを含む）

| 視点 | 三角形 | 描画回数（3D＋映り込み） |
|---|---|---|
| 俯瞰 | 約67万 | 約400回 |
| 通常 | 約60万 | 約315回 |
| 見上げ | 約59万 | 約365回 |

テクスチャは描画用の面を含めて約196MB、頂点データは約21MBです。

**FPSは未計測です。** この作業場所にはGPUがありません。GTX 960とGalaxy S26 Ultraで、通常と `L` の両方を測ってください。

### 軽量モードで変わること

| 項目 | 通常（PC） | 軽量（PC） | 通常（スマホ） | 軽量（スマホ） |
|---|---|---|---|---|
| 3Dの縦の本数 | 1080 | 810 | 900 | 720 |
| MSAA | 2× | なし | なし | なし |
| 影の地図 | 2048 | 1024 | 2048 | 1024 |
| 水に映る街とヤシ | あり | なし | あり | なし |
| 小物の飾り、砂塵 | 全部 | 小物なし、砂塵1/3 | 砂塵2/3 | 小物なし、砂塵1/3 |

軽量でも、水の色、底に揺れる光の網、さざ波、空の映り込みは残ります。

---

# 再利用ガイド

## いちばん簡単な使い方：部品箱 `stage/kit.gd`

`kit_sample.gd`（約140行）が、部品箱だけで別の砂漠マップを組む実例です。番号つきの注釈どおりに読めば手順がわかります。

```gdscript
const Look := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/kit.gd")

Kit.open_elsewhere()                                   # 最初に1回。絵を開く
Kit.sun_and_sky(world, sun, Environment.new())         # 空と太陽
world.add_child(Kit.dunes(Rect2(-6, -6, 34, 28), 0.25, height))        # height(x, z) が返す高さの砂丘
world.add_child(Kit.pool(Rect2(4, 10, 14, 10), -0.3, shore))           # shore(x, z) が負の所が水
world.add_child(Kit.part("palm_tall", Vector3(3, 0, 4)))               # 部品を置く
world.add_child(Kit.part("gate", Vector3(11, 1, 1.6), 0.0, cuts))      # cuts を渡すと断面カットつき
Look.set_hour(0.5); Kit.turn(sun)                      # 0＝真昼、0.5＝夕暮れ、1＝月夜
```

3Dの出力はHDRなので、仕上げに `stage/picture.gd` も使ってください（`kit_sample.gd` の手順2）。使わないと色が合いません。

### 部品35種（原点は底面の中心、1単位＝1m）

| 種類 | 名前 |
|---|---|
| 日除け布（3.0×2.2m、柱と吊り灯つき） | `awning_red` `awning_blue` `awning_teal` `awning_stripe` `awning_gold` |
| 植物 | `palm_tall` `palm` `palm_young` `bush` `papyrus` `reeds` `grass` |
| 灯り | `lamp_post` `lamp_string` |
| 市場と小物 | `jars` `jar_big` `spice_stall` `cart` `crates` `carpet` `cloth_rolls` |
| 床と段差 | `star_floor`（4×4mの星の床） `paving_4x4` `step_wall`（高さ1mの段の壁4m） `stairs`（4m幅、1段ぶん） `tile_wall` |
| 水 | `fountain` |
| 建物 | `gate` `wall` `beacon`（尖塔） `wind_tower`（風塔） `dome` `house_white` `house_mud` `house_dome` |

- 建物、門、城壁は**南・西・上の面だけ**作ってあります（カメラが北北東を向くため）。裏へ回るカメラでは穴が見えます
- 断面カットは、向きを回していない部品だけで使えます
- 夜に灯りの下の砂を明るくするには、`Kit.fires(名前, 位置)` の結果を `Kit.dunes()` の `lamps` に渡します
- 水に映したい部品は `Kit.reflect(部品, mirror)`。自分のモデルに材質だけ使うときは `Kit.dress(mesh, "tile", 1)`

## シェーダー早見表

どれも同じ光の仕組み（`air.gdshaderinc`）を使い、時間帯の色は `Look.set_hour()` が全部の材質にまとめて渡します。

| ファイル | 使いどころ | よく触る値 |
|---|---|---|
| `dune.gdshader` | 砂丘。どんな高さの面にも使える。風紋、砂粒、地を這う砂、濡れた砂、蜃気楼 | `ripple` 風紋の深さ、`streamers` 流れる砂の量、`sparkle` 砂の輝き、`mirage` 逃げ水、`wind_dir` |
| `tile.gdshader` | 瑠璃タイル。UVのxに64×番号を足して絵を選ぶ（0 星の床、1 八芒星、2 帯、3 円蓋の鱗、4 格子） | `glaze` 釉薬の照り、`gold_glow` 夜の金の光、`saturation` 瑠璃の深さ |
| `matter.gdshader` | 石、漆喰、泥、木、真鍮、絨毯など17種を1つの材質で。番号は `matter.gdshaderinc` の先頭 | `dust_tint` 上の面に積もる砂の色、`lamp_k` 灯りのガラスの強さ |
| `cloth.gdshader` | 日除け布、旗。裏から日が透ける | `wind` 揺れ、`through` 日の透け具合 |
| `pool.gdshader` | 水面。水底の色と光の網は `air.gdshaderinc` の `sunk()` が付ける | `water_tint` 1mぶんの水の色、`water_body` 深みの色、`mirror_k` 映り込み、`glint` きらめき |
| `spring.gdshader` | 噴水、水路、滝口 | `seam_light` 泡の色 |
| `leaf.gdshader` | ヤシ、葦、草、低木、睡蓮 | `wind`、`peek` 丸く開く場所 |
| `sky.gdshader` | 空、薄雲、星、月 | `sky_mid` `sky_top` `haze_color` `star_k` `disc_size` |
| `dust.gdshader` | 舞う砂塵のドット粒子（描画1回） | `amount` 量、`speed`、`box_size` 範囲、`glow` 星砂にする |
| `*_cut.gdshader`、`cap.gdshader` | 断面カットできる版と、切り口 | `cut_y` 切る高さ、`gone` 布をたたむ |
| `unit*.gdshader`、`contact.gdshader` | ドット絵のキャラ、隠れたときのシルエット、足元の影 | `tone` シルエットの色、`strength` 足元の濃さ |
| `finish.gdshader`、`shrink.gdshader` | 仕上げ（露出、にじみ、色の調子、縁ならし） | `exposure` `saturation` `contrast` `bloom` `vignette` |
| `*_below.gdshader` | 水に映る画のための軽い版 | なし |

**青い日陰の作り方：** 日なたは `sun_light`、日陰は `sky_light` だけで決まります。`stage/look.gd` の `HOURS` で、日陰を涼しくするなら `sky_light` の3つ目（青）を上げ、砂の照り返しを強めるなら `bounce_light` を上げます。

**Godot 4.8 の注意：** Compatibilityでは、影を落とす光がsRGB変換を1回余分に通るため、日なたの色が白っぽくなります。このキットは `sunlit()` で打ち消しています。Godot側が変わったら `look.gd` の `SUN_FOLDED` を `false` にしてください。

## 断面カットを自分のマップで使う

```gdscript
var cuts := Cuts.new()                                  # stage/cuts.gd
cuts.admit("my_wall", {"y": 2.4, "floor": 2.0}, [AABB(Vector3(4, 2, 1), Vector3(6, 3, 1))])
cuts.add("my_wall", 材質)                               # cut.gdshaderinc を使う材質（matter_cut、tile_cut など）
cuts.run(cuts.between(キャラの胸の位置, カメラの後ろ向き), delta)    # 毎フレーム
```

## マップJSONを変えるとき

`data/map_zaharia_oasis.json` はこれまでの地域マップと同じ形式です（`grid_rows`、`tile_legend`、`elevation_step_m`、`units`）。

- **すぐ効くもの：** `units` の配置と巡回（`patrol`）、`tile_legend` の通行可否と移動コスト
- **絵の作り直しが要るもの：** `grid_rows` の形と段差。地面と水辺は追従しますが、門、柱、階段、小物の位置は `tools/world.py` に座標で書いてあるので、合わせて直します
- **まったく別のマップを作るとき：** 作り直しより、`kit_sample.gd` を写して部品箱で組むほうが早いです。規則の読み込みは `play/board.gd` がそのまま使えます

作り直す順番（Python 3、NumPy、g++が必要。4コアで約2分）：

1. `python tools/bake.py <出力先>`
2. `python tools/parts.py <出力先>`
3. `godot --headless --path <プロジェクト> --script res://scenes/biome_05_zaharia_hd2d_duet/tools/pack.gd -- <出力先>`

## Tripoなどのモデルを置く

シーンの `Guests` ノードの子に `.glb` を置きます。起動時に、色・法線・発光の絵はそのまま、光だけ舞台に合う材質へ替わり、水にも映ります。明るく浮くときは `shaders/guest.gdshaderinc` の `tone` を下げてください。置いたモデルは断面カットの対象にはなりません。

---

## 書き出し（Android など）

書き出し対象が「すべてのリソース」（初期設定）なら、追加の設定なしで動きます。Godot 4.8 で PCK に書き出し、そのPCKだけで2つのシーンが起動することを確かめました（Linux版。APK そのものは未確認です）。

# 弱い所・できなかったこと

1. **FPSと実機の見え方は未確認です。** 規約どおりの設定になっていることは起動中の値を読んで確かめましたが、Adrenoの実機では動かしていません
2. **家と門に裏の面がありません。** 固定カメラ用です
3. **ヤシの葉は薄い板です。** 通常と俯瞰では自然ですが、最大まで寄ると板の重なりが見えます
4. **灯りの光は焼き込みです。** 動かした灯りはまわりを照らしません。キャラと地面の光も場所ごとの焼き込みです
5. **通常の1m＝81画素では、キャラの1ドットが1.5画素です。** 大きさはそろえてありますが、境目が1画素だけやわらかくなります
6. **盤の外の街は背景用です。** 盤の上の建物より細部を省いてあり、最大まで寄ると簡素に見えます

## フォルダの中身

| 場所 | 役目 |
|---|---|
| `biome_05_zaharia_hd2d_duet.tscn` / `.gd` | 本編の見本。操作、時間帯、配置 |
| `kit_sample.tscn` / `.gd` | 部品箱の見本 |
| `stage/` | 見た目：`look`（時間帯の色と光の表）、`kit`（部品箱）、`stage`（本編の舞台）、`cuts`（断面カット）、`mirror`（水の映り込み）、`eye`（カメラ）、`picture`（描く段と仕上げ） |
| `play/` | 遊び：`board`（JSONの規則）、`unit`（キャラ）、`marks`（マス表示）、`panel`（ボタン） |
| `shaders/` | 再利用できるシェーダー |
| `data/` | マップJSON |
| `res/` | 生成ずみの絵と形。書体は BIZ UDPGothic と Zen Old Mincho を使う文字だけに絞ったもの（どちらも SIL OFL 1.1） |
| `tools/` | `res/` を作り直すための元。ふだんは不要 |
| `screenshots/` | 見本画像（Godotは取り込みません） |

味方の青い兵は、プロジェクトの敵兵の絵の赤を青に替えた仮のものです。元の絵には触っていません。

# biome_09_nervika_hd2d_duet ― 09 ネルヴィカ公国「白銀の大冬蔵と凍湖の雪道」（仮題）【真1080p HD-2D 見本＆再利用キット】

状態：**実装済み（未承認）**。ALVERIA-PROTO-R05 第1版、2026-12-28。

特定の章とは関係のない、画作りの見本です。物語の内容は入っていません。数値、色、旗の模様、滑り坂の規則はすべて提案です。

- 22×16マス、高さ0・1・2の3段（凍った湖畔の雪道 → 村の広場と荷役雪橇 → 高台の「高床式の大冬蔵」と石造避難小屋）。1マス1.0m、1段1.0m
- 3Dは原寸で描き、輪郭線はありません。ドット絵はキャラだけです（1ドット＝1/54m、身長は約1.0m）
- シーンは2つあります。**本編の見本**と、部品だけで組んだ別の雪国マップ**「部品箱の見本（きこりの湖畔宿）」**です

## 起動

ZIPは2つに分かれています。**2つとも同じ場所に展開**して、1つのフォルダにまとめてください。

1. `scenes/biome_09_nervika_hd2d_duet/` に置く（場所は `res://scenes/` の下に固定です）
2. `biome_09_nervika_hd2d_duet.tscn` を開いて F6
3. 部品箱の見本は `kit_sample.tscn` を開いて F6

- Godot 4.8 Standard / `gl_compatibility`。取り込み待ちはありません（絵と形はすべて `res/*.res`）
- **フォルダの外は読みも書きもしません。** キャラの絵も中に入っています。`class_name`、autoload、プロジェクト設定も足していません
- スマホの描き方をPCで確かめるとき：`godot --path . res://scenes/biome_09_nervika_hd2d_duet/biome_09_nervika_hd2d_duet.tscn --resolution 1872x864 -- --mobile-test`

## 操作

| キー | ボタン | 動き |
|---|---|---|
| `Z` `X` `C` | 俯瞰／通常／見上げ | 1mが 51／78／90 画素（高さ1080の画面のとき）。見上げは広場から大冬蔵と空を仰ぎます |
| `1` `2` `3` | 晴天／夕暮／月夜 | 冬の澄んだ晴天、蒼氷の夕暮れ、星雪の月夜（淡いオーロラ、降り積もる雪） |
| `H` | 断面カット | 自動（初期設定）と切。切でもシルエットは見えます |
| `T` | マス表示 | 青＝移動、赤の斜線＝攻撃範囲 |
| `L` | 軽量モード | 下の表のとおり |
| クリック、タップ | | マスを1つ選ぶ。もう一度押すと消えます |
| 矢印、`WASD`、ドラッグ、1本指 | | 視点の移動 |
| ホイール、ピンチ | | 拡大と縮小（1m＝46〜200画素） |

敵兵が1人、大冬蔵の裏を通って戻ってきます（断面カットを見るため）。味方の兵が1人、雪滑り坂を滑り降りて、歩いて戻ります。止めるには `.gd` の `patrol_on` を `false` にします。

## ザハリア版からの改善2点

1. **左上の情報帯**：帯の幅を、表示する文字の実際の長さから毎回決めます。どの視点、時間帯、選択中のマスでも、文字の終わりから帯の端まで34以上あきます（UIの単位、`play/panel.gd` の `plate_rect()`）。文字を途中で切る処理はなくしました
2. **自動断面カット**：マス表示では何も開きません。開くのは、**キャラか選択中のマスの足元・胸・頭の3点のうち2点以上が、建物に本当に隠れたとき**だけです。壁を丸ごと消さず、その人のまわりに小さな窓が1つ開き、出ると閉じます。見上げでは開きません（`stage/cuts.gd`）

## 雪滑り坂（提案の規則）

高台の西から湖畔へ下りる、4マスの本物の斜面です。盤面、キャラの足元、マス表示、マップJSONの高さがすべて斜面に沿います。

- 上の段から坂へ入ると、同じ列の下まで一気に滑ります。コストは合計1
- 登るときは1マスにつき2。途中で止まれます
- 騎兵は通れません
- 数値は `data/map_nervika_winter_store.json` の `slide_rule`、処理は `play/board.gd`

## スマホ安全規約と、守っている場所

| 規約 | 実装 | 場所 |
|---|---|---|
| スマホは `MSAA_DISABLED` 固定 | `mobile` または `--mobile-test` なら、設定に関係なく切。代わりに仕上げで縁ならしを1回 | `stage/picture.gd`、`shaders/finish.gdshader` の `smooth_edges` |
| 3D内部は既定900p、UIは端末原寸 | 3Dは縦900本の `SubViewport`、UIは別の `CanvasLayer`。インスペクタの `mobile_lines` で1080／900／720 | `stage/picture.gd` の `lines()` |
| `hint_depth_texture` と `hint_screen_texture` を使わない | `shaders/` の38ファイルのどれにもありません（文字列検索で確認ずみ）。氷の深みは岸からの距離と視線の傾き、雪霞は高さと距離から計算 | `shaders/ice.gdshader`、`shaders/air.gdshaderinc` の `veil()` |
| 空は `Environment.BG_SKY` | `shader_type sky`。時計を使わないので、時間帯を変えたときだけ描き直します | `stage/kit.gd` の `sun_and_sky()`、`shaders/sky.gdshader` |
| 影の地図 2048／軽量1024 | そのとおり | `stage/stage.gd` の `SHADOW_MAP`、`set_low()` |
| 盤面外の遠景は影を落とさない | 盤の中心から約38mより先と、遠い町、林、丘は `cast_shadow = OFF` | `tools/bake.py`、`tools/kit.py` の `GROUPS` |
| 60fps上限（本物のスマホだけ） | `Engine.max_fps`。シーンを閉じると元の値に戻します | `biome_09_nervika_hd2d_duet.gd` の `_ready()` |

## 描画の量（1920×1080、起動中に数えた値。影と氷の映り込みを含む）

| 視点 | 三角形 | 描画回数（3D＋映り込み） |
|---|---|---|
| 俯瞰 | 約50万 | 約320回 |
| 通常 | 約46万 | 約240回 |
| 見上げ | 約45万 | 約330回 |

テクスチャは描画用の面を含めて約180MB、頂点データは約18MBです。

**FPSは未計測です。** この作業場所にはGPUがありません。GTX 960とGalaxy S26 Ultraで、通常と `L` の両方を測ってください。

### 軽量モードで変わること

| 項目 | 通常（PC） | 軽量（PC） | 通常（スマホ） | 軽量（スマホ） |
|---|---|---|---|---|
| 3Dの縦の本数 | 1080 | 810 | 900 | 720 |
| MSAA | 2× | なし | なし | なし |
| 影の地図 | 2048 | 1024 | 2048 | 1024 |
| 氷に映る村と木 | あり | なし | あり | なし |
| 小物の飾り、雪粒子 | 全部（1500粒） | 小物なし、雪1/3 | 雪2/3 | 小物なし、雪1/3 |

軽量でも、氷の色、厚み、ひび割れ、空の映り込みは残ります。

---

# 再利用ガイド

## いちばん簡単な使い方：部品箱 `stage/kit.gd`

`kit_sample.gd`（約200行）が、部品箱だけで別の雪国マップを組む実例です。番号つきの注釈どおりに読めば手順がわかります。

```gdscript
const Look := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/kit.gd")

Kit.open_elsewhere()                                   # 最初に1回。絵を開く
Kit.sun_and_sky(world, sun, Environment.new())         # 空と太陽
world.add_child(Kit.snow(Rect2(-6, -8, 34, 32), 0.2, height))          # height(x, z) が返す高さの雪原。坂もこの関数で作る
world.add_child(Kit.ice_lake(Rect2(3, 9, 19, 14), -0.22, shore))       # shore(x, z) が負の所が凍湖
world.add_child(Kit.part("spruce_tall", Vector3(3, 0, 4)))             # 部品を置く
world.add_child(Kit.part("storehouse", Vector3(9, 1, -4), 0.0, cuts))  # cuts を渡すと断面カットつき
world.add_child(Kit.snowfall(900))                                     # 雪粒子（描画1回）
Look.set_hour(0.5); Kit.turn(sun)                      # 0＝晴天、0.5＝夕暮れ、1＝月夜
```

3Dの出力はHDRなので、仕上げに `stage/picture.gd` も使ってください（`kit_sample.gd` の手順2）。使わないと色が合いません。

### 部品39種（原点は底面の中心、1単位＝1m）

| 種類 | 名前 |
|---|---|
| 建物 | `storehouse`（高床式の大冬蔵） `stone_hut`（石造避難小屋） `house_wood` `house_stone`（急勾配青灰屋根の家） |
| 石積み、床、橋 | `step_wall`（高さ1mの段の壁4m） `stairs`（4m幅、1段ぶん） `paving_4x4` `bridge`（木橋） `jetty`（桟橋、上面が高さ1.0m） `fence` |
| 冬支度と荷 | `firewood_rack`（薪棚） `chopping_block` `log_pile` `barrels` `crates` `supplies` `freight_sledge`（荷役雪橇） `small_sled` `boat` `bench` |
| 灯りと火 | `lantern_post`（琥珀ランタン柱） `road_marker`（冬の道しるべ） `torch`（松明） `brazier`（かがり火） `hearth`（暖炉） `snow_lantern` |
| 旗 | `banner` |
| 木と草 | `spruce_tall` `spruce` `spruce_young`（雪を被った針葉樹） `birch`（白樺） `bush_snow` `reeds_dry` |
| 雪、氷、岩 | `rock_snow` `snow_drift` `icicles` `icefall`（氷瀑、高さ1m） `ice_blocks` `fish_rack`（干し魚の棚） |

ほかに、形を関数で渡すもの：`Kit.snow()`（雪原）、`Kit.ice_lake()`（凍湖）、`Kit.bank()`（岸の雪の高さ）、`Kit.snowfall()`（雪粒子）、`Kit.aurora()`（オーロラの気配）。

- 建物と石壁は**南・西・上の面だけ**作ってあります（カメラが北北東を向くため）。裏へ回るカメラでは穴が見えます。`birch` も向きは回さず（0度で）使ってください
- 断面カットは、向きを回した建物でも使えます
- 夜の灯り：`Kit.fires(名前, 位置)` の結果を集めて `Kit.snow()` と `Kit.ice_lake()` の `lamps` に渡すと、雪と氷が灯りの下で明るくなります。`Kit.warm(部品, lamps)` で、近くの部品にも灯りが当たります
- 氷に映したい部品は `Kit.reflect(部品, mirror)`。自分のモデルに材質だけ使うときは `Kit.dress(mesh, "matter", 0)`

## シェーダー早見表

どれも同じ光の仕組み（`air.gdshaderinc`）を使い、時間帯の色は `Look.set_hour()` が全部の材質にまとめて渡します。

| ファイル | 使いどころ | よく触る値 |
|---|---|---|
| `field.gdshader` | 雪原。どんな高さの面にも使える。風で削れた筋、踏み跡、雪の粒の輝き、地を這う雪煙 | `ridges` 筋の深さ、`streamers` 雪煙の量、`sparkle`、`wind_dir` |
| `snow.gdshader` | 木や物に積もった雪のかたまり | `snow_deep` 雪の中を通った光の色 |
| `ice.gdshader` | 凍湖。氷の厚み、傾いて見えるひび、気泡、吹きだまり、映り込み | `ice_shallow` `ice_deep` 岸と沖の色、`dusted` 雪に覆われる割合、`mirror_k` 映り込み |
| `rime.gdshader` | つらら、氷瀑、氷塊。半透明を使わない | `lamp_k` |
| `matter.gdshader` | 花崗岩、丸太、板、青灰スレート、鉄、白樺など20種を1つの材質で。番号は `matter.gdshaderinc` の先頭 | `cover` 上の面に積もる雪の割合、`fresh` 今夜の新雪 |
| `leaf.gdshader` | 針葉樹、白樺の冠、枯れ草 | `wind`、`peek` 丸く開く場所 |
| `flakes.gdshader` | 雪粒子。描画1回 | `amount` 量、`box_size` 範囲、`glitter` 晴天のダイヤモンドダスト |
| `flame.gdshader`、`smoke.gdshader` | 火（ドット絵の格子）と煙突の煙 | `flame_k`、`smoke_k` |
| `aurora.gdshader`、`sky.gdshader` | オーロラ、空、薄雲、星、月 | `aurora`（2つ目の数が強さ）、`sky_mid` `sky_top` `star_k` |
| `cloth.gdshader` | 旗、雪橇の覆い | `wind`、`through` |
| `matter_cut.gdshader`、`cut.gdshaderinc` | 隠れた人のまわりに窓を開ける版 | `window`（人の位置と開き具合） |
| `unit*.gdshader`、`contact.gdshader` | ドット絵のキャラ、隠れたときのシルエット、足元の影 | `tone`、`strength` |
| `finish.gdshader`、`shrink.gdshader` | 仕上げ（露出、にじみ、色の調子、縁ならし） | `exposure` `saturation` `contrast` `bloom` |
| `*_below.gdshader` | 氷に映る画のための軽い版 | なし |

**青い雪影の作り方：** 日なたは `sun_light`、日陰は `sky_light` だけで決まります。`stage/look.gd` の `HOURS` で、影を冷たくするなら `sky_light` の3つ目（青）を上げます。

**琥珀の灯りの作り方：** 灯りの近くでは空の青を引かせています（`air.gdshaderinc` の `used_to()`、強さは `settle`）。これがないと、雪の上で青と琥珀が混ざって桃色になります。

**Godot 4.8 の注意：** Compatibilityでは、影を落とす光がsRGB変換を1回余分に通るため、日なたの色が白っぽくなります。このキットは `sunlit()` で打ち消しています。Godot側が変わったら `look.gd` の `SUN_FOLDED` を `false` にしてください。

## 断面カットを自分のマップで使う

```gdscript
var cuts := Cuts.new()                                  # stage/cuts.gd
cuts.admit("my_wall", 三角形の頂点（PackedVector3Array）, 置き場所（Transform3D）)
cuts.add("my_wall", 材質)                               # cut.gdshaderinc を使う材質（matter_cut など）
cuts.run({キャラ: 足元の位置}, カメラの位置, delta)     # 毎フレーム
```

`cuts.behind(足元, カメラの位置)` で、誰が何の裏にいるかだけを尋ねることもできます。

## マップJSONを変えるとき

`data/map_nervika_winter_store.json` はこれまでの地域マップと同じ形式です（`grid_rows`、`tile_legend`、`elevation_step_m`、`units`）。増えたのは `slide` と `slide_rule` だけです。

- **すぐ効くもの：** `units` の配置と巡回（`patrol`）、`tile_legend` の通行可否と移動コスト、`slide_rule`
- **絵の作り直しが要るもの：** `grid_rows` の形と段差。地形の高さは `tools/land.py`、建物と小物の位置は `tools/world.py` に座標で書いてあります
- **まったく別のマップを作るとき：** 作り直しより、`kit_sample.gd` を写して部品箱で組むほうが早いです。規則の読み込みは `play/board.gd` がそのまま使えます

作り直す順番（Python 3、NumPy、Pillow、g++が必要。4コアで約3分）：

1. `python tools/bake.py <出力先>`
2. `python tools/parts.py <出力先>`
3. `godot --headless --path <プロジェクト> --script res://scenes/biome_09_nervika_hd2d_duet/tools/pack.gd -- <出力先>`

## Tripoなどのモデルを置く

シーンの `Guests` ノードの子に `.glb` を置きます。起動時に、色・法線・発光の絵はそのまま、光だけ舞台に合う材質へ替わり、氷にも映ります。明るく浮くときは `shaders/guest.gdshaderinc` の `tone` を下げてください。置いたモデルは断面カットの対象にはなりません。

---

## 書き出し（Android など）

書き出し対象が「すべてのリソース」（初期設定）なら、追加の設定なしで動きます。Godot 4.8 で PCK に書き出し、そのPCKだけで2つのシーンが起動することを確かめました（Linux版。APK そのものは未確認です）。

# 弱い所・できなかったこと

1. **FPSと実機の見え方は未確認です。** 規約どおりの設定になっていることは起動中の値を読んで確かめましたが、実機では動かしていません
2. **建物に裏の面がありません。** 固定カメラ用です
3. **針葉樹と白樺は、描いた絵を貼った面です。** 通常と俯瞰では自然ですが、最大まで寄ると面の重なりと、枝のドットの粗さが見えます
4. **灯りの光は焼き込みです。** 動かした灯りはまわりを照らしません。キャラと地面の光も場所ごとの焼き込みです
5. **通常の1m＝78画素では、キャラの1ドットが約1.4画素です。** 境目が1画素だけやわらかくなります
6. **雪は最大で約23cm、段の高さより上に積もっています。** キャラは雪の面に立つので、`elevation` の数字より少し高く見えるマスがあります
7. **オーロラは見上げ視点でだけ直接見えます。** 通常と俯瞰では空が画面に入らないため、氷の色に淡く混ざるだけです

## フォルダの中身

| 場所 | 役目 |
|---|---|
| `biome_09_nervika_hd2d_duet.tscn` / `.gd` | 本編の見本。操作、時間帯、配置 |
| `kit_sample.tscn` / `.gd` | 部品箱の見本 |
| `stage/` | 見た目：`look`（時間帯の色と光の表）、`kit`（部品箱）、`stage`（本編の舞台）、`cuts`（断面カット）、`mirror`（氷の映り込み）、`eye`（カメラ）、`picture`（描く段と仕上げ） |
| `play/` | 遊び：`board`（JSONの規則と滑り坂）、`unit`（キャラ）、`marks`（マス表示）、`panel`（情報帯とボタン） |
| `shaders/` | 再利用できるシェーダー |
| `data/` | マップJSON |
| `res/` | 生成ずみの絵と形。書体は BIZ UDPGothic と Zen Old Mincho を使う文字だけに絞ったもの（どちらも SIL OFL 1.1） |
| `tools/` | `res/` を作り直すための元。ふだんは不要 |
| `screenshots/` | 見本画像（Godotは取り込みません） |

味方の青い兵は、プロジェクトの敵兵の絵の赤を青に替えた仮のものです。元の絵には触っていません。旗の「雪の結晶と炎」はこの見本の飾りで、公国の正式な紋章ではありません。

## 参考にした資料

絵や図柄は写していません。形の理由と、雪や氷の見え方だけを参考にしました。

- 高床の倉（ロフト、スタッブール）：Wikipedia "Loft (building)"、ノルウェー民俗博物館の Ose の倉の解説
- 湖の氷の透明さ、ひび、気泡：Nordic Skaters "Black Ice"
- 雪国の描き方：80 Level "Winter Environments: Tips & Tricks"、Unreal Engine 公式の OCTOPATH TRAVELER II 開発者インタビュー
- オーロラの色と高さ：米国国立公園局（NPS）の解説
- 針葉樹が雪を落とす形：WorldAtlas のトウヒの解説

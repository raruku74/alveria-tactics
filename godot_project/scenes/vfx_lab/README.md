# 夕暮れの試射場

Godot 4.8 で [vfx_lab.tscn](vfx_lab.tscn) を開いて **F6**。第1章の進行やセーブには触れない。再生途中でもボタンを押し直すと、その場で次の技に切り替わる。

| キー | 操作 |
| --- | --- |
| 1 | サンダーストーム。詠唱から 0.70 秒で主落雷。0.06 秒停止して、演出時間で 0.165 秒後と 0.325 秒後に副落雷 |
| 2 | 紅蓮斬。0.25 秒の溜めからエリアスの攻撃を再生。8 fps の `hit_frame = 2` で斬り込み、0.05 秒停止 |
| 3 / 4 / 5 | 剣撃 / 槍突 / 斧撃 |
| 6 / 7 / 8 | 弓射 / 手裏剣 / 格闘の二連撃 |
| 9 / 0 | 投槍 / 回転投斧 |
| B / Shift+B | BREAK!! / SHIELD BREAK!! |
| M | 歩兵 → 騎馬 → ペガサス → ドラゴン。Q / W / E / R で直接選択 |
| D | 水平距離 1〜4 マスを循環。初期値 2 |
| Y | 目標の足元と発射側の高低差を 0 → +0.5 → +1 → −1 → −0.5 m の順に変更 |
| Space / Esc | 最後に選んだ技を再生 / 再生を中断。技の初期値は剣撃 |
| L | Low-Spec 切替。粒子、炎柱、影、縁光、画面歪みなどを削減。技のタイミングと地面の照り返しは維持 |
| S | 通常速度と 0.35 倍速を切替 |
| H | 操作パネルを隠す／戻す |

画面下のボタンからも11種の発射、M / D / Y / L / S の切替ができる。兵種・距離・高低差を変えると再生を中断する。続けて同じボタンか Space で試射する。1〜2 マスの投擲は D を 1 または 2 にして比較する。射程外の距離でも弾道を試せる。実戦の射程や攻撃可否は判定しない。

試射場の人物と地形は戦闘画面と同じ `HD2DPostProcessor`、`hd2d_sprite_pixel.gdshader`、`hd2d_terrain_pixel.gdshader` を参照する。1920×1080 出力時は 480×270 のワールドを4倍表示し、文字と操作パネルを出力解像度で重ねる。既存2技は初期距離・平地で従来の配置を使う。

槍はセリア、斧はベルン、弓はルッツのシートがインポート済みならその4コマを使う。未導入のときと剣・暗器・格闘・BREAK の代役はエリアス。各兵種の比較では同じ人物のまま高さ、踏み込み、離脱、風、砂煙と反動を切り替える。騎乗生物自体の絵は含まない。

## Batch 1

| ID | 見分けるポイント | 命中まで | 全長（停止込み） |
| --- | --- | ---: | ---: |
| `sword_slash` | 青白い斜めの切っ先と内側の細い弧 | 0.300 s | 0.670 s |
| `lance_thrust` | 翡翠色の穂先、突き抜ける光と風輪 | 0.317 s | 0.697 s |
| `axe_cleave` | 幅広の橙の弧、落下する刃と地割れ | 0.367 s | 0.862 s |
| `bow_shot` | 黄緑の矢羽根と山なりの弾道 | 0.350 s | 0.730 s |
| `shuriken_throw` | 紫の回転刃と交差する切り傷 | 0.300 s | 0.675 s |
| `brawl_combo` | 低い一撃から 0.115 秒後に高い一撃 | 0.283 s | 0.747 s |
| `lance_throw` | 長い柄、赤い房、鋼の穂先 | 0.333 s | 0.733 s |
| `axe_throw` | 回転する刃と二重の円弧 | 0.350 s | 0.790 s |
| `weapon_break` | 七宝の盾の亀裂、飛び散る破片と文字 | 0.300 s | 1.150 s |

全長は 8 fps の攻撃コマ 2 を命中にした場合。通常8種の停止は 50 ms、BREAK は 70 ms。格闘の二撃目は停止解除後の演出時間で計る。`impact` は1回。

## 別のシーンで使う

3D カメラのあるワールドにプレイヤーを一つ置く。座標は双方の足元のワールド座標。地形は描画レイヤー1、人物は2に置くと、床の照り返しと人物の縁光を別々に調整できる。

```gdscript
const Player := preload("res://scripts/vfx/vfx_player.gd")
var fx: Player = Player.new()

func setup_vfx(world: Node3D, post: HD2DPostProcessor, env: Environment, key: DirectionalLight3D) -> void:
    world.add_child(fx)
    fx.bind(post, env, key)

func show_strike(actor: DioramaUnitSprite, target: Node3D) -> bool:
    return fx.play(&"crimson_slash", actor.global_position, target.global_position,
        {"strike_delay": actor.hit_time()})

func dive(actor: DioramaUnitSprite, target: Node3D) -> bool:
    return fx.play(&"lance_thrust", actor.global_position, target.global_position,
        {"mount_type": "pegasus", "strike_delay": actor.hit_time(), "seed": 71})
```

- [mount_profile.gd](../../scripts/vfx/mount_profile.gd) が姿勢と発生点を供給する。`mount_type` は `infantry`（省略時）、`cavalry`、`pegasus`、`wyvern`。武器8種で未知の値は現在の再生を保って `false` を返す。従来2技とシステム演出は兵種設定の影響を受けない。`weapon_break` では `{"shield_break": true}` で文字を切り替える。
- [weapon_path.gd](../../scripts/vfx/weapon_path.gd) が発生点から目標の胸（足元 + 0.41 m）に向かう3次元軌道を組む。近接の手元は移動に追従し、飛び道具は発射位置を固定する。飛翔時間は命中前に収まるように設定する。描画用オフセットは役者の元の座標に加算し、次の `play` に渡す座標には含めない。
- [physical.gd](../../scripts/vfx/physical.gd) は単一の武器演出。剣などの輪郭は解析的な帯と `Trail3D` を併用する。Low-Spec では補助の軌跡、粒子数、縁光、被写界深度の強調などを削り、主要な輪郭と命中時刻を維持する。[weapon_break.gd](../../scripts/vfx/weapon_break.gd) は12枚の破片を個別に回転・落下させる。スローは破片と文字のローカルな動きに限る。

- `play(id, caster_pos, target_pos, options)` が成功すると直ちに最初の `sampled` が届く。人物の同期には再生前にシグナルを接続する。[vfx_lab.gd](vfx_lab.gd) の `_pose` が差分移動、白フラッシュと攻撃コマの接続例。攻撃同期する技は `windup + strike_delay` が命中時刻になる。
- `impact(id)` は主命中の1回。`reset_pose` で表示を元に戻し、自然に終わった時だけ `finished(id)` が届く。時戻しや場面転換では `cancel()` を呼ぶ。技を切り替えても前の命中通知は残らない。
- `speed` とヒットストップは演出の時計だけに作用する。`options.seed` は演出専用の乱数シード。`low_spec` は合成側の画質も切り替える。`prepare(id, caster_pos, target_pos)` で形状と技名の書体を事前に準備できる。再利用待ちの演出は最大2件。
- 武器や専用技への流用は [catalog.tres](../../scripts/vfx/catalog.tres) に ID と [VfxCue の定義](../../scripts/vfx/vfx_cue.gd) を追加する。例えば回復杖には `shake_px = 0`、`shockwave = false`、`flash = 0`、`recoil = 0` を指定できる。新しい形状や動きが必要なら [sequence.gd](../../scripts/vfx/sequence.gd) を継承し、生成・毎フレームの更新・再利用前の片付けを `build` / `sample` / `retire` に実装する。

## 検証を再現する

リポジトリ直下の PowerShell から、変数を設定して必要な行を実行する。初回はエディタで素材のインポートを済ませておく。

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$scene = 'res://scenes/vfx_lab/vfx_lab.tscn'
$display = @('--path', 'godot_project', '--rendering-method', 'gl_compatibility', '--fullscreen', '--resolution', '1920x1080')

# 試射
& $godot @display $scene

# 入力、実際の表示コマ、命中通知、照明復元、連打、カメラ移動、割り込み
& $godot @display $scene -- --verify

# 実時間計測
& $godot @display --disable-vsync --max-fps 0 $scene -- --bench

# Batch 1 の全33条件 × 2画質を計測して batch1_benchmark.csv を保存
& $godot @display --disable-vsync --max-fps 0 $scene -- --bench --batch

# Low-Spec で投槍 → 投斧 → BREAK を12回反復し、初回を含めて BREAK の全フレームを記録
& $godot @display --disable-vsync --max-fps 0 $scene -- --bench --break-check

# Batch 1 の実フレーム、比較シート、30 fps WebP。既存2技の画像には触れない
& $godot @display --fixed-fps 60 $scene -- --batch --motion

# 画像を再生成。動画が不要なら --motion を外す
& $godot @display --fixed-fps 60 $scene -- --capture --motion

# 既存の戦闘テスト
& $godot --headless --path godot_project --script res://tests/run_tests.gd
```

`--bench` は技・画質ごとに1回通して再生後、次の3回を開始処理から終了処理まで計測する。描画完了通知間の実時間を集計し、画像の読み戻しは行わない。初回のシェーダーコンパイルや端末の表示リフレッシュレートは別途考慮する。

`--batch` の比較シートは1920×1080の合成後画像の切り抜き。F00 は再生開始、F01 から 1/60 秒ずつ進む。動画は偶数フレームを等速で収録する。[結果と測定条件](../../../docs/screenshots/vfx_lab/batch1_report.md)

`--capture` は60分の1秒刻みで描画し、[比較画像の保存先](../../../docs/screenshots/vfx_lab/) に同名ファイルを上書きする。`*_sequence.png` は各技の代表5コマ、`contact_frames.png` は命中前後の連続5コマ、`quality.png` は同一時刻での画質比較。`--motion` 付きでは通常画質のアニメーション WebP も保存する。

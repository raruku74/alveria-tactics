# 夕暮れの試射場

Godot 4.8 で [vfx_lab.tscn](vfx_lab.tscn) を開いて **F6**。第1章の進行やセーブには触れない。再生途中でもボタンを押し直すと、その場で次の技に切り替わる。

| キー | 操作 |
| --- | --- |
| 1 | サンダーストーム。詠唱から 0.70 秒で主落雷。0.06 秒停止して、演出時間で 0.165 秒後と 0.325 秒後に副落雷 |
| 2 | 紅蓮斬。0.25 秒の溜めからエリアスの攻撃を再生。8 fps の `hit_frame = 2` で斬り込み、0.05 秒停止 |
| L | Low-Spec 切替。粒子、炎柱、影、縁光、画面歪みなどを削減。技のタイミングと地面の照り返しは維持 |
| S | 通常速度と 0.35 倍速を切替 |
| H | 操作パネルを隠す／戻す |

上の4操作は画面下のボタンでも使える。試射場の人物と地形は戦闘画面と同じ `HD2DPostProcessor`、`hd2d_sprite_pixel.gdshader`、`hd2d_terrain_pixel.gdshader` を参照する。1920×1080 出力時は 480×270 のワールドを4倍表示し、技名と操作パネルを出力解像度で重ねる。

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
```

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

# 画像を再生成。動画が不要なら --motion を外す
& $godot @display --fixed-fps 60 $scene -- --capture --motion

# 既存の戦闘テスト
& $godot --headless --path godot_project --script res://tests/run_tests.gd
```

`--bench` は技・画質ごとに1回通して再生後、次の3回を開始処理から終了処理まで計測する。描画完了通知間の実時間を集計し、画像の読み戻しは行わない。初回のシェーダーコンパイルや端末の表示リフレッシュレートは別途考慮する。

`--capture` は60分の1秒刻みで描画し、[比較画像の保存先](../../../docs/screenshots/vfx_lab/) に同名ファイルを上書きする。`*_sequence.png` は各技の代表5コマ、`contact_frames.png` は命中前後の連続5コマ、`quality.png` は同一時刻での画質比較。`--motion` 付きでは通常画質のアニメーション WebP も保存する。

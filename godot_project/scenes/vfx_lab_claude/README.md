# 月夜の運河・試射場

Godot 4.8 で [vfx_lab_claude.tscn](vfx_lab_claude.tscn) を開いて **F6**。第1章、戦闘エンジン、Codex 版の試射場には触れない。

| キー | 操作 |
| --- | --- |
| 1 | ブリザード（アルマ、6マス先）。1.43 秒で命中、命中から 0.80 秒後に砕ける |
| 2 | 銀閃穿（セリア、隣接）。0.67 秒で命中。公式シートの `hit_frame = 2` と一致 |
| L | Low-Spec 切替（再生中も可） |
| S | 0.35 倍速の切替 |
| H | 操作パネルを隠す／戻す |

1・2・L・S は画面下のボタンでも操作できる。

## 組み込み

```gdscript
const Director := preload("res://scripts/vfx_claude/cast_director.gd")
var fx: Director = Director.new()

world.add_child(fx)
fx.bind(post, {"environment": env, "key": sun, "frost": [water_material, frost_overlay_material]})
fx.sampled.connect(_pose)        # fx.cast の値で人物・カメラ・灯りを動かす。例は vfx_lab_claude.gd の _pose
fx.reset_pose.connect(_release)
fx.play(&"silver_pierce", caster_feet, target_feet, {"strike_delay": actor.hit_time(), "sheet": actor.clips.attack, "px": 1.0 / 63.0})
```

- `impact(id)` は命中時に1回、`finished(id)` は自然に終わった時だけ届く。時戻しや場面転換では `cancel()`。
- `prepare()` をロード中に呼ぶと、形状と技名を先に作れる。
- 凍結は `frost_field.gdshaderinc` をワールド座標で評価する。石畳は `frost_overlay.gdshader` を `material_overlay` に載せ、水面はシェーダーに include する。ブリザードに `height_at`（座標から地面の高さを返す Callable）を渡すと、段差にも氷が沿う。
- 描画は Compatibility で調整した。Compatibility の unshaded は色を sRGB として扱うため、出力色は `paint()` を通す。

## 検証

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$scene = 'res://scenes/vfx_lab_claude/vfx_lab_claude.tscn'
$show = @('--path', 'godot_project', '--rendering-method', 'gl_compatibility', '--borderless', '--position', '0,0', '--resolution', '1920x1080', '--disable-vsync', '--max-fps', '0')
& $godot @show $scene -- --verify
& $godot @show $scene -- --bench
```

計測や `--verify` は他の Godot を閉じて1つずつ実行する。画像は `--shots=<dir> --id=blizzard --all --at=26,58,...` で書き出し、[make_sheets.py](make_sheets.py) でまとめる。

アルマは公式の1枚絵しかないため、待機と詠唱の4コマは [make_lab_art.py](art/make_lab_art.py) で派生させた仮素材。

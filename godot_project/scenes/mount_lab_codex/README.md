# 石橋の騎乗演習

[独立シーン](mount_lab.tscn)を Godot 4.8 Standard で F6 起動。初期表示は夕暮れの白天馬とセリア。Space で急降下し、命中後に出発点へ戻る。第1章の進行、戦闘判定、セーブは扱わない。

## 試し方

- まず **2 → Space** で白天馬を見る。**S** で 0.35 倍速にして **W** を交互に押すと、動きを止めずに翼端と前傾の差が分かる。**3 → Space** は飛竜の斧、**4 → Space** は軍馬の前脚上げと斧。
- **H → R → Space** で左向きの高地攻撃。もう一度 **H → Space** で低地攻撃。**M** は進路に別の高さ 1 m の石段を置き、3 マス先まで往復する。
- マウスと横画面タッチは右上の6枠と下端の8枠。軍馬だけは左上の騎手欄でも交代できる。番号、向き、段差の変更は演出を中断して配置を戻す。攻撃・移動は押し直せる。

| キー | 画面での操作 |
| --- | --- |
| 1 / C | 軍馬。セリアの槍とエリアスの剣を C または左上の「交代」で切替 |
| 2 / 5 | 白天馬 / 黒天馬。セリアの槍 |
| 3 / 6 | 帝国飛竜 / レヴナント魔竜。ベルンの斧 |
| 4 | 重装軍馬。ベルンの斧 |
| Space / M | 攻撃 / 移動 |
| H / R | 目標の高さを平地 → +1 → −1 m / 左右反転 |
| S / W | 等速と 0.35 倍速 / 飛行4種の翼補助。初期値 OFF |
| L / D | 標準・軽量 / 夕暮れ・昼 |

ルッツは石橋脇で演習に立ち会う。標的は帝国槍兵。既設の足音、飛行音、剣・槍・斧、鎧の命中音を再生する。GIF は無音。

## 起動と再検証

リポジトリ直下の PowerShell で実行する。既存のインポート済みプロジェクトを使う。配備済みのマウント、ベルン、ルッツ、敵、フォント、効果音のうち未追跡の素材はコミットに含めていない。マウントの PNG は未インポートでも読み込める。

```powershell
$godot = 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'
$scene = 'res://scenes/mount_lab_codex/mount_lab.tscn'
& $godot --path godot_project --resolution 1920x1080 --borderless $scene
& $godot --path godot_project --resolution 1872x864 --borderless $scene -- --mobile-test
```

下記は両解像度で検証・計測・実フレーム採取を順番に行う。必要な引数だけでも起動できる。レポートと画像の保存先は [docs/screenshots/mount_lab_codex](../../../docs/screenshots/mount_lab_codex/)。最後の Python スクリプトは Pillow を使い、PC 採取時の中間フレーム（同フォルダの `*.tmp`）を連続コマと GIF にまとめる。

```powershell
& $godot --path godot_project --borderless --resolution 1920x1080 --disable-vsync --max-fps 0 $scene -- --verify --bench --capture
& $godot --path godot_project --borderless --resolution 1872x864 --disable-vsync --max-fps 0 $scene -- --verify --bench --capture --mobile-test
python godot_project/scenes/mount_lab_codex/gallery.py
& $godot --path godot_project --headless --script res://tests/run_tests.gd
& $godot --path godot_project --headless --script res://tests/run_campaign_tests.gd
```

## 位置と時間の基準

- [mount_actor.gd](mount_actor.gd) の原点は地面。カメラ基底を渡して、144×96 の体と 64×64 の騎手を同じ軸で傾ける。各モーションの鞍中心は `saddle_anchor + saddle_offsets[frame]`、左向きは `143 − x`。91 行目の下端を接地し、騎手の腰を固定したまま手前の脚だけを曲げる。人物は 55 px/m、馬は 0.0135 m/px、竜は 0.0148 m/px。翼補助は鞍・顔・脚を避け、分割メッシュの外側を変形する。
- [mount_strike.gd](mount_strike.gd) では助走・上昇後、各素材の fps で攻撃を再生する。0 始まりのマウント第7フレームと騎手第2フレームで接触し、ローカル時刻を 0.05 秒保持。白天馬・黒天馬は 1.15 → 2.10 m、竜は 1.25 → 2.30 m が基準。待機の上下動と足元の影は高度に追従する。
- 既存 VFX のカタログ、`physical.gd`、`mount_profile.gd`、`weapon_path.gd`、火花、ストロークを使用。鞍から求めた握り位置と標的の胸を同じ座標系で渡す。画面参照を伴うプレイヤーの後処理は通さず、衝撃波を地面のリングで描く。
- PC は 3D 最大 1080p・MSAA 2×。実機 mobile と `--mobile-test` は最大 900p・MSAA 無効、UI は原寸。モバイル実機では 60 fps 上限。空は BG_SKY、影地図は標準 2048・軽量 1024。軽量時は MSAA、補助光、粒子も削減。画面・深度の読み戻しを行う描画シェーダーは使わない。
- [verify.gd](verify.gd) は全6種 × 3モーション × 14コマ × 左右を検査する。実際の腰と鞍のノードを元絵の座標に逆変換して照合。各種の平地、反転高地・スロー・軽量、反転低地・昼の攻撃と移動を描画し、入力、命中姿勢、武器の始終点、視野、帰還、段越えと迂回を確認する。タッチは Viewport に注入したイベントで確認。

## 2026-12-28 の確認結果

Windows、Godot 4.8-stable、OpenGL Compatibility、GeForce GTX 960（582.78）。両条件とも標準品質、影 2048、VSync と FPS 上限を解除。全種の予熱後、飛行は翼補助 ON で等速の攻撃と移動を1回ずつ実行した。各描画終了間の実時間から集計し、素材の切替・画像保存を除外。端末実機での描画、物理タッチ、スピーカー出音の聴取は未確認。

| 画面 | 秒 | フレーム | 平均 fps | p95 / 最大 ms | 16.67 ms 超 |
| --- | ---: | ---: | ---: | ---: | ---: |
| [1920×1080](../../../docs/screenshots/mount_lab_codex/bench_pc.txt) MSAA 2× | 21.451 | 6,397 | 298.22 | 3.467 / 4.336 | 0 |
| [1872×864](../../../docs/screenshots/mount_lab_codex/bench_mobile.txt) PC 上の mobile-test、MSAA 無効 | 21.447 | 8,996 | 419.45 | 2.490 / 3.308 | 0 |

両方とも 3,249 描画ステップ、7,186 項目で失敗・エラー・警告 0。スマホ模擬は 2.4 px/dp で最小 48.33 dp。既存の戦闘 47 件・1,989 項目、キャンペーン 20 件・1,648 項目も失敗・エラー 0。

| 素材 | 連続コマ | 等速 GIF（25 fps / 2.20 秒） |
| --- | --- | --- |
| 白天馬 | [上昇から帰還](../../../docs/screenshots/mount_lab_codex/02_pegasus.png) | [槍の急降下](../../../docs/screenshots/mount_lab_codex/02_pegasus.gif) |
| 帝国飛竜 | [上昇から帰還](../../../docs/screenshots/mount_lab_codex/03_wyvern.png) | [斧の強襲](../../../docs/screenshots/mount_lab_codex/03_wyvern.gif) |
| 重装軍馬 | [疾走から帰還](../../../docs/screenshots/mount_lab_codex/04_armored.png) | [斧の突撃](../../../docs/screenshots/mount_lab_codex/04_armored.gif) |

[体格比較](../../../docs/screenshots/mount_lab_codex/scale.png) は全員の足元をそろえた正投影。[翼補助の比較](../../../docs/screenshots/mount_lab_codex/wings.png) は同じ時刻・視点で上段 OFF、下段 ON。[移動](../../../docs/screenshots/mount_lab_codex/move.png) と [PC](../../../docs/screenshots/mount_lab_codex/pc_1920x1080.png)・[横画面模擬](../../../docs/screenshots/mount_lab_codex/mobile_1872x864.png) も収録。シートの時刻は攻撃開始からの採取時刻で、実際の接触時刻とは最大1コマの差がある。

翼補助は羽先の上下と機体の傾きに効く。引きの急降下はこのまま動作を比較できる。寄りの待機や帰還で翼を畳む動き、翼の表裏を見せる動きには、追加のキーフレームが必要になる。

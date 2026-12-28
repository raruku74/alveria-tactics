# 石橋の騎乗演習

[独立シーン](mount_lab.tscn)を Godot 4.8 Standard で F6 起動。初期表示は夕暮れの白天馬とセリア。Space で急降下し、命中後に出発点へ戻る。第1章の進行、戦闘判定、セーブは扱わない。

## 試し方

- **2 → Space** で白天馬が上昇し、翼を広げて突入する。**S** の 0.35 倍速では、命中後に翼を振り下ろして上昇する様子が見やすい。**6 → Space** はレヴナント魔竜とベルンの斧、**4 → Space** は重装軍馬の前脚上げと斧。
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
| S / W | 等速と 0.35 倍速 / 飛行4種の降下角度を通常と急角度で切替。初期値は通常 |
| L / D | 標準・軽量 / 夕暮れ・昼 |

ルッツは石橋脇で演習に立ち会う。標的は帝国槍兵。既設の足音、飛行音、剣・槍・斧、鎧の命中音を再生する。GIF は無音。

## 起動と再検証

リポジトリ直下の PowerShell で実行する。既存のインポート済みプロジェクトを使う。マウントの PNG は未インポートでも読み込める。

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
& $godot --path godot_project --headless --script res://tests/run_official_tests.gd
& $godot --path godot_project --headless --script res://tests/run_trade_tests.gd
```

## 位置と時間の基準

- [mount_actor.gd](mount_actor.gd) の原点は地面。人物は 55 px/m、馬は 0.0135 m/px、竜は 0.0148 m/px。01・04 は 144×96 の待機・移動・攻撃各14コマを維持し、91 行目の下端を接地する。02・03・05・06 は全動作で `motions.flight_nb3_4f` の 144×112、横4コマを使う。高度はセル下端から測る。翼は原画のまま表示し、W は機体と騎手を一緒に傾ける。
- 鞍中心は `saddle_anchor + saddle_offsets[frame]`、左向きは `143 − x`。06 は革帯にある印を鞍の上縁に合わせるため、ラボ内でのみ F0〜3 の y に `[-9, -8, 0, -7]` px を加える。F2 は原本どおり (72, 32)。各コマの中央で原画の揚力を保ち、切替前後は素体と騎手の共通の親を上下させて腰の高さを滑らかにつなぐ。
- [mount_strike.gd](mount_strike.gd) の時刻とフレーム番号は 0 始まり。待機・移動は天馬 7.7 fps、竜 7.5 fps。攻撃時は現在のコマから順に進み、頂点から命中まで最も幅の広い F1 で滑空する。天馬は基準高度 1.15 → 2.10 m、0.76 秒で接触。竜は 1.25 → 2.30 m、0.93 秒で接触。最低高度は平地・低地で 0.21 m、高地で 1.06 m。地上軍馬は従来の攻撃 F7 で命中する。騎手は全種 F2 で命中し、0.05 秒静止。離脱時の羽ばたきは 1.9 倍から 0.5 秒で通常速度に戻る。
- 既存 VFX のカタログ、`physical.gd`、`mount_profile.gd`、`weapon_path.gd`、火花、ストロークを使用。鞍から求めた握り位置と標的の胸を同じ座標系で渡す。画面参照を伴うプレイヤーの後処理は通さず、衝撃波を地面のリングで描く。
- PC は 3D 最大 1080p・MSAA 2×。実機 mobile と `--mobile-test` は最大 900p・MSAA 無効、UI は原寸。モバイル実機では 60 fps 上限。空は BG_SKY、影地図は標準 2048・軽量 1024。軽量時は MSAA、補助光、粒子も削減。画面・深度の読み戻しを行う描画シェーダーは使わない。
- [verify.gd](verify.gd) は飛行4種 × 3動作 × 4コマ × 左右と、軍馬2種 × 3動作 × 14コマ × 左右の計264姿勢を検査する。表示テクスチャと PNG の可視画素、腰と鞍を素体の座標に戻した位置、コマ境界での高さ、滑空と離脱のテンポを照合。平地、反転高地・スロー・軽量、反転低地・昼で攻撃と移動を描画し、不透明画素の各列下端と床の距離、影、武器の始終点、視野、帰還、段越えと迂回を確認する。タッチは Viewport に注入したイベントで確認。

## 2026-12-28 の確認結果

Windows、Godot 4.8-stable、OpenGL Compatibility、GeForce GTX 960（582.78）。両条件とも標準品質、影 2048、VSync と FPS 上限を解除。全種の予熱後、飛行は急角度で等速の攻撃と移動を1回ずつ実行した。各描画終了間の実時間から集計し、素材の切替・画像保存を除外。端末実機での描画、物理タッチ、スピーカー出音の聴取は未確認。

| 画面 | 秒 | フレーム | 平均 fps | p95 / 最大 ms | 16.67 ms 超 |
| --- | ---: | ---: | ---: | ---: | ---: |
| [1920×1080](../../../docs/screenshots/mount_lab_codex/bench_pc.txt) MSAA 2× | 21.489 | 6,415 | 298.52 | 3.465 / 3.938 | 0 |
| [1872×864](../../../docs/screenshots/mount_lab_codex/bench_mobile.txt) PC 上の mobile-test、MSAA 無効 | 21.484 | 9,023 | 419.99 | 2.486 / 4.558 | 0 |

[PC](../../../docs/screenshots/mount_lab_codex/verify_pc.txt)・[スマホ模擬](../../../docs/screenshots/mount_lab_codex/verify_mobile.txt) は各 3,265 描画ステップ、13,585 項目で失敗・エラー 0。測定した翼端・足先を含む輪郭と床の最小距離は 02 が 0.194 m、03 が 0.182 m、05 が 0.168 m、06 が 0.287 m。スマホ模擬のボタンは 2.4 px/dp で最小 48.33 dp。

既存回帰は [戦闘 47 件](../../../docs/screenshots/mount_lab_codex/run_tests.txt)・[キャンペーン 20 件](../../../docs/screenshots/mount_lab_codex/run_campaign_tests.txt)・[公式装備等 16 件](../../../docs/screenshots/mount_lab_codex/run_official_tests.txt)・[交換 11 件](../../../docs/screenshots/mount_lab_codex/run_trade_tests.txt) の計94件・4,999項目。失敗・エラー 0。

| 素材 | 連続コマ | 等速 GIF（25 fps / 2.20 秒） |
| --- | --- | --- |
| 白天馬 | [上昇から引き上げ](../../../docs/screenshots/mount_lab_codex/02_pegasus.png) | [槍の急降下](../../../docs/screenshots/mount_lab_codex/02_pegasus.gif) |
| 帝国飛竜 | [上昇から引き上げ](../../../docs/screenshots/mount_lab_codex/03_wyvern.png) | [斧の強襲](../../../docs/screenshots/mount_lab_codex/03_wyvern.gif) |
| 重装軍馬 | [疾走から帰還](../../../docs/screenshots/mount_lab_codex/04_armored.png) | [斧の突撃](../../../docs/screenshots/mount_lab_codex/04_armored.gif) |
| 黒天馬 | [上昇から引き上げ](../../../docs/screenshots/mount_lab_codex/05_dark_pegasus.png) | [槍の急降下](../../../docs/screenshots/mount_lab_codex/05_dark_pegasus.gif) |
| レヴナント魔竜 | [上昇から引き上げ](../../../docs/screenshots/mount_lab_codex/06_revenant_dragon.png) | [斧の強襲](../../../docs/screenshots/mount_lab_codex/06_revenant_dragon.gif) |

[羽ばたき全16コマ](../../../docs/screenshots/mount_lab_codex/wings.png) と [鞍の2倍拡大](../../../docs/screenshots/mount_lab_codex/saddles.png) は待機時の実描画を鞍中心で切り出した。4種とも全コマで腰と鞍の接触を目視確認した。[体格比較](../../../docs/screenshots/mount_lab_codex/scale.png) は徒歩エリアスを基準にした正投影。この撮影に限り、飛行 F0 の蹄・爪の下端を床に合わせている。

[移動](../../../docs/screenshots/mount_lab_codex/move.png) と [PC](../../../docs/screenshots/mount_lab_codex/pc_1920x1080.png)・[横画面模擬](../../../docs/screenshots/mount_lab_codex/mobile_1872x864.png) も収録。シートの時刻は攻撃開始からの採取時刻で、実際の接触時刻とは最大1コマの差がある。

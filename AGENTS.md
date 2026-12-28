# Alveria Tactics 制作指針

Windows（GTX 960）と Galaxy S26 Ultra（横画面・タッチ）で、盤面と演出を読み取れる HD-2D タクティカル SRPG。目標は 60 fps、省電力時は 30 fps も可。

## 依頼から完了まで

- **目標・成果物・検収基準** が軸。ひとことの依頼でも [確定仕様](SPEC.md)・[進捗](PROGRESS.md)・実装の該当箇所から補う。[依頼例](docs/task_prompts.md)は必要なときだけ使う。
- 開始時の差分と担当を確認し、既存作業を保全する。他の担当者が編集中のファイルは避け、独立した作業を進める。
- 実装は動く成果物まで進める。問題は再現し、原因を直して同じ条件で検証する。読み取り専用の依頼は調査結果を返して終える。
- 変更したら `PROGRESS.md` に成果・起動方法・検証結果・未確認点を残し、今回の差分だけをローカルコミットする。公開・push は明示依頼時のみ。

## 何をもって検収するか

- 戦闘は操作前後の状態と回帰テスト、[第1章](godot_project/scenes/ch01_battle/README.md)の操作はマウスとタッチ、[演出](godot_project/scenes/vfx_lab/README.md)は実フレームで確かめる。性能は端末・解像度・設定・測定値を記録し、PC 模擬と実機を区別する。
- Tripo 3D / Nano Banana 3 用プロンプトはスマホでコピーできるコードブロックでも渡す。見本・確認レンダーはチャットに直接、または成果物ディレクトリにコピーして絶対パスで埋め込む。

戦闘の回帰テストはリポジトリ直下から実行する。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --headless --path godot_project --script res://tests/run_tests.gd
```

## 制作上の境界

- 最終判断・試遊は監督、物語は ChatGPT、美術・仕様は Antigravity、実装は Codex / Claude Code が依頼ごとに分担する。企画原本は Notion「HD-2D タクティクスRPG 制作マスターノート（個人開発）」。**明示の依頼がない限り「【秘匿】ストーリー」を開かず、要約や露出もしない。**
- `godot_project/` は Godot 4.8 Standard、静的型付き GDScript、`gl_compatibility` または `mobile`。戦闘・AI・成長・乱数・時戻しは描画や UI に依存しない `scripts/core/` に置く。データは JSON / Resource、表示と演出は `scripts/presentation/`・`scripts/vfx/`・`scenes/`。
- 描画標準は **原寸 HD-2D（PC `1080p` / Android 標準 `900p`・UIは常に端末原寸、スマホ既定 `60 fps` 上限＋`120 fps` 設定可）**。実寸巨大建築 3D × ~1.0m 接地ドット絵 2D キャラ（不透明カットアウトは `depth_draw_opaque` と `if (alb.a < 0.5) discard;` を使い `ALPHA` は代入しない）＋自動断面カット。**Android（`gl_compatibility` / Adreno GLES3）では 3D `SubViewport` を `MSAA_DISABLED` 固定・`hint_depth_texture` / `hint_screen_texture` 不使用・空ドームは `Environment.BG_SKY`・影地図 `2048`（軽量 `1024`）を必須規約とする**（詳細：[SPEC.md](SPEC.md) §1）。
- 1 マスは 1 m 四方。地形・小物は [Tripo 3D 制作基準 §3](docs/alveria_prop_master_list.md)、ドット絵は `.agents/skills/nb3-pixel-character-craft/` を参照。**`assets_raw/maps/alveria_world_map_v4_master.jpg` は編集禁止。**

# Alveria Tactics 制作指針

個人プレイ用の HD-2D タクティカル SRPG。Windows（GTX 960）と Galaxy S26 Ultra（横画面、タッチ）で、盤面と演出を読み取れる 60 fps を目指す。省電力時は 30 fps も可。

## 依頼の書き方

必要な部分だけ使う。短い依頼でも既存の仕様や実装から補える情報は自分で調べる。

```text
目標      誰が、どの場面で、何をできるようになるか
背景      仕様、再現操作、既存シーン、見本
成果物    動くもの、保存先、必要な記録
境界      担当ファイル、読み取り専用部分、変えてはいけない挙動
検収      再現手順、期待値、比較条件、対象端末
```

## 実装から検収まで

- `SPEC.md` が確定仕様、`PROGRESS.md` が進捗。企画原本は Notion「HD-2D タクティクスRPG 制作マスターノート（個人開発）」。**明示の依頼がない限り「【秘匿】ストーリー」を開かず、要約や露出もしない。**
- 担当範囲と開始時の差分を確認し、他の担当者と同じファイルを並行編集しない。既存の作業を保存する。最終判断と試遊は監督、物語は ChatGPT、美術・仕様は Antigravity、実装は Codex / Claude Code が依頼ごとに分担する。
- **継続実行・自律修正・結果検証を標準にする。** 範囲内の実装方法は自分で選び、動くところまで進める。失敗や指摘は再現して原因を調べ、修正後に同じ条件で再検証する。検収基準を緩めて通さない。判断や権限が必要な部分だけ保留し、独立に進められる部分を終える。
- 挙動は利用者の操作で、描画は実フレームで確認する。性能は端末・解像度・設定・測定値を記録し、PC 上の模擬確認と実機確認を区別する。戦闘の回帰テストはリポジトリ直下から実行できる。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --headless --path godot_project --script res://tests/run_tests.gd
```

- 作業終了時は `PROGRESS.md` に成果、起動方法、検証結果と未確認点を残す。引き継ぎ前に対象差分だけをローカルコミットする。外部公開や push は明示された場合のみ。
- スマホから保存できるよう、Tripo 3D / Nano Banana 3 用プロンプトはチャットにコピー可能なコードブロックでも載せる。見本と確認レンダーはチャットに埋め込むか、ユーザー向け成果物のディレクトリにコピーして絶対パスで埋め込む。

## 実装とアートの互換条件

- `godot_project/` は Godot 4.8 Standard、静的型付き GDScript、`gl_compatibility` または `mobile`。戦闘、AI、成長、乱数、時戻しは `scripts/core/` に閉じ、描画ノードや UI に依存させない。コンテンツは JSON / Resource から読み込む。表示と演出は `scripts/presentation/`、`scripts/vfx/`、`scenes/` で扱う。
- 270p PixelGrid のキャラクターは 2D ドットの `Sprite3D`。不透明カットアウトは `depth_draw_opaque` と `if (alb.a < 0.5) discard;` を使う。`ALPHA` への代入は 1.0 でも透明描画に回り、前後関係が崩れる。
- 1 マスは 1 m 四方。プロップは底面中央を原点、最低 Y を 0、正面を +Z とする。Tripo 3D は地形・小物用。原本と見本は `assets_raw/tripo_3d/`、利用する GLB は `godot_project/assets/props/` に置く。`assets_raw/maps/alveria_world_map_v4_master.jpg` は編集禁止。
- Tripo は「HDモデル → H3.0 - 高速・バランス」（30 cr）。見本は #FFFFFF 無地、床・影・余分な破片なし、35–45° の斜め前。細い格子や金網を避け、アーチの穴と壁厚を明確にする。形が良ければ色は Python / Godot で補正する。
- 夕景の GLB はマット仕上げ。metallic 0、metallic / roughness テクスチャを解除、roughness 0.86–0.88、metallic_specular 0.18、H3.0 の normal_scale 0.55。
- 素材制作は `.agents/skills/nb3-pixel-character-craft/`、HD-2D 参考実装は `reference/hd2d-nano-banana-3-pipeline/`、補助ツールは `tools/`（Python 3.13、Pillow、NumPy）。

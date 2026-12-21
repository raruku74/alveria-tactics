# Galaxy S26 Ultra 横画面テスト APK 手順 ＆ Codex フェーズ 1 引き継ぎガイド

最終更新: `2026-12-21`  
対象環境: **Godot 4.8-stable (`gl_compatibility`)** → **Samsung Galaxy S26 Ultra**（Snapdragon 8 Elite Gen 5 / Adreno 840 / 横画面ダイレクト APK サイドロード）

---

## 1. Godot 4.8 内蔵 Android SDK Manager での初回セットアップ（所要 約 5〜10 分）

Godot 4.8 には **OpenJDK 17・Android SDK・デバッグキーストアをエディタ内から自動導入できる内蔵マネージャー** が備わっています（`editor_settings-4.8.tres` に保存先パスが既定設定済み）。

1. **Godot 4.8 エディタで本プロジェクトを開く**
   ```powershell
   & "D:\tools\godot-4.8\Godot_v4.8-stable_win64.exe" --editor --path "d:\alveria-tactics\godot_project"
   ```
2. **エクスポートテンプレートのインストール（初回のみ）**
   - 上部メニュー `エディタ` → `エクスポートテンプレートの管理...` → `ダウンロードしてインストール`（`4.8.stable` 用テンプレートを取得）
3. **Android SDK & Java 17 のワンクリック導入（初回のみ）**
   - 上部メニュー `エディタ` → `エディタ設定...` → `エクスポート` → `Android` を開く
   - `Java SDK` / `Android SDK` / `デバッグキーストア` 欄の横にある **内蔵マネージャー／自動インストールボタン** から一括導入する
   - 既定保存先（変更不要）:
     - Java 17: `C:/Users/81808/AppData/Roaming/Godot/java-sdk-17`
     - Android SDK: `C:/Users/81808/AppData/Roaming/Godot/android-sdk`
     - Debug Keystore: `C:/Users/81808/AppData/Roaming/Godot/keystores/debug.keystore`
4. **Android エクスポートプリセット作成（`.gitignore` 対象のため各 PC ローカル管理）**
   - 上部メニュー `プロジェクト` → `エクスポート...` → `追加...` → **`Android`**
   - 推奨設定（Galaxy S26 Ultra 横画面最適化）:
     - **アーキテクチャ**: **`arm64-v8a` のみ ON**（S26 Ultra は 64bit ARM 専用のため、`armeabi-v7a` 等を切ると APK サイズとビルド時間が半減）
     - **パッケージ名**: `com.alveria.tactics`
     - **画面の向き**: `Sensor Landscape`（`project.godot` 側で `window/handheld/orientation=4` に設定済み：左右どちらの横持ちでも自動回転）
     - **Immersive Mode（全画面表示）**: **ON**（ナビゲーションバー隠蔽）
     - **Edge to Edge / Cutout**: 必要に応じて ON（`stretch/aspect="expand"` 設定済みのため、S26 Ultra のワイド画面全体に黒帯なしで 3D 箱庭が広がる）
5. **テスト APK の書き出し＆実機インストール**
   - `プロジェクトのエクスポート...` → `alveria_tactics_prop_test.apk` を出力
   - まずは現在のメインシーン **`prop_inspection_lab.tscn`**（ランタン街灯＋宝箱 H3.0＋木製バリケード＋2D ドット絵キャラ＋`OmniLight3D`）が S26 Ultra 実機で **60 FPS・マット質感・黒潰れなし** で描画されることを目視確認する
   - 転送方法: USB ケーブル経由の `adb install -r`（USB デバッグ ON）、または Quick Share / Google Drive 経由で S26 Ultra に送って直接タップインストール

---

## 2. `project.godot` 側で適用済みのモバイル最適化設定

- `renderer/rendering_method="gl_compatibility"` / `renderer/rendering_method.mobile="gl_compatibility"`
- `window/size/viewport_width=1920`, `viewport_height=1080`
- `window/stretch/mode="canvas_items"`, `window/stretch/aspect="expand"`（S26 Ultra のワイド画面対応）
- `window/handheld/orientation=4`（Sensor Landscape：横画面固定）
- `textures/canvas_textures/default_texture_filter=0`（2D ドット絵のニアレスト補間）
- `textures/vram_compression/import_etc2_astc=true`（Android GPU 向け VRAM 圧縮有効化）

---

## 3. Codex フェーズ 1（バトル根幹エンジン）引き継ぎチェックリスト

フェーズ 1 開始時に **Codex 6.3 Astra Ultra** へ渡すためのディレクトリ構成・責務境界を `godot_project/` に用意済みです。

### フォルダ境界（`AGENTS.md` 準拠）
- **`godot_project/scripts/core/`**（**Codex 担当・3D/UI 依存ゼロの純粋ロジック**）
  - グリッド・地形・高低差（`+1` ダメ / `+10` 命中 / 弓射程 `+1`、低所 `-5` 命中）
  - A* 移動範囲・攻撃範囲・騎馬再移動（Canto：最大 2 マスかつ残移動力内）
  - 戦闘計算（FE3H 式攻速・追撃 `+4`・2RN・三すくみ・特効 `×3`・必殺 `×3`）
  - ハイブリッドブレイク（一般 Engage 式ブレイク／重装無効／ボス Octopath 式 3〜5 シールド＆`SHIELD BREAK!!` 1.5 倍）
  - 敵 AI スコアリング（勢力特徴・ボス奥義 1 ターン予告）
  - ターン巻き戻し（コマンド履歴スナップショット）
  - ヘッドレス自動テスト（`godot --headless` で検証可能）
- **`godot_project/data/`**（**100% データ駆動 JSON / `.tres`**）
  - `jobs.json`, `weapons.json`, `skills.json`, `combat_arts.json`, `units_ch01.json`, `map_ch01.json`
- **`godot_project/scripts/presentation/` & `godot_project/scenes/`**（**Antigravity 主導・VFX/シェーダー/箱庭描画**）
  - 3D ジオラマ盤面、Tripo 3D プロップ（自動マット補正適用）、`Sprite3D` キャラ描画（`ALPHA_CUT_DISCARD`）、固定斜めカメラ＆戦闘ズームイン、3 段階 VFX

### Codex に最初に渡すプロンプト雛形（テスト APK 確認後にそのまま使えます）
```text
D:\alveria-tactics の AGENTS.md・SPEC.md・PROGRESS.md を読み、Phase 1（第1章「黄昏の石橋と高台の砦」のコア SRPG バトル垂直スライス）を実装してください。
重要ルール:
1. 静的型付け GDScript のみ（C# 禁止）、レンダラーは gl_compatibility。
2. 純粋バトルロジックは godot_project/scripts/core/ に分離し、Node3D / UI / VFX への依存をゼロにする。
3. ジョブ・キャラ・武器・地形・第1章マップは godot_project/data/ の JSON で 100% データ駆動にする。
4. PC マウス＋Galaxy S26 Ultra 横画面タッチ両対応の「2段階確定操作（1タップ予測／2タップ実行）」、危険範囲表示、ターン巻き戻し、第1章 6 人初期部隊＋複数シールド持ち高台ボスまで動く状態にし、scripts/core/ のヘッドレス自動テストを通してください。
5. 既存の prop_inspection_lab.tscn と assets/props/*.glb（マット補正ルール）は壊さず、第1章盤面プロップ配置にも活用してください。
```

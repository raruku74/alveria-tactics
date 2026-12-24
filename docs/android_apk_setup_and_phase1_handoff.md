# Galaxy S26 Ultra 横画面テスト APK の準備と第1章の検収

初回セットアップ手順は `2026-12-21` 作成。検収例は `2026-12-24` 更新。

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

## 3. 第1章の検収を依頼する

第1章の戦闘は実装済みです。[3D 統合バトル](../godot_project/scenes/ch01_battle/README.md)は `res://scenes/ch01_battle/ch01_battle.tscn` を直接起動します。既定の APK は `project.godot` のメインシーンを開くため、起動したシーンを記録してください。プロップ検品画面から確認できるのは小物と描画です。

```text
目標　　　第1章で、横持ちの画面から誤操作なく攻撃を予測・確定できるか検証して。
成果物　　対象シーン、端末、解像度、設定、操作ごとの結果と問題が起きた画面。
検収基準　味方を選び、敵を1回タップすると予測だけが出る。戻ると元の状態に戻る。
　　　　　改めて予測を出し、同じ敵をもう一度タップすると、行動は1回だけ記録される。
　　　　　画面端のボタンが見切れず、危険範囲と時戻しもタッチで使える。
```

実機が使えない場合も、PC でマウスと模擬タッチを検証できます。実機の操作性と fps は未確認として残します。操作の回帰テストは [制作指針](../AGENTS.md)、別の依頼例は [依頼の書き方](task_prompts.md) にあります。

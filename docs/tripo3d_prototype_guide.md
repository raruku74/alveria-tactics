# Tripo 3D 試作記録（Phase 0 / 105 cr スプリント）

> ランタンとバリケードを初めて試作したときの記録です。新規制作には [現行の制作基準と検収条件](alveria_prop_master_list.md) の §3 を使います。以下の予算・面数・キャラクター寸法は試作当時のものです。

作成日: `2026-12-21`  
対象プロジェクト: **Alveria Tactics**（HD-2D タクティクス SRPG / Godot 4.8 `gl_compatibility`）

---

## 1. 今回の目的とクレジット計画

- **期限の近い 105 cr（期限: `2027-01-01`）** を使い、第1章「黄昏の石橋と高台砦」＆工兵ギミックで即戦力になる **最初の 2 モデル** を試作する。
- この 2 モデルの **ポリゴン密度・シルエットの太さ・塗りテイスト・Godot 4.8 での光沢感** を実機検証してから、**Pro 3,000 cr（期限: `2027-01-17`）** での 50〜60 点量産スプリントへ進む。

### 試作 2 モデル
1. **ランタン街灯**（`prop_lantern_post_01.glb`）
   - 第1章の石橋・砦の主役ライトプロップ。暖かいオレンジ光源（Godot 側で `OmniLight3D`＋光円錐を配置）と相性確認を行う。
2. **木製バリケード**（`prop_wooden_barricade_01.glb`）
   - 石橋の防衛線プロップ兼、特殊クラス「工兵（Engineer）」がマップ上に設置する障害物プロップの基準モデル。

---

## 2. Tripo 3D 共通設定（HD-2D ジオラマ向けローポリ基準）

Tripo 3D で生成〜エクスポートする際は、以下の設定を基本ルールとして統一します。

| 項目 | 推奨設定 | 理由（HD-2D / Godot 4.8 最適化） |
| :--- | :--- | :--- |
| **出力フォーマット** | **`.glb`**（glTF 2.0 Binary） | Godot 4.8 へそのままドラッグ＆ドロップで取り込め、テクスチャも同梱される |
| **ローポリ化 / Retopo** | **Smart Low-Poly ON**（目安 **1,500〜3,000 tris**） | クォータービュー固定カメラでは細かい凹凸より太めの輪郭が映え、GTX 960 / Galaxy S26 Ultra 両方で 60 FPS を余裕で維持できる |
| **メッシュ形状のコツ** | **Chunky / Stylized / Thick silhouette** | 針金のように細いパーツは遠景・ローポリ化で消えたりジャギーが出るため、柱や柵はやや太めに生成させる |
| **テクスチャテイスト** | **Hand-painted / Stylized painterly matte** | フォトリアルなノイズ質感は 48×48 ドット絵キャラと喧嘩する。水彩・手描き調のマット質感で統一する |
| **PBR / Roughness** | マット寄り（木・石は高 Roughness、金属もくすんだ鍛鉄） | `gl_compatibility` でのプラスチック的なテカリ（油光り）を防ぐ |
| **ピボット / 向き** | 底面中央接地（`Y = 0`）、直立（`+Y`）、正面（`+Z`） | Godot のグリッドタイルへスナップ配置しやすくする |
| **保存先** | `assets_raw/tripo_3d/` | Raw マスターを保管し、Godot 用最適化版を `godot_project/assets/props/` へ配置 |

> **スケール基準（仮ロック）**: `1 タイル = 1.0 m × 1.0 m` 想定（キャラ身長 ≈ `0.9〜1.0 m`）
> - ランタン街灯: 高さ約 `1.9〜2.2 m`（キャラの約 2 倍で視認性良好）
> - 木製バリケード: 幅 `0.95 m`（1 タイル幅に綺麗に収まる）× 高さ `0.75〜0.85 m`（胸〜腰の高さ）
> - ※ `.glb` の絶対サイズは Godot インポート時に一括調整できるため、**縦横比（プロポーション）** が合っていれば OK です。

---

## 3. 試作時のスタイル指定

下のモデル別プロンプトにはすでに必要なスタイルを含めています。共通句の追記は不要です。

- **スタイル共通句**:
  `stylized low-poly game prop for HD-2D tactical RPG diorama, Octopath Traveler and Triangle Strategy inspired medieval fantasy aesthetic, chunky readable silhouette, hand-painted matte painterly textures, warm weathered tones, clean simple geometry, isolated single object on plain background, no ground plane, no base, no text`

---

## 4. モデル別プロンプト（コピペ用）

Tripo 3D は英語プロンプトの方が形状・質感の制御精度が高いため、**英語プロンプトをそのまま入力**してください。

### モデル 1: ランタン街灯（`prop_lantern_post_01.glb`）

**メインプロンプト（まずはこれで生成）:**
```text
A medieval European stone-and-iron street lantern post with a sturdy mossy stone pedestal base, a thick dark wrought-iron pillar, a curved iron bracket arm, and a hexagonal hanging brass lantern with warm amber glowing glass panes. Stylized low-poly game prop for HD-2D tactical RPG diorama, chunky readable silhouette, hand-painted matte painterly textures, weathered dark iron and warm aged stone, clean simple geometry, isolated single upright object, no ground floor, no extra debris.
```

**狙いとチェックポイント:**
- 石の台座＋太めの鍛鉄柱＋吊り下げ式六角ランタンにすることで、斜め見下ろしカメラでも一目で「街灯」と分かるシルエットになる。
- ランタンのガラス部分が **暖色アンバー** で塗られていれば、Godot 側でそこに `OmniLight3D` を1個置くだけで一気に黄昏の石橋の雰囲気が出る。
- **リロール判断基準**: 支柱が細すぎて折れそう／ランタンが小さすぎて見えない／地面の大きな円盤ベースがくっついてしまった場合のみ再生成。

**予備プロンプト（もし上だと細すぎる・複雑すぎる場合）:**
```text
A chunky medieval stone bridge lantern post, short square carved stone column topped with a sturdy wrought-iron cage lantern glowing with warm orange amber glass. Stylized low-poly 3D game asset for HD-2D diorama, thick bold proportions, hand-painted matte stone and rusty iron texture, low polygon friendly, isolated single prop, no ground plane.
```
> 予備案は「橋の欄干柱タイプ」なので、石橋の欄干沿いに並べたときにさらにローポリ＆破損しにくい形状になります。好みでどちらかを選んでも OK です。

---

### モデル 2: 木製バリケード（`prop_wooden_barricade_01.glb`）

**メインプロンプト（まずはこれで生成）:**
```text
A sturdy medieval battlefield wooden barricade made of thick rough-hewn timber logs lashed together with hemp rope and reinforced with iron brackets, featuring angled sharpened wooden stakes facing forward in an X-frame defensive structure, wide rectangular silhouette fitting one square grid tile. Stylized low-poly game prop for HD-2D tactical RPG diorama, chunky readable silhouette, hand-painted matte painterly weathered wood and dark iron textures, clean simple geometry, isolated single prop, no ground base, no grass or dirt mound.
```

**狙いとチェックポイント:**
- 拒馬（X字フレーム＋斜め杭＋丸太横木＋麻縄・鉄金具）の構造は、**通行不可／防衛ライン／工兵の即席工作物** としてタクティクス画面で最高に分かりやすい。
- 地面の土盛りや草が付かないよう `no ground base, no grass or dirt mound` を明記（石橋の石畳にも砦の土の上にも違和感なく置くため）。
- **リロール判断基準**: 杭が多すぎてトゲトゲが細かすぎる／横幅が極端に細長すぎる／土台（茶色い地面プレート）が付いてしまった場合は再生成。

**予備プロンプト（よりシンプルな箱・板柵寄りにしたい場合）:**
```text
A compact medieval wooden fortification barricade built from heavy wooden planks, crossbeam braces, iron nails, and three thick sharpened wooden stakes projecting forward. Stylized low-poly game prop for HD-2D tactical RPG, chunky proportions, hand-painted matte aged timber texture, clean low-poly silhouette, isolated single object, no ground base.
```

---

## 5. ダウンロード後の保存・検品チェックリスト

生成が終わったら `.glb` を以下のファイル名で保存してください。

- `assets_raw/tripo_3d/prop_lantern_post_01.glb`
- `assets_raw/tripo_3d/prop_wooden_barricade_01.glb`

保存できたら、次の流れで Godot 4.8 上で検品します（ここまで終えれば 3,000 cr 量産へ安心して入れます）。

- [ ] **ファイルサイズ / ポリゴン数確認**: 目安 1,500〜3,000 tris（大きく超える場合は Tripo の Smart Low-Poly 再適用または Blender/ツールでデシメート）
- [ ] **Godot 4.8 (`gl_compatibility`) 配置テスト**: 照明下でのテカリ具合（Roughness 補正が必要か）を確認
- [ ] **1 タイル接地・プロポーション確認**: `48×48` ドット絵 `Sprite3D` の横に並べて違和感がないか確認
- [ ] **量産ルール確定**: 問題なければ、第1章〜大陸各勢力向けの **50〜60 点プロップチェックリスト** を作成して `2027-01-17` までに一括生成

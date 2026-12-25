# UI＆演出スイート（独立プロトタイプ・Claude 版）

バトル、拠点、会話、古地図の4画面を1つのシーンで切り替えて触れる、全章共通UIのひな形です。
`godot_project/scenes/ui_showcase_claude/` だけで完結し、コア規則・公式アセット・第1章競作の舞台は読み取り専用で使っています。

## 起動

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64.exe' --path godot_project res://scenes/ui_showcase_claude/ui_showcase_claude.tscn
```

## 操作

画面上端のタブ、または `1`〜`4` キーで画面を切り替えます。タブは `H` か矢印でたためます。

| 画面 | マウス・タッチ | キー |
| --- | --- | --- |
| バトル | 味方 → マス／敵 → 予測を見て「攻撃」。ドラッグで移動、ホイール／ピンチで拡大。「局面」で5つの見本 | Enter 決定、Esc 戻る、Tab 次の味方、Z／X 武器・戦技、C 危険範囲、R 時戻し、T 終了、N 次の局面 |
| 拠点 | 顔を選ぶ、◀▶で表情、左の柱で一覧を切替、「出撃」で第1ターンへ | 矢印 人物、Z／X 表情、Q／E 一覧、Enter 出撃の切替 |
| 会話 | 画面を押すと送る。ログ・オート・スキップ | Enter、L、A、S |
| 古地図 | 画面を押すと送る。スキップ・もう一度・出撃する | Enter、S、R |

## 本編へ組み込むとき

| 場所 | 役割 |
| --- | --- |
| `kit/` | 配色と描画部品 `ink.gd`、ボタン `tap.gd`、安全領域 `safe.gd`、立ち絵の読み込み `cast.gd` と表示 `bust.gd` |
| `screens/battle_forecast.gd` | 戦闘予測。`model_of()` がコアの予測結果を表示用の辞書へ直し、描画はその辞書だけを見る |
| `screens/battle_feet.gd` `battle_band.gd` | 足元表示、フェイズ帯 |
| `screens/battle.gd` | 競作の舞台に重ねる橋渡し。別の盤面へ移すときに書き換えるのはここだけ |
| `screens/base.gd` `talk.gd` `chart.gd` | 拠点、会話、古地図 |
| `data/showcase.json` | 見本の編成・台詞・進軍路・ナレーション |

守っている寸法（1080行の画面）：押せる範囲は 112 以上（S26 Ultra で約 48dp）、文字は 28 以上（約 12sp）。

## 見本データ（正式な設定ではない）

- 初期6人の能力値・武器・戦技は `data/` の実データ。スキル名と6人の装身具は見本。
- 残る26人は和名と兵種が台帳に未登録のため、名前は登録IDの英字、兵種・能力値・装備・スキルは見本（画面に「見本データ」と表示）。
- 会話文、地名、進軍路、ナレーションも見本。

## 検証

`--` の後ろに付けます。`--uicheck` は実際のマウス・タッチ入力で全画面を操作し、文字のはみ出し・重なり、押せる範囲も測ります。失敗があれば終了コード1です。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --path godot_project --resolution 1872x864 --disable-vsync res://scenes/ui_showcase_claude/ui_showcase_claude.tscn -- --uicheck --size=1872x864
```

`--uicheck=battle`／`base`／`talk` で分けて実行、`--uibench` で性能、`--uishots=<フォルダ>` で静止画、`--uifilm=<フォルダ>` で連番画像。

`tools/` は画像素材（紋様・図像・背景）を作ったスクリプトです。エディタの取り込み対象からは外してあります。

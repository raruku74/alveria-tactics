# ALVERIA-SOUND-R01 音・フォント素材パック（2026-12-25）

1. `INTEGRATION_GUIDE.md` 組み込み手順。最初に読む
2. `SOUND_CATALOG.md` 全枠の出どころ、ライセンス、差し替え候補のURL
3. `sound_manifest.json` 全枠の詳しい一覧（整形スクリプトが使う）
4. `CREDITS.md` ゲームを人に渡す時のクレジット文
5. `godot_project/assets/` ゲームにコピーする音とフォント
6. `raw/` 元素材（SEのみ）。`raw/manual/` は自分で足す音の置き場所
7. `tools/normalize_audio.py` 音量と形式をそろえるスクリプト
8. `samples/sound_manager.gd` 鳴らす処理の見本（未承認）
9. `licenses/` 元素材のライセンス文
10. `audition/` 試聴用MP3と番号つき一覧。変更分だけは `AUDITION_V3_DIFF.mp3`

ZIPは4つに分けてある。同じ場所に展開すると、1つのフォルダになる。

（v3 = 2026-12-25 の修正版。BGM 3曲の変更と1曲の追加、1曲の改名、SE 3枠の作り直し。同じ場所に上書きで展開し、手順書の「0. v2から差し替える時」を見る）

- `01_main_v3` 文書、スクリプト、効果音、効果音の元素材
- `02a_bgm_v3`、`02b_bgm_v3` BGM 11曲
- `03_fonts` フォント5書体

# Godot 4.8 への組み込み手順

調査番号: ALVERIA-SOUND-R01（2026-12-25、修正版 v3）　状態: B1、B2、B5、B6、B8、B9、B10の曲はラルクが採用。v3で変えた枠は試聴待ち。鳴らす処理とフォントの使い分けは提案。ゲーム本体は変更していない。

## 結論

4つのZIPを同じ場所に展開し、`godot_project/assets/` の中身を `D:\alveria-tactics\godot_project\assets\` に足せば、音とフォントが読み込まれる。鳴らす処理は、見本の `samples/sound_manager.gd` を使うか、今の作りに合わせて書く。

## 0. v2から差し替える時

1. `01_main_v3`、`02a_bgm_v3`、`02b_bgm_v3` を、前と同じ場所に上書きで展開する。フォントのZIPは変わっていない。
2. 次の古いファイルを消す（名前が変わったため）。パックとゲームの両方に残っている。
   - `assets/audio/bgm/bgm_talk_calm.ogg`
   - `assets/audio/bgm/bgm_talk_calm.ogg.import`（ゲーム側だけ）
3. `godot_project/assets/audio/` をゲーム側へ上書きでコピーする。`sound_table.json` も必ず一緒に入れる。戻り先の値が変わっている。
4. コードで `bgm_talk_calm` を呼んでいる所があれば、`bgm_talk_somber` か `bgm_talk_daily` に書き換える。

| 変わった枠 | 中身 |
|---|---|
| `bgm_boss` | 曲を Juggernaut（Scott Buckley）に差し替え |
| `bgm_camp` | 同じ曲。壮大な部分（元の曲の1:14〜3:12）を抜いた |
| `bgm_oldmap_narration` | 同じ曲。静かな出だし、中ほどの落ち着く部分、終わりを抜いた |
| `bgm_talk_somber` | `bgm_talk_calm` から名前だけ変更。音は同じ |
| `bgm_talk_daily` | 新しい枠。Harvest Festival（0 A.D.） |
| `se_hit_armor` | 5種類とも、剣と盾の衝突音に低い打撃音を重ねて作り直し |
| `se_ice_large` | 風の吹きすさぶ素材を外し、冷気、氷の砕ける音、低い衝撃で作り直し |
| `se_wind_large` | 同じ系統の素材を使っていたので作り直し（突風、風切り、低い衝撃） |

## 1. ファイルを置く

1. ZIPをすべて同じフォルダに展開する。どれも `ALVERIA-SOUND-R01/` の中に入る。
2. 先にゲーム側のバックアップかコミットを取る。
3. `ALVERIA-SOUND-R01/godot_project/assets/` の `audio` と `fonts` を、ゲーム側の `godot_project/assets/` にコピーする。同じ名前のフォルダがすでにある場合は、上書きになるファイルがないかを先に見る。
4. Godot を開く。取り込みは自動で始まる。

| 種類 | 置き場所 | 形式 |
|---|---|---|
| 戦闘SE | `assets/audio/se/battle/` | WAV 16bit 44.1kHz モノラル（レベルアップなどの短い曲はステレオ） |
| UI SE | `assets/audio/se/ui/` | 同上 |
| マップSE | `assets/audio/se/map/` | 同上 |
| BGM | `assets/audio/bgm/` | OGG Vorbis 44.1kHz ステレオ |
| 音の一覧 | `assets/audio/sound_table.json` | ゲームが読む小さい一覧 |
| フォント | `assets/fonts/` | TTF と OFL.txt |

Godot の公式文書は、短く繰り返す効果音にはWAV、曲にはOgg Vorbisを勧めている。WAVの取り込みは、4.8の初期設定（Quite OK Audio で圧縮、ループなし）のままでよい。

## 2. 鳴らす（見本・未承認）

1. `samples/sound_manager.gd` を `godot_project/` の好きな場所にコピーする。
2. プロジェクト設定の「グローバル」で自動読み込みに追加し、名前を `Sound` にする。
3. 呼び出す。

```gdscript
Sound.bgm("bgm_ch01_dusk_battle")   # 曲を切り替える。前の曲は0.8秒で消える
Sound.se("se_sword_slash")          # 効果音
Sound.se("se_break")
Sound.stop_bgm()
Sound.set_volume("SE", 0.7)         # BGM / SE / UI
```

見本がすること:

- バス `BGM`、`SE`、`UI` がなければ、起動時に作る。
- 複数ファイルの枠は、同じ音が続かないように選ぶ。`se_stat_up` だけは順番に鳴らし、音が上がっていく。
- 同じ音の重なりすぎを止める。同時に鳴る効果音は16個まで。
- BGMのループと戻り先は `sound_table.json` の値で決める。取り込み設定を1曲ずつ変えなくてよい。

足音は1歩ずつの短い音なので、歩く絵の足が着くコマで呼ぶ。騎馬は数歩ぶんがまとまった音なので、移動の始めに1回呼ぶ。

## 3. BGMのループ（修正版）

9曲は、途切れなくループするように作り直した。1周目は曲の頭から鳴り、ファイルの終わりまで行くと「戻り先」へ飛ぶ。終わりの1〜2秒で、戻り先の直前の音へ少しずつ入れ替えてあるので、無音は入らない。

**鳴らす側は `loop` と `loop_offset` の両方が要る。** 見本の `sound_manager.gd` は `sound_table.json` から自動で設定する。自分で設定する場合は、OGGの取り込み設定で Loop をオンにし、Loop Offset に次の値を入れる。

| 曲 | 戻り先（秒） | ファイルの長さ | 2周目からの1周 | v2から |
|---|---|---|---|---|
| `bgm_ch01_dusk_battle` | 36.288 | 169.7秒 | 133.4秒 | 同じ |
| `bgm_battle_tense` | 58.865 | 241.6秒 | 182.7秒 | 同じ |
| `bgm_boss` | 92.053 | 179.4秒 | 87.4秒 | 差し替え |
| `bgm_camp` | 4.699 | 80.7秒 | 76.0秒 | つなぎ直し |
| `bgm_talk_somber` | 78.520 | 190.7秒 | 112.2秒 | 名前だけ |
| `bgm_council` | 97.181 | 206.0秒 | 108.9秒 | 同じ |
| `bgm_oldmap_narration` | 31.410 | 86.6秒 | 55.2秒 | つなぎ直し |
| `bgm_sortie_prep` | 53.966 | 136.1秒 | 82.2秒 | 同じ |
| `bgm_talk_daily` | 95.157 | 179.2秒 | 84.0秒 | 追加 |

- つなぎ目は、曲の中の似た所どうしを、響き、拍、音量で比べて選んだ。そのため、曲の終わりの部分は使わない。特に第1章の戦場曲は、終わりの約76秒が鳴らなくなった。
- `bgm_camp` と `bgm_oldmap_narration` は、曲の途中も1か所つないである。1周が約76秒と約55秒に短くなったので、長く流すと繰り返しに気づきやすい。
- `bgm_boss` は、出だしの約30秒が静かで、だんだん重くなる。2周目からは重い部分だけが鳴る。最初から重く始めたい時は、`loop_points` に `"play_from_s": 30` を足して作り直す。
- `bgm_victory` と `bgm_gameover` はループなし。前後の無音だけを切った。

つなぎ目を変えたい時は、`sound_manifest.json` の `loop_points`（元の曲での秒数）を書き換えて作り直す。`play_from_s` は鳴らし始め、`cuts` は途中で抜く所。元の曲は `SOUND_CATALOG.md` のURLにある。

## 4. 音を差し替える

1. `SOUND_CATALOG.md` の「差し替え候補」のページから、自分でダウンロードする。
2. `raw/manual/<id>.mp3` という名前で置く。例: `raw/manual/bgm_boss.mp3`。1つの枠に複数入れる時は `<id>_1.mp3`、`<id>_2.mp3`。wav、ogg、flac、m4a も使える。
3. パックのフォルダで実行する。

```powershell
python -m pip install numpy imageio-ffmpeg   # 最初の1回だけ。ffmpeg があれば numpy だけでよい
python tools/normalize_audio.py --only bgm_boss
```

4. `godot_project/assets/audio/` の該当ファイルと `sound_table.json` を、ゲーム側へコピーし直す。

ほかの使い方:

- `python tools/normalize_audio.py` 全部を作り直す。元素材がない枠はとばし、今あるファイルを残す。BGMの元ファイルはZIPに入れていないので、BGMはとばされる。
- `python tools/normalize_audio.py --check` 今あるファイルの音量だけを測る。
- `python tools/make_audition.py` 試聴用MP3と一覧を作り直す。
- 全体の音量を変えたい時は、`sound_manifest.json` の `loudness_targets` の `lufs` を変えて作り直す。

BGMを差し替えると、つなぎ目の加工は使われず、曲の頭に戻るループになる。ループ用に作られた曲（PeriTuneのループ版など）を選ぶとよい。

元に戻す時は、`raw/manual/` からそのファイルを外して作り直す。BGMだけは、ZIPの中のOGGを入れ直す。

## 5. 音量のそろえ方

| 種類 | 目標 | 測り方 |
|---|---|---|
| 通常の攻撃、下級魔法 | -17 LUFS | いちばん大きい0.4秒 |
| 上級魔法、必殺、BREAK | -14 LUFS | 同上 |
| SHIELD BREAK | -12 LUFS | 同上 |
| 杖、空振り | -19 LUFS | 同上 |
| UI / カーソル | -23 / -29 LUFS | 同上 |
| 足音 | -27 LUFS | 同上 |
| レベルアップなどの短い曲 | -16 LUFS | 同上 |
| BGM | -20 LUFS | 曲全体 |
| 勝利、ゲームオーバー | -17 LUFS | 曲全体 |

SEは、先頭の -40 dB より静かな部分が10ミリ秒以上ある時に、3ミリ秒だけ残して切る。元から音が割れていた3つの素材は、つぶれた山を描き直してから使う。

ピークの上限は、SEが -1.0 dB、BGMが -1.5 dB。目標の値は私の提案で、実機で聴いて決めるもの。

## 6. フォント

- 使う `.ttf` を、UIテーマかラベルのフォントに指定する。
- 足りない字に備えて、フォントの取り込み設定の「Fallbacks」に `BIZUDPGothic-Regular.ttf` を入れる。
- 日本語フォントは1つ2〜9MBある。使わない書体はコピーしない方が、アプリが小さくなる。

## 7. 試したこと、試していないこと

試したこと（Linux版の公式 Godot 4.8 stable、画面なし）:

- 音108個とフォント7個の取り込みと読み込み。失敗は0。
- 見本から、効果音69枠とBGM11枠の再生開始。1回だけの曲が止まること。
- 9曲のループの折り返し。Godotが鳴らした音を録音し、ファイルの終わりと戻り先が1標本のずれもなくつながることを確かめた。
- 書き出したPCKの中でも、一覧と音を読めること（v2で確認。v3では未実施）。
- 整形スクリプト。108個を変換して失敗0。音割れ（上限への張り付き）は0個。差し替え、壊れたファイル、元素材がない場合の動きも確認した。

試していないこと:

- v3で変えた枠の耳での確認、Galaxy S26 Ultra のスピーカーでの聞こえ方、Android版の書き出し。
- WindowsのPCでの整形スクリプトの実行。
- `D:\alveria-tactics` の本体への組み込み。

## 8. ラルクが決めること

1. `audition/AUDITION_V3_DIFF.mp3` を聴いて、さらに直す番号はどれか。
2. 見本の `sound_manager.gd` を使うか、今の作りに合わせて書くか。
3. 使うフォント。


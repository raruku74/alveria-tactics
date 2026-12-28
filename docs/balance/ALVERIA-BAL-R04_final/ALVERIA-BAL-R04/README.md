# ALVERIA-BAL-R04 最終版（2026-12-25）

まず `BALANCE_AUDIT.md` を読んでください。結論は1章、取り込み方と「入れてはいけない値」は2章です。承認の状態は、レポートの先頭と11章にまとめました（2026-12-25のラルクの決定）。

| ファイル | 中身 |
| --- | --- |
| `enemy_scaling_master.json` | 25章の想定表、敵の型ごとのLv1〜40の能力、装備帯、兵種と型の対応 |
| `boss_templates_master.json` | 小ボス3・章ボス5・大ボス5の型、レベルごとの能力、盾の規則、護衛 |
| `factions_monsters_master.json` | 10勢力＋所属なしの戦い方、小隊、AI、魔物6系統 |
| `BALANCE_AUDIT.md` | 監査レポート |
| `CRITERIA.md` | 試算の前に決めた合格基準 |
| `charts/` | 比較グラフ7枚 |
| `verify_r04.py` | 検証。`python3 verify_r04.py`（約1分）、`--full`、`--check` |
| `experiments.py`・`charts.py` | 比較・感度の試算、グラフの描き直し |
| `enemy_core.py`・`boss_core.py`・`r04_model.py`・`checks.py` | 計算の部品 |
| `src/` | 3つのJSONの元データと、作り直すスクリプト（`python3 src/build_json.py`） |
| `r03/` | 計算に使うBAL-R03のファイルの写し。`weapons_items_master.json` は、承認の状態の書き込みだけを直した版（装備の数値は変更なし） |
| `results/` | レポートの数字のもと |

必要なもの：Python 3.10以上とnumpy。グラフを描き直す時だけmatplotlibと日本語フォントも使います。

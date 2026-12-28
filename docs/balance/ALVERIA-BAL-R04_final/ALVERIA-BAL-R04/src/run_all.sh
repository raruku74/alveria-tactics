#!/bin/sh
# JSON → 検証 → 比較 → グラフ → レポート → ZIP を全部作り直す（4コアで約20分）
set -e
cd "$(dirname "$0")/.."
python3 src/build_json.py
python3 verify_r04.py --check
python3 verify_r04.py --full --drift 0.95,1.0,1.05 --out results/verify_full.json > results/verify_full.txt
python3 experiments.py
python3 charts.py
python3 src/build_report.py
python3 src/make_zip.py

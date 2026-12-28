#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""試聴用MP3と番号つき一覧を audition/ に作る。normalize_audio.py の後に実行する。

  python tools/make_audition.py [--ffmpeg 場所]
BGM: 雰囲気のわかる10秒 + ゲームと同じ折り返しの6秒（前4秒、後2秒）。ループしない曲は全体。
"""
import argparse, json, subprocess, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import normalize_audio as n

SE = ["se_sword_slash", "se_spear_thrust", "se_axe_heavy", "se_bow_shoot", "se_hit_armor", "se_fire_large", "se_ice_large",
      "se_thunder_large", "se_staff_heal", "se_critical_flash", "se_break", "se_shield_break", "se_level_up",
      "ui_cursor_move", "ui_confirm", "ui_time_rewind"]
SR = n.SR


def pick(x, end):
    """10秒ごとの音量が上から2割あたりで、曲の平均的な響きに近い所"""
    hop, w = SR // 2, 10 * SR
    k = n.k_weight(x)[: len(x)]
    fr = np.fft.rfftfreq(8192, 1 / SR); edges = [60, 200, 500, 1200, 3000, 8000]
    m = x.mean(axis=1); e, b = [], []
    for s in range(0, end - w, hop):
        e.append(n.to_lufs((k[s:s + w] ** 2).sum(axis=1).mean()))
        S = np.mean([np.abs(np.fft.rfft(m[s + j:s + j + 8192] * np.hanning(8192))) ** 2 for j in range(0, w - 8192, w // 8)], axis=0)
        b.append([10 * np.log10(S[(fr >= p) & (fr < q)].sum() + 1e-9) for p, q in zip(edges, edges[1:])])
    e, b = np.array(e), np.array(b); b = b - b.mean(axis=1, keepdims=True)
    return int(np.argmin(np.abs(e - np.percentile(e, 80)) + 0.3 * np.abs(b - np.median(b, axis=0)).mean(axis=1))) * hop


def clock(s):
    return f"{int(s // 60)}:{s % 60:04.1f}"


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--ffmpeg"); a = ap.parse_args()
    ff, root = n.find_ffmpeg(a.ffmpeg), Path(__file__).resolve().parent.parent
    man = json.loads((root / "sound_manifest.json").read_text(encoding="utf-8"))["entries"]
    out = root / "audition"; out.mkdir(exist_ok=True)
    gap = lambda s: np.zeros((int(s * SR), 2))
    def mp3(name, parts):
        r = subprocess.run([ff, "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-", "-c:a", "libmp3lame",
                            "-b:a", "128k", str(out / name)], input=np.concatenate(parts).astype("<f4").tobytes(), capture_output=True)
        if r.returncode: sys.exit(r.stderr.decode(errors="replace"))
    T = ["# 試聴リスト", "", "## BGM_AUDITION_ALL.mp3", "", "| 番号 | 開始 | つなぎ目 | 場面 | 曲名 / 作者 | id |", "|---|---|---|---|---|---|"]
    parts, t = [gap(0.3)], 0.3
    for i, e in enumerate([e for e in man if e["category"] == "bgm"], 1):
        x = n.decode(ff, root / e["files"][0]); seam = "なし（1回だけ鳴る曲。全体を収録）"; at = t
        if e["loop"]:
            o = int(e["loop_offset"] * SR); s = pick(x, len(x))
            p = [n.fade(x[s:s + 10 * SR], 150, 300), gap(0.4), n.fade(np.concatenate([x[-4 * SR:], x[o:o + 2 * SR]]), 150, 300)]
            c = e.get("loop_points", {}).get("crossfade_s", 0) if e["active_source"] == "recipe" else 0
            seam = f"{clock(t + 14.4 - c)}〜{clock(t + 14.4)}" if c else clock(t + 14.4)
        else:
            p = [x]
        p.append(gap(1.2)); parts += p; t += sum(map(len, p)) / SR
        T.append(f"| B{i} | {clock(at)} | {seam} | {e['name_ja']} | {e.get('track_title', '差し替え曲')} / {e['sources'][0]['author']} | `{e['id']}` |")
    mp3("BGM_AUDITION_ALL.mp3", parts)
    T += ["", "各曲は「雰囲気の10秒、0.4秒の無音、つなぎ目の6秒」の順。つなぎ目の時刻は、曲の後半から戻り先へ音が入れ替わる間。ゲームで鳴る時と同じ並びをそのまま入れた。", "",
          "## SE_KEY_AUDITION.mp3", "", "| 番号 | 開始 | 音 | id |", "|---|---|---|---|"]
    parts, t, by = [gap(0.3)], 0.3, {e["id"]: e for e in man}
    for i, k in enumerate(SE, 1):
        x = n.decode(ff, root / by[k]["files"][0])
        T.append(f"| S{i} | {clock(t)} | {by[k]['name_ja']} | `{k}` |")
        parts += [x, gap(0.8)]; t += len(x) / SR + 0.8
    mp3("SE_KEY_AUDITION.mp3", parts)
    T += ["", "音量の比は、ゲームに入れるファイルのまま。", ""]
    (out / "AUDITION_LIST.md").write_text("\n".join(T), encoding="utf-8")
    print("\n".join(T))


if __name__ == "__main__":
    main()

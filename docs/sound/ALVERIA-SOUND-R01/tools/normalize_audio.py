#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Alveria Tactics 音声整形スクリプト

sound_manifest.json の recipe に従って raw/ の素材を読み、
重ね合わせ → 前後の無音カット → 音量そろえ → Godot 向け WAV / OGG 書き出し を行う。

必要なもの: Python 3.10 以上、NumPy、ffmpeg（PATH に置くか --ffmpeg で指定）

使い方（パックのフォルダで実行）:
  python tools/normalize_audio.py                       全部つくり直す
  python tools/normalize_audio.py --only se_break       1つだけ
  python tools/normalize_audio.py --check               書き出さず、今あるファイルを測るだけ

差し替え: raw/manual/<id>.mp3（wav / ogg / flac / m4a も可）を置くと、
recipe の代わりにそのファイルを使う。複数あるときは <id>_1.mp3, <id>_2.mp3 …
BGM を差し替えた時は loop_points を使わず、曲の頭に戻るループになる（ループ用に作られた曲を選ぶとよい）。
"""
import argparse, json, os, re, shutil, subprocess, sys, tempfile, wave
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np

SR = 44100
EXTS = (".wav", ".ogg", ".mp3", ".flac", ".m4a")


# ---------- 入出力 ----------
def find_ffmpeg(arg):
    if arg:
        return arg
    exe = shutil.which("ffmpeg")
    if exe:
        return exe
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except ImportError:
        sys.exit("ffmpeg が見つかりません。PATH に入れるか --ffmpeg で場所を指定してください。")


def decode(ff, path):
    """任意の音声 → float64 (n, 2) / 44.1kHz。モノラルは左右に同じ音を入れる"""
    r = subprocess.run([ff, "-v", "error", "-nostdin", "-i", str(path), "-map", "0:a:0", "-ar", str(SR),
                        "-c:a", "pcm_f32le", "-bitexact", "-f", "wav", "-"], capture_output=True)
    d = r.stdout
    if r.returncode or len(d) < 44:
        raise RuntimeError(f"読み込み失敗 {path}: {r.stderr.decode(errors='replace')[:200]}")
    fm = d.index(b"fmt "); ch = int.from_bytes(d[fm + 10:fm + 12], "little")
    s = d.index(b"data") + 8; n = (len(d) - s) // (4 * ch)
    x = np.frombuffer(d, "<f4", n * ch, s).reshape(-1, ch).astype(np.float64)
    if not n:
        raise RuntimeError(f"音が入っていない {path}")
    return np.repeat(x, 2, axis=1) if ch == 1 else x[:, :2]


def write_wav(path, x):
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(x.shape[1]); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def write_ogg(ff, path, x, quality):
    r = subprocess.run([ff, "-v", "error", "-y", "-f", "f32le", "-ac", str(x.shape[1]), "-ar", str(SR),
                        "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(quality), str(path)],
                       input=x.astype("<f4").tobytes(), capture_output=True)
    if r.returncode:
        raise RuntimeError(f"OGG 書き出し失敗 {path}: {r.stderr.decode(errors='replace')[:200]}")


# ---------- 測定 (ITU-R BS.1770) ----------
def k_weight(x):
    """K特性。双二次フィルタ2段の周波数応答を FFT で掛ける（SciPy 不要）"""
    def shelf():
        f0, G, Q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
        K = np.tan(np.pi * f0 / SR); Vh = 10 ** (G / 20); Vb = Vh ** 0.4996667741545416
        a0 = 1 + K / Q + K * K
        return [(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0], \
               [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    def hipass():
        f0, Q = 38.13547087602444, 0.5003270373238773
        K = np.tan(np.pi * f0 / SR); a0 = 1 + K / Q + K * K
        return [1, -2, 1], [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    n = len(x) + SR // 2                       # 余韻ぶんの余白
    nfft = 1 << (n - 1).bit_length()
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(nfft))
    H = np.ones_like(z)
    for b, a in (shelf(), hipass()):
        H *= (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)
    return np.fft.irfft(np.fft.rfft(x, nfft, axis=0) * H[:, None], nfft, axis=0)[:n]


def block_power(x):
    """400ms・75%重なりのブロックごとの電力。0.4秒より短い音は無音を足して測る"""
    y = k_weight(x)[: max(len(x), int(0.4 * SR))]
    if len(y) < int(0.4 * SR):
        y = np.pad(y, ((0, int(0.4 * SR) - len(y)), (0, 0)))
    c = np.concatenate([[0.0], np.cumsum(np.sum(y * y, axis=1))])
    win, hop = int(0.4 * SR), int(0.1 * SR)
    s = np.arange(0, len(y) - win + 1, hop)
    return (c[s + win] - c[s]) / win


def to_lufs(p):
    return -0.691 + 10 * np.log10(max(p, 1e-12))


def integrated_lufs(x):
    p = block_power(x)
    g = p[-0.691 + 10 * np.log10(p + 1e-12) > -70]
    if not len(g):
        return -120.0
    g2 = g[10 * np.log10(g) > 10 * np.log10(g.mean()) - 10]
    return to_lufs(g2.mean())


def momentary_max_lufs(x):
    """いちばん大きい400ms。短いSEは統合ラウドネスが当てにならないのでこちらを使う"""
    return to_lufs(block_power(x).max())


def true_peak_db(x):
    """4倍オーバーサンプリングの真のピーク（約1.5秒ずつ処理）"""
    m, step, pad = 0.0, 65536, 256
    for i in range(0, len(x), step):
        s = x[max(0, i - pad): i + step + pad]
        n = len(s)
        X = np.fft.rfft(s, axis=0)
        m = max(m, np.abs(np.fft.irfft(X, n * 4, axis=0) * 4).max(), np.abs(s).max())
    return 20 * np.log10(max(m, 1e-9))


def measure(x, kind):
    # モノラルは左右両方から鳴るので、2ch ぶんとして測る（ffmpeg ebur128 の dualmono=true と同じ）
    ch = x if x.shape[1] == 2 else np.repeat(x, 2, axis=1)
    v = integrated_lufs(ch) if kind == "integrated" else momentary_max_lufs(ch)
    return {"lufs": round(float(v), 2), "true_peak_db": round(float(true_peak_db(x)), 2),
            "duration_s": round(len(x) / SR, 3), "channels": x.shape[1]}


# ---------- 加工 ----------
def trim_silence(x, thresh_db, head_ms=2, tail_ms=30):
    e = np.abs(x).max(axis=1)
    idx = np.where(e > e.max() * 10 ** (thresh_db / 20))[0]
    a = max(0, idx[0] - int(head_ms * SR / 1000)); b = min(len(x), idx[-1] + int(tail_ms * SR / 1000))
    return x[a:b]


def fade(x, in_ms, out_ms):
    x = x.copy()
    i, o = min(int(in_ms * SR / 1000), len(x) // 4), min(int(out_ms * SR / 1000), len(x) // 2)
    if i: x[:i] *= np.linspace(0, 1, i)[:, None]
    if o: x[-o:] *= np.linspace(1, 0, o)[:, None]
    return x


def declip(x):
    """元素材で上限に張り付いた山（3標本以上）を、前後の傾きから3次曲線で描き直す"""
    y, p = x.copy(), np.abs(x).max()
    for c in range(x.shape[1]):
        f = np.concatenate([[0], (np.abs(x[:, c]) >= p * 0.9995).astype(int), [0]])
        d = np.flatnonzero(np.diff(f))
        for a, b in zip(d[::2] - 1, d[1::2]):       # a, b は張り付きの直前と直後
            n = b - a
            if n < 4 or a < 2 or b + 2 >= len(x): continue
            u = np.arange(1, n) / n
            y0, y1, s0, s1 = x[a, c], x[b, c], (x[a, c] - x[a - 1, c]) * n, (x[b + 1, c] - x[b, c]) * n
            z = (2*u**3 - 3*u**2 + 1) * y0 + (u**3 - 2*u**2 + u) * s0 + (3*u**2 - 2*u**3) * y1 + (u**3 - u**2) * s1
            s = np.sign(x[a + 1, c]); y[a + 1:b, c] = s * np.clip(s * z, p, p * 1.6)
    return y


def soft_clip(x, ceil):
    """上限の 70% を越えた部分だけ滑らかに抑える"""
    a = np.abs(x) / ceil
    y = np.where(a > 0.7, 0.7 + 0.3 * np.tanh((a - 0.7) / 0.3), a)
    return np.sign(x) * y * ceil


def build_layers(ff, layers, raw):
    parts = []
    for l in layers:
        x = decode(ff, raw / l["raw"])
        if l.get("declip"):
            x = declip(x)
        a = int(l.get("trim_start_s", 0) * SR); b = int(l["trim_end_s"] * SR) if "trim_end_s" in l else len(x)
        x = x[a:b]
        if len(layers) > 1:                         # 重ねる素材は先にピークをそろえ、gain_db を比率にする
            x = x / max(np.abs(x).max(), 1e-9) * 0.5
        if l.get("speed", 1.0) != 1.0:
            t = np.arange(0, len(x) - 1, l["speed"])
            x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in range(2)], 1)
        if l.get("reverse"):
            x = x[::-1]
        if "trim_end_s" in l or "trim_start_s" in l:
            x = fade(x, 3, 60)
        # 重ねる時の gain_db は比率。1枚だけの時は後の音量そろえで打ち消されるので影響しない
        parts.append((int(l.get("at_ms", 0) * SR / 1000), x * 10 ** (l.get("gain_db", 0) / 20)))
    n = max(o + len(x) for o, x in parts)
    out = np.zeros((n, 2))
    for o, x in parts:
        out[o:o + len(x)] += x
    return out


def first_loud(x, db, win_ms):
    """短い区間の音量が db (dBFS) を越える最初の位置。越えなければ 0"""
    w = max(1, int(win_ms * SR / 1000))
    c = np.concatenate([[0.0], np.cumsum((x ** 2).mean(axis=1))])
    hit = np.where((c[w:] - c[:-w]) / w > 10 ** (db / 10))[0]
    return int(hit[0]) if len(hit) else 0


def cut_head(x, db, min_ms, keep_ms=3):
    """SE の先頭で db (dBFS) を越えない部分が min_ms 以上あれば、keep_ms だけ残して切る"""
    idx = np.where(np.abs(x).max(axis=1) > 10 ** (db / 20))[0]
    if not len(idx) or idx[0] < min_ms * SR / 1000:
        return x, 0.0
    a = idx[0] - int(keep_ms * SR / 1000)
    return fade(x[a:], keep_ms, 0), a / SR * 1000


def make_loop(x, lp):
    """end_s の前後で start_s の前後の音へ乗り換える。
    ファイルの終わり = 乗り換え終わり、戻り先 = start_s 側の同じ位置なので、波形がそのまま続く。"""
    pos = lambda sec: round(sec * SR)
    if "play_from_s" in lp or "cuts" in lp:
        # 使わない所を抜く。cuts は「from_s まで来たら to_s へ乗り換える」の並び（すべて元の曲の秒数）
        p0, y, at = pos(lp.get("play_from_s", 0)), None, []
        for c in lp.get("cuts", []) + [None]:
            k = round(c["crossfade_s"] * SR / 2) if c else 0
            seg = x[p0: pos(c["from_s"]) + k] if c else x[p0:]
            if y is None:
                y = seg; at.append((p0, 0))
            else:
                u = np.linspace(0, 1, w, endpoint=False)[:, None]
                y[-w:] = y[-w:] * np.cos(u * np.pi / 2) + seg[:w] * np.sin(u * np.pi / 2)
                at.append((p0, len(y) - w)); y = np.concatenate([y, seg[w:]])
            if c:
                p0, w = pos(c["to_s"]) - k, 2 * k
        x = fade(y, 30, 0)
        s = at[0][1] + pos(lp["start_s"]) - at[0][0]       # 戻り先は最初の区間の中に置く
        e = at[-1][1] + pos(lp["end_s"]) - at[-1][0]
    else:
        s, e = pos(lp["start_s"]), pos(lp["end_s"])
    h = round(lp["crossfade_s"] * SR / 2)
    if s - h < 0 or e + h > len(x):
        raise RuntimeError("loop_points が曲の範囲を越えている")
    u = np.linspace(0, 1, 2 * h, endpoint=False)[:, None]
    # 波形が一致する所は足して1、違う所は電力を足して1になる曲線
    a, b = (1 - u, u) if lp.get("curve") == "linear" else (np.cos(u * np.pi / 2), np.sin(u * np.pi / 2))
    return np.concatenate([x[:e - h], x[e - h:e + h] * a + x[s - h:s + h] * b]), s + h


def manual_files(raw, eid):
    d = raw / "manual"
    if not d.is_dir():
        return []
    pat = re.compile(re.escape(eid) + r"(_\d+)?$")
    return sorted(p for p in d.iterdir() if p.suffix.lower() in EXTS and pat.fullmatch(p.stem))


def process(ff, entry, i, layers, manual, raw, root, targets, man_head):
    t = targets[entry["level"]]
    x = decode(ff, manual) if manual else build_layers(ff, layers, raw)
    if entry["channels"] == 1:
        x = x.mean(axis=1, keepdims=True)
    before = measure(x, t["measure"])
    bgm, loop_at, head_ms = entry["category"] == "bgm", 0, 0.0
    lp = None if manual else entry.get("loop_points")
    if lp:
        x, loop_at = make_loop(x, lp)
    if bgm:                                         # 音量をそろえた後の大きさで無音を決める
        g0 = t["lufs"] - measure(x, t["measure"])["lufs"]
        a = first_loud(x, t["head_db"] - g0, 50)
        b = len(x) if lp else len(x) - first_loud(x[::-1], t["tail_db"] - g0, 50)
        head_ms = a / SR * 1000
        x = fade(x[a:b], 20 if a else 0, 0 if lp else t["fade_out_ms"]); loop_at -= a if lp else 0
    else:
        x = trim_silence(x, t["trim_db"], tail_ms=t["tail_ms"])
        x = fade(x, 1, t["fade_out_ms"])
    now = measure(x, t["measure"])
    room, soft = t["true_peak_db"] - now["true_peak_db"], t.get("soft_clip_db", 0)
    gain = min(t["lufs"] - now["lufs"], room + soft)
    limited = t["lufs"] - now["lufs"] > gain + 0.05
    x = x * 10 ** (gain / 20)
    if soft and gain > room - 2:                    # 瞬間的に飛び出た山だけを抑える
        x = soft_clip(x, 10 ** ((t["true_peak_db"] - 0.2) / 20))
        over = true_peak_db(x) - t["true_peak_db"]
        if over > 0:                                # 標本のすき間で越えた分は全体を下げる
            x = x * 10 ** (-over / 20); gain -= over
    if not bgm:
        x, head_ms = cut_head(x, man_head["db"], man_head["min_ms"])
    f = entry["files"][i] if i < len(entry["files"]) else re.sub(r"(_\d+)?(\.\w+)$", rf"_{i+1}\2", entry["files"][0])
    dst = root / f; dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.suffix == ".ogg":
        write_ogg(ff, dst, x, t.get("ogg_quality", 5))
        for _ in range(3):                          # 圧縮で真のピークが上限を越えたら下げて書き直す
            over = true_peak_db(decode(ff, dst)) - t["true_peak_db"]
            if over <= 0.1: break
            x = x * 10 ** (-(over + 0.05) / 20); gain -= over + 0.05; limited = True
            write_ogg(ff, dst, x, t.get("ogg_quality", 5))
    else:
        write_wav(dst, x)
    y = decode(ff, dst)
    if entry["channels"] == 1:
        y = y[:, :1]
    after = measure(y, t["measure"])
    return f, {"file": f, "before": before, "after": after, "gain_db": round(float(gain), 2),
               "target_lufs": t["lufs"], "peak_limited": bool(limited), "head_cut_ms": round(head_ms, 1),
               "loop_offset_s": round((loop_at + 0.25) / SR, 7) if loop_at else 0.0, "source": "manual" if manual else "recipe"}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    here = Path(__file__).resolve().parent.parent
    ap.add_argument("--root", type=Path, default=here, help="パックのフォルダ")
    ap.add_argument("--only", nargs="*", help="処理する id")
    ap.add_argument("--ffmpeg")
    ap.add_argument("--jobs", type=int, default=min(4, os.cpu_count() or 1))
    ap.add_argument("--check", action="store_true", help="今あるファイルを測るだけ")
    a = ap.parse_args()
    ff = find_ffmpeg(a.ffmpeg)
    mf = a.root / "sound_manifest.json"
    man = json.loads(mf.read_text(encoding="utf-8"))
    targets, raw = man["loudness_targets"], a.root / "raw"
    ents = [e for e in man["entries"] if not a.only or e["id"] in a.only]
    if a.only and len(ents) != len(set(a.only)):
        sys.exit("見つからない id: " + ", ".join(set(a.only) - {e["id"] for e in ents}))

    if a.check:
        def chk(job):
            e, f = job; p = a.root / f
            if not p.exists(): return f"NG  {f}  ファイルがない", False
            x = decode(ff, p); x = x[:, :1] if e["channels"] == 1 else x
            m = measure(x, targets[e["level"]]["measure"]); ok = m["true_peak_db"] <= targets[e["level"]]["true_peak_db"] + 0.3
            return f"{'OK' if ok else 'NG'}  {f}  {m['lufs']:.1f} LUFS  {m['true_peak_db']:.1f} dBTP  {m['duration_s']:.2f}s", ok
        with ThreadPoolExecutor(a.jobs) as ex:
            res = list(ex.map(chk, [(e, f) for e in ents for f in e["files"]]))
        print("\n".join(r[0] for r in res)); bad = sum(not r[1] for r in res)
        print(f"{len(res)} ファイル、問題 {bad}"); sys.exit(1 if bad else 0)

    jobs, skipped = [], 0
    for e in ents:
        m = manual_files(raw, e["id"])
        lack = [l["raw"] for v in e["recipe"] for l in v if not (raw / l["raw"]).exists()]
        if not m and lack:                          # 元素材を別に置いている時は、今あるファイルを残す
            print(f"とばす {e['id']}: 元素材がない {lack[0]}"); skipped += 1
            continue
        jobs += [(e, i, None, p) for i, p in enumerate(m)] if m else [(e, i, v, None) for i, v in enumerate(e["recipe"])]
    def run(j):
        e, i, v, p = j
        try:
            return e, process(ff, e, i, v, p, raw, a.root, targets, man["se_head_silence"]), None
        except Exception as ex:
            return e, None, f"{e['id']}[{i+1}]: {ex}"
    with ThreadPoolExecutor(a.jobs) as ex:
        res = list(ex.map(run, jobs))
    errs, got = [], {}
    for e, r, err in res:
        if err: errs.append(err); continue
        got.setdefault(e["id"], []).append(r[1])
        b, c = r[1]["before"], r[1]["after"]
        print(f"{r[0]}  {b['lufs']:.1f} -> {c['lufs']:.1f} LUFS  peak {b['true_peak_db']:.1f} -> {c['true_peak_db']:.1f}  "
              f"{c['duration_s']:.2f}s{'  (ピーク上限で止めた)' if r[1]['peak_limited'] else ''}")
    for e in man["entries"]:
        if e["id"] in got and not any(x.startswith(e["id"] + "[") for x in errs):
            e["files"] = [m["file"] for m in got[e["id"]]]
            e["measured"] = got[e["id"]]
            if e["loop"]:
                e["loop_offset"] = got[e["id"]][0]["loop_offset_s"]
            e["active_source"] = got[e["id"]][0]["source"]
    fd, tmp = tempfile.mkstemp(dir=a.root, suffix=".json"); os.close(fd)
    txt = json.dumps(man, ensure_ascii=False, indent=2)
    Path(tmp).write_text(txt + "\n", encoding="utf-8"); os.replace(tmp, mf)
    rt = a.root / man["runtime_manifest"]           # ゲームが読む小さい版
    rt.parent.mkdir(parents=True, exist_ok=True)
    slim = {e["id"]: {"files": ["res://" + f.split("godot_project/", 1)[1] for f in e["files"]], "bus": e["bus"],
                      "loop": e["loop"], "loop_offset": e.get("loop_offset", 0.0), **e["playback"]} for e in man["entries"]}
    rt.write_text(json.dumps(slim, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"完了 {sum(map(len, got.values()))} ファイル、とばした項目 {skipped}、失敗 {len(errs)}")
    for x in errs: print("失敗", x)
    sys.exit(1 if errs else 0)


if __name__ == "__main__":
    main()

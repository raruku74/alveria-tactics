"""Cuts the two interface fonts down to the characters the scripts really use.
Usage: python fonts.py <BIZUDPGothic-Bold.ttf> <ZenOldMincho-Bold.ttf> <out_dir>   (both SIL Open Font License 1.1, see res/)"""
import sys, glob, os, subprocess
here = os.path.dirname(os.path.abspath(__file__)); text = "".join(chr(c) for c in range(32, 127)) + "−・／：＝　（）"
for f in glob.glob(here + "/../**/*.gd", recursive=True) + glob.glob(here + "/../data/*.json"): text += open(f, encoding="utf-8").read()
chars = "".join(sorted(set(c for c in text if ord(c) >= 32)))
for src, name in ((sys.argv[1], "font_text"), (sys.argv[2], "font_title")):
    subprocess.check_call([sys.executable, "-m", "fontTools.subset", src, "--text=" + chars, "--output-file=" + os.path.join(sys.argv[3], name + ".ttf"), "--layout-features=kern,palt,vert", "--no-hinting"])
print(len(chars), "characters")

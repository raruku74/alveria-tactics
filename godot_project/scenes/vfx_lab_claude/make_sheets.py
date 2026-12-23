"""Turns raw frames of lab_review.gd into phone-friendly files.
   python make_sheets.py <raw folder> <raw folder, Low-Spec> <output folder> [reels|sheets]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

RAW, LOW, OUT = (Path(p) for p in sys.argv[1:4])
PART = sys.argv[4] if len(sys.argv) > 4 else ""
OUT.mkdir(parents=True, exist_ok=True)
FONTS = Path("C:/Windows/Fonts")
INK, PAPER, MUTE = (11, 13, 30), (243, 239, 226), (150, 156, 188)
STORY = {
    "blizzard": ("ブリザード", (122, 204, 255), 87,
                 [(26, "溜め"), (58, "発生"), (90, "命中"), (148, "砕氷"), (215, "余韻")]),
    "silver_pierce": ("銀閃穿", (195, 210, 245), 41,
                      [(26, "溜め"), (40, "踏み込み"), (44, "命中"), (54, "貫通"), (84, "余韻")]),
}


def font(size, serif=False):
    return ImageFont.truetype(str(FONTS / ("yumindb.ttf" if serif else "YuGothM.ttc")), size)


def sheet(title, sub, tone, height):
    page = Image.new("RGB", (1704, height), INK)
    d = ImageDraw.Draw(page)
    d.text((28, 22), title, font=font(58, True), fill=PAPER)
    d.text((1676, 62), sub, font=font(24), fill=MUTE, anchor="rm")
    d.line((28, 112, 1676, 112), fill=tone, width=2)
    return page, d


def photo(page, d, path, x, y, w, label, frame, tone):
    h = w * 9 // 16
    page.paste(Image.open(path).convert("RGB").resize((w, h), Image.LANCZOS), (x, y))
    d.text((x + 4, y + h + 29), label, font=font(30), fill=tone, anchor="lm")
    d.text((x + w - 4, y + h + 29), f"{frame} f  /  {frame / 60:.2f} s", font=font(24), fill=MUTE, anchor="rm")


def save(page, name):
    page.save(OUT / name, optimize=True)
    print("wrote", name, page.size)


def reels():
    for key in STORY:
        frames = [Image.open(p).convert("RGB") for p in sorted(RAW.glob(f"reel_{key}_*.png"))]
        times = [round((i + 1) * 1000 / 60) - round(i * 1000 / 60) for i in range(len(frames))]
        frames[0].save(OUT / f"{key}.webp", save_all=True, append_images=frames[1:], duration=times, loop=0, quality=70, method=2)
        print("wrote", key, len(frames), "frames", sum(times), "ms", (OUT / f"{key}.webp").stat().st_size // 1024, "KB")


def sheets():
    for key, (title, tone, _, marks) in STORY.items():
        page, d = sheet(title, "270p PixelGrid   /   60 fps", tone, 2208)
        spots = [(20, 136, 824), (860, 136, 824), (20, 672, 1664), (20, 1680, 824), (860, 1680, 824)]
        for i, ((f, name), (x, y, w)) in enumerate(zip(marks, spots)):
            photo(page, d, RAW / f"{key}_{f:03d}.png", x, y, w, f"{i + 1}   {name}", f, tone)
        save(page, f"{key}_sequence.png")
        Image.open(RAW / f"{key}_{marks[2][0]:03d}.png").convert("RGB").save(OUT / f"{key}_hit.png", optimize=True)
    gold = (239, 207, 142)
    page, d = sheet("標準   /   Low-Spec", "GeForce GTX 960   /   1920 × 1080", gold, 136 + 536 * 4)
    rows = [("blizzard", 2), ("blizzard", 3), ("silver_pierce", 2), ("silver_pierce", 3)]
    for r, (key, i) in enumerate(rows):
        f, name = STORY[key][3][i]
        for c, (folder, tag) in enumerate([(RAW, "標準"), (LOW, "Low-Spec")]):
            photo(page, d, folder / f"{key}_{f:03d}.png", 20 + 840 * c, 136 + 536 * r, 824, f"{tag}   {name}", f, gold)
    save(page, "quality.png")
    page, d = sheet("命中前後の連続 5 フレーム", "1 frame = 16.67 ms", gold, 136 + 536 * 5)
    for c, (key, (_, tone, hit, _)) in enumerate(STORY.items()):
        for r in range(5):
            f = hit - 3 + r
            photo(page, d, RAW / f"{key}_{f:03d}.png", 20 + 840 * c, 136 + 536 * r, 824, "命中" if f == hit else f"{f - hit:+d}", f, tone)
    save(page, "contact_frames.png")


if PART != "sheets":
    reels()
if PART != "reels":
    sheets()

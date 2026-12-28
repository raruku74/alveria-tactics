"""Package the deterministic Godot captures. Run with Python 3 and Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs/screenshots/mount_lab_codex"
FONT = ROOT / "godot_project/assets/fonts/shipporimincho/ShipporiMincho-Bold.ttf"
SANS = ROOT / "godot_project/assets/fonts/bizudpgothic/BIZUDPGothic-Bold.ttf"
NAVY, GOLD, IVORY = "#101c2c", "#ebcb8e", "#fff7e7"
ACTIONS = [
    (2, "pegasus", "白天馬  ―  セリアの急降下", [13, 22, 24, 35]),
    (3, "wyvern", "帝国飛竜  ―  ベルンの強襲", [15, 26, 29, 40]),
    (4, "armored", "重装軍馬  ―  ベルンの突撃", [11, 20, 25, 34]),
    (5, "dark_pegasus", "黒天馬  ―  セリアの急降下", [13, 22, 24, 35]),
    (6, "revenant_dragon", "レヴナント魔竜  ―  ベルンの強襲", [15, 26, 29, 40]),
]
FLIERS = [(2, "白天馬"), (3, "帝国飛竜"), (5, "黒天馬"), (6, "レヴナント魔竜")]


def text(im, xy, value, size=24, color=IVORY, center=False, sans=False):
    ImageDraw.Draw(im).text(xy, value, fill=color, anchor="mm" if center else "lm",
                            font=ImageFont.truetype(str(SANS if sans else FONT), size))


def frame(name):
    with Image.open(OUT / (name + ".tmp")) as source:
        return source.convert("RGB")


def sheet(index, name, title, picks):
    frames = [frame(f"action_{index:02}_{i:02}") for i in range(55)]
    board = Image.new("RGB", (1612, 1076), NAVY)
    text(board, (23, 36), f"{index:02}     {title}", 36, GOLD)
    text(board, (1210, 36), "ALVERIA   /   MOUNT STUDY", 23, GOLD, sans=True)
    steps = ["上昇", "急降下", "命中", "引き上げ"] if index != 4 else ["疾走", "前脚上げ", "命中", "帰還"]
    for n, (i, label) in enumerate(zip(picks, steps)):
        x, y = 4 + n % 2 * 804, 72 + n // 2 * 502
        board.paste(frames[i].resize((800, 450), Image.Resampling.LANCZOS), (x, y))
        text(board, (x + 16, y + 474), f"0{n+1}    {label}", 25, GOLD if n == 2 else IVORY)
        text(board, (x + 656, y + 474), f"+{(i-5)*40:4d} ms", 20, GOLD, sans=True)
    board.save(OUT / f"{index:02}_{name}.png")
    # One palette per clip keeps the masonry stable during camera travel.
    palette_source = Image.new("RGB", (240*5, 135*11))
    for i, image in enumerate(frames):
        palette_source.paste(image.resize((240,135)), (i % 5 * 240, i // 5 * 135))
    palette = palette_source.quantize(256)
    animation = [image.resize((800,450), Image.Resampling.LANCZOS).quantize(
        palette=palette, dither=Image.Dither.NONE) for image in frames]
    target = OUT / f"{index:02}_{name}.gif"
    animation[0].save(target, save_all=True, append_images=animation[1:], loop=0,
                      optimize=False, duration=40, disposal=1)
    with Image.open(target) as gif:
        duration = 0
        for i in range(gif.n_frames):
            gif.seek(i)
            gif.load()
            duration += gif.info["duration"]
        assert duration == 2200 and gif.size == (800,450)
        print(target.name, gif.n_frames, duration, "ms", target.stat().st_size, "bytes")


def lineup():
    board = Image.new("RGB", (1920, 556), NAVY)
    text(board, (24, 34), "騎乗時の体格比較", 36, GOLD)
    text(board, (1150, 35), "正投影    /    全員を接地    /    徒歩エリアスの身長 1.00 m", 23, GOLD, sans=True)
    board.paste(frame("scale"), (0, 70))
    for i, (x, name, rider) in enumerate(zip(
        [-5.90, -4.59, -2.74, -0.58, 1.40, 3.22, 5.35],
        ["徒歩", "軍馬", "白天馬", "帝国飛竜", "重装軍馬", "黒天馬", "レヴナント魔竜"],
        ["エリアス", "セリア", "セリア", "ベルン", "ベルン", "セリア", "ベルン"])):
        mid = round(960 + x * 1920 / 13.2)
        text(board, (mid, 482), (f"0{i}   " if i else "")+name, 25, GOLD, True)
        text(board, (mid, 523), rider, 20, IVORY, True, True)
    board.save(OUT / "scale.png")


def flight_sheet(saddles=False):
    # Each Godot crop is centred on the saddle. Keep the original screen
    # pixels for the full wings and use an integer zoom for the seat detail.
    width, height = frame("wing_02_0").size
    if saddles:
        width, height = 384, 320
    left, top, gap = 192, 112, 4
    board = Image.new("RGB", (left + 4*(width+gap), top + 4*(height+gap)), NAVY)
    title = "騎手と鞍の位置   /   2 倍拡大" if saddles else "空中待機の羽ばたき   /   原寸"
    text(board, (24, 34), title, 34, GOLD)
    text(board, (board.width-440, 35), "NB3   /   144 × 112 px   /   4 frames", 21, GOLD, sans=True)
    for col in range(4):
        x = left + col*(width+gap)
        text(board, (x+width//2, 86), f"Frame {col}", 23, IVORY, True, True)
        for row, (number, name) in enumerate(FLIERS):
            y = top + row*(height+gap)
            if col == 0:
                text(board, (left//2, y+height//2-22), f"{number:02}", 28, GOLD, True, True)
                text(board, (left//2, y+height//2+20), name, 22, IVORY, True)
            pic = frame(f"wing_{number:02}_{col}")
            if saddles:
                cx, cy = pic.width//2, pic.height//2
                pic = pic.crop((cx-96, cy-80, cx+96, cy+80))
                pic = pic.resize((width, height), Image.Resampling.NEAREST)
            assert pic.size == (width, height)
            board.paste(pic, (x, y))
    board.save(OUT / ("saddles.png" if saddles else "wings.png"))


def compare():
    board = Image.new("RGB", (1612, 520), NAVY)
    for i, (number, label) in enumerate([(1, "軍馬の迂回"), (3, "帝国飛竜の段越え")]):
        text(board, (i*804+24,32), label, 30, GOLD)
        board.paste(frame(f"move_{number:02}").resize((800,450)),(4+i*804,64))
    board.save(OUT / "move.png")


if __name__ == "__main__":
    lineup()
    flight_sheet()
    flight_sheet(saddles=True)
    compare()
    for action in ACTIONS:
        sheet(*action)

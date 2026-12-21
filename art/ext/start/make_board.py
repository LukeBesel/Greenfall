# Builds the two boards in art/ext/start/renders/ from the stills:
#   board_hours.jpg    the same play view at dusk, by day and at night, with the bench-fixed frame
#   board_palette.jpg  the palette the scene is built from, and the twelve main colours of each frame by share
#   python3 art/ext/start/make_board.py
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "renders")
INK, PAPER, RULE = (217, 210, 196), (30, 31, 33), (70, 70, 72)


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def hours():
    cells = [("start_dusk_play.jpg", "DUSK  the wake, as play begins"), ("start_fixed_play.jpg", "DUSK  after the first job: the bench is on"),
             ("start_day_play.jpg", "MID-MORNING  the same yard"), ("start_night_play.jpg", "NIGHT  the same yard")]
    w, h, pad, cap = 960, 540, 16, 34
    board = Image.new("RGB", (pad * 3 + w * 2, pad * 3 + (h + cap) * 2), PAPER)
    d = ImageDraw.Draw(board)
    for i, (name, label) in enumerate(cells):
        path = os.path.join(OUT, name)
        if not os.path.exists(path):
            continue
        x, y = pad + (i % 2) * (w + pad), pad + (i // 2) * (h + cap + pad)
        board.paste(Image.open(path).convert("RGB").resize((w, h), Image.LANCZOS), (x, y))
        d.text((x, y + h + 8), label, fill=INK, font=font(18))
    board.save(os.path.join(OUT, "board_hours.jpg"), quality=90)


# name, art-direction value (docs/ART_DIRECTION.md sections 2 and 4)
SWATCHES = [
    ("Slab, concrete", "#8c7671"), ("Asphalt", "#55453d"), ("Brick", "#6b4a40"), ("Shell white", "#d9d2c4"),
    ("Graphite", "#2b2d30"), ("Old-town teal", "#6f8f84"), ("Service orange", "#d9772b"), ("Sky warm", "#cda287"),
    ("Sky cool", "#7f8ea6"), ("Lumi cyan", "#3fd6e6"), ("Low power red", "#e2472f"), ("Amber: bench fixed", "#ffb342"),
]
FRAMES = [("start_dusk_play.jpg", "dusk, play"), ("start_dusk_wake.jpg", "dusk, wake"), ("start_fixed_play.jpg", "dusk, bench on"),
          ("start_day_play.jpg", "mid-morning"), ("start_night_play.jpg", "night")]


def made_of(path, n=12):
    """The frame boiled down to n colours, largest share first: [(share, rgb)]."""
    im = Image.open(path).convert("RGB").resize((320, 180), Image.BOX)
    q = im.quantize(colors=n, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
    pal = q.getpalette()
    counts = sorted(q.getcolors(), reverse=True)
    total = sum(c for c, _ in counts)
    return [(c / total, tuple(pal[i * 3:i * 3 + 3])) for c, i in counts]


def palette():
    sw, sh, pad = 150, 84, 14
    n = len(SWATCHES)
    width = pad + n * (sw + pad)
    bar_h, row = 46, 74
    board = Image.new("RGB", (width, pad * 2 + 34 + sh + 50 + 40 + row * len(FRAMES)), PAPER)
    d = ImageDraw.Draw(board)
    d.text((pad, pad), "The palette the scene is built from (art direction, sections 2 and 4)", fill=INK, font=font(16))
    y0 = pad + 34
    for i, (name, hexv) in enumerate(SWATCHES):
        x = pad + i * (sw + pad)
        d.rectangle([x, y0, x + sw, y0 + sh], fill=tuple(int(hexv[k:k + 2], 16) for k in (1, 3, 5)))
        d.text((x, y0 + sh + 6), name, fill=INK, font=font(13))
        d.text((x, y0 + sh + 23), hexv, fill=INK, font=font(12))
    y = y0 + sh + 62
    d.text((pad, y), "What each frame is made of: its twelve main colours, by share of the picture", fill=INK, font=font(16))
    y += 32
    for name, label in FRAMES:
        path = os.path.join(OUT, name)
        if not os.path.exists(path):
            continue
        x = pad + 150
        d.text((pad, y + 14), label, fill=INK, font=font(14))
        span = width - pad - x
        for share, rgb in made_of(path):
            w = max(1, round(share * span))
            d.rectangle([x, y, x + w, y + bar_h], fill=rgb)
            x += w
        y += row
    board.save(os.path.join(OUT, "board_palette.jpg"), quality=92)


if __name__ == "__main__":
    hours()
    palette()

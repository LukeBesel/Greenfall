# Builds the two boards in art/ext/start/renders/ from the stills:
#   board_hours.jpg    the same play view at dusk, by day and at night, with the bench-fixed frame
#   board_palette.jpg  the palette of the starting scene: art-direction values beside what the dusk frame measures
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


# name, art-direction value, where to sample it in start_dusk_wake.jpg / start_dusk_play.jpg (file, x, y as fractions)
SWATCHES = [
    ("Slab, concrete", "#8c7671", ("start_dusk_play.jpg", 0.60, 0.80)),
    ("Asphalt", "#55453d", ("start_dusk_wide.jpg", 0.25, 0.55)),
    ("Brick", "#6b4a40", ("start_dusk_play.jpg", 0.82, 0.30)),
    ("Shell white", "#d9d2c4", ("start_dusk_wake.jpg", 0.38, 0.33)),
    ("Graphite", "#2b2d30", ("start_dusk_wake.jpg", 0.74, 0.54)),
    ("Old-town teal", "#6f8f84", ("start_dusk_wake.jpg", 0.74, 0.47)),
    ("Service orange", "#d9772b", ("start_dusk_wake.jpg", 0.72, 0.385)),
    ("Sky warm", "#cda287", ("start_dusk_play.jpg", 0.30, 0.22)),
    ("Sky cool", "#7f8ea6", ("start_dusk_wake.jpg", 0.10, 0.06)),
    ("Lumi cyan", "#3fd6e6", ("start_dusk_wake.jpg", 0.345, 0.50)),
    ("Low power red", "#e2472f", None),
    ("Amber (off until the bench is fixed)", "#ffb342", None),
]


def palette():
    sw, sh, pad, cap = 150, 96, 14, 44
    n = len(SWATCHES)
    board = Image.new("RGB", (pad + n * (sw + pad), pad * 2 + sh * 2 + cap + 40), PAPER)
    d = ImageDraw.Draw(board)
    d.text((pad, pad), "Top: the art-direction value.   Bottom: the same material in the dusk frames, in that light.", fill=INK, font=font(16))
    y0 = pad + 34
    cache = {}
    for i, (name, hexv, pick) in enumerate(SWATCHES):
        x = pad + i * (sw + pad)
        rgb = tuple(int(hexv[k:k + 2], 16) for k in (1, 3, 5))
        d.rectangle([x, y0, x + sw, y0 + sh], fill=rgb)
        if pick and os.path.exists(os.path.join(OUT, pick[0])):
            im = cache.setdefault(pick[0], Image.open(os.path.join(OUT, pick[0])).convert("RGB"))
            px, py = int(pick[1] * im.width), int(pick[2] * im.height)
            patch = im.crop((px - 6, py - 6, px + 6, py + 6)).resize((1, 1), Image.BOX).getpixel((0, 0))
            d.rectangle([x, y0 + sh, x + sw, y0 + sh * 2], fill=patch)
        else:
            d.rectangle([x, y0 + sh, x + sw, y0 + sh * 2], outline=RULE)
        words = name.split(" ")
        line1, line2 = name, ""
        if len(name) > 16:
            k = len(words) // 2 if len(words) < 4 else 1
            line1, line2 = " ".join(words[:k]), " ".join(words[k:])
        d.text((x, y0 + sh * 2 + 6), line1, fill=INK, font=font(13))
        d.text((x, y0 + sh * 2 + 22), (line2 + "  " if line2 else "") + hexv, fill=INK, font=font(12))
    board.save(os.path.join(OUT, "board_palette.jpg"), quality=92)


if __name__ == "__main__":
    hours()
    palette()

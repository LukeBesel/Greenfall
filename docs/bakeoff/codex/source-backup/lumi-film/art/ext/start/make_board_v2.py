"""Round 2 board: the play camera at three hours, side by side, captioned in Inter.
    python3 art/ext/start/make_board_v2.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
V2 = os.path.join(HERE, "renders", "v2")
INTER = "/usr/share/fonts/opentype/inter/"
ROWS = [("play_day.jpg", "DAY", "warm key 34 degrees up behind the camera, cool sky fill, puddles mirror the blue"),
        ("play_dusk.jpg", "DUSK", "the hand-off hour: low sun down one street, long warm shaft, cool shade"),
        ("play_night.jpg", "NIGHT", "blue moon key, three warm lamps (their pools on the ground are still faint)")]


def font(name, size):
    for f in (name, "Inter-Regular.otf"):
        p = os.path.join(INTER, f)
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def main():
    w, h, pad, cap = 1280, 720, 24, 92
    bg = (24, 26, 29)
    board = Image.new("RGB", (pad + (w + pad) * len(ROWS), pad + h + cap + pad), bg)
    d = ImageDraw.Draw(board)
    f_b, f_r = font("Inter-SemiBold.otf", 30), font("Inter-Regular.otf", 22)
    for i, (name, title, note) in enumerate(ROWS):
        x = pad + i * (w + pad)
        im = Image.open(os.path.join(V2, name)).convert("RGB").resize((w, h), Image.LANCZOS)
        board.paste(im, (x, pad))
        d.text((x, pad + h + 16), title, font=f_b, fill=(232, 228, 220))
        d.text((x, pad + h + 56), note, font=f_r, fill=(160, 158, 152))
    out = os.path.join(V2, "board_hours_v2.jpg")
    board.save(out, quality=90)
    print("wrote", out, board.size)


main()

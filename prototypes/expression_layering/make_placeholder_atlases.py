"""PROTOTYPE (throwaway): draws the placeholder face art for both variants.

Run: python3 prototypes/expression_layering/make_placeholder_atlases.py

- parts_atlas.png  (variant B, layered parts): eyes, pupils, brows, mouths,
  each a full-face-sized cell with the part drawn where it sits on the face.
- frames_atlas.png (variant A, whole frames): every Expression x blink x
  talk-mouth combination baked into one complete face per cell. It is drawn
  from the same parts, so both variants look identical and only the
  authoring model differs.
"""
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).parent
CELL = 128
SS = 4  # supersample for anti-aliasing
S = CELL * SS
INK = (40, 28, 30, 255)
WHITE = (255, 255, 255, 255)
MOUTH_IN = (110, 30, 40, 255)
TONGUE = (230, 110, 120, 255)
LW = 4 * SS  # line width
EYES = [(40, 58), (88, 58)]


def p(x, y):
    return (x * SS, y * SS)


def box(cx, cy, rx, ry):
    return [p(cx - rx, cy - ry), p(cx + rx, cy + ry)]


def new():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def finish(img):
    return img.resize((CELL, CELL), Image.LANCZOS)


# ---------- eyes: white fill is the pupil mask; no white = no pupil ----------
def eye_round(rx, ry, lid=None):
    img = new()
    d = ImageDraw.Draw(img)
    for i, (cx, cy) in enumerate(EYES):
        d.ellipse(box(cx, cy, rx, ry), fill=WHITE, outline=INK, width=LW)
        if lid:
            # clear everything above the lid line, then draw the lid
            (lx0, ly0), (lx1, ly1) = lid(i, cx, cy)
            poly = [p(lx0, ly0), p(lx1, ly1), p(lx1, cy - 40), p(lx0, cy - 40)]
            mask = Image.new("L", (S, S), 0)
            ImageDraw.Draw(mask).polygon(poly, fill=255)
            img.paste((0, 0, 0, 0), (0, 0), mask)
            d = ImageDraw.Draw(img)
            d.line([p(lx0, ly0), p(lx1, ly1)], fill=INK, width=LW + SS)
    return finish(img)


def eye_lines(shape):
    img = new()
    d = ImageDraw.Draw(img)
    for i, (cx, cy) in enumerate(EYES):
        s = -1 if i == 0 else 1  # mirror for the right eye
        if shape == "squint":  # > <
            pts = [p(cx - 9 * s, cy - 8), p(cx + 9 * s, cy), p(cx - 9 * s, cy + 8)]
            d.line(pts, fill=INK, width=LW, joint="curve")
        elif shape == "closed":
            d.arc(box(cx, cy - 6, 13, 10), 20, 160, fill=INK, width=LW)
        elif shape == "happy":  # ^ ^
            d.arc(box(cx, cy + 6, 13, 12), 200, 340, fill=INK, width=LW)
        elif shape == "dizzy":
            for k in range(3):
                r = 4 + k * 5
                d.arc(box(cx, cy, r, r), 0 + k * 40, 300 + k * 40, fill=INK, width=LW - SS)
    return finish(img)


EYE_FRAMES = [
    ("open", lambda: eye_round(13, 15)),
    ("wide", lambda: eye_round(16, 19)),
    ("half", lambda: eye_round(13, 15, lambda i, cx, cy: ((cx - 16, cy - 3), (cx + 16, cy - 3)))),
    ("squint", lambda: eye_lines("squint")),
    ("closed", lambda: eye_lines("closed")),
    ("happy", lambda: eye_lines("happy")),
    ("dizzy", lambda: eye_lines("dizzy")),
    ("sad", lambda: eye_round(13, 15, lambda i, cx, cy: ((cx - 16, cy - 2), (cx + 16, cy - 14)) if i == 0 else ((cx - 16, cy - 14), (cx + 16, cy - 2)))),
]


def pupil(r):
    img = new()
    d = ImageDraw.Draw(img)
    for cx, cy in EYES:
        d.ellipse(box(cx, cy + 1, r, r), fill=INK)
        d.ellipse(box(cx + r * 0.35, cy + 1 - r * 0.35, r * 0.3, r * 0.3), fill=WHITE)
    return finish(img)


PUPIL_FRAMES = [("normal", lambda: pupil(7.5)), ("small", lambda: pupil(4))]


def brows(kind):
    img = new()
    d = ImageDraw.Draw(img)
    for i, (cx, cy) in enumerate(EYES):
        s = 1 if i == 0 else -1  # +1: inner end is to the right
        y = cy - 26
        if kind == "neutral":
            d.arc(box(cx, y + 4, 12, 5), 200, 340, fill=INK, width=LW)
        elif kind == "raised":
            d.arc(box(cx, y - 2, 13, 7), 200, 340, fill=INK, width=LW)
        elif kind == "angry":
            d.line([p(cx - 12 * s, y - 4), p(cx + 12 * s, y + 5)], fill=INK, width=LW)
        elif kind == "worried":
            d.line([p(cx - 12 * s, y + 4), p(cx + 12 * s, y - 5)], fill=INK, width=LW)
        elif kind == "furrow":
            d.line([p(cx - 12 * s, y), p(cx + 12 * s, y + 8)], fill=INK, width=LW + 2 * SS)
    return finish(img)


BROW_FRAMES = [(k, (lambda k=k: brows(k))) for k in ["neutral", "raised", "angry", "worried", "furrow"]]


def mouth(kind):
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 64, 96
    if kind == "smile":
        d.arc(box(cx, cy - 8, 16, 10), 20, 160, fill=INK, width=LW)
    elif kind == "grin":
        d.chord(box(cx, cy - 10, 20, 18), 0, 180, fill=MOUTH_IN, outline=INK, width=LW)
        d.chord(box(cx, cy + 4, 9, 5), 180, 360, fill=TONGUE)
    elif kind == "o":
        d.ellipse(box(cx, cy, 8, 10), fill=MOUTH_IN, outline=INK, width=LW)
    elif kind == "frown":
        d.arc(box(cx, cy + 8, 15, 9), 200, 340, fill=INK, width=LW)
    elif kind == "gritted":
        d.rounded_rectangle(box(cx, cy, 18, 8), radius=4 * SS, fill=WHITE, outline=INK, width=LW)
        d.line([p(cx - 17, cy), p(cx + 17, cy)], fill=INK, width=SS * 2)
        for x in (-9, 0, 9):
            d.line([p(cx + x, cy - 7), p(cx + x, cy + 7)], fill=INK, width=SS * 2)
    elif kind == "wavy":
        pts = [p(cx - 18 + k * 4, cy + (3 if k % 2 else -3)) for k in range(10)]
        d.line(pts, fill=INK, width=LW, joint="curve")
    elif kind == "flat":
        d.line([p(cx - 10, cy), p(cx + 10, cy)], fill=INK, width=LW)
    elif kind == "talk_a":
        d.ellipse(box(cx, cy, 14, 11), fill=MOUTH_IN, outline=INK, width=LW)
        d.chord(box(cx, cy + 6, 8, 5), 180, 360, fill=TONGUE)
    elif kind == "talk_b":
        d.ellipse(box(cx, cy, 11, 6), fill=MOUTH_IN, outline=INK, width=LW)
    elif kind == "talk_c":
        d.ellipse(box(cx, cy, 6, 8), fill=MOUTH_IN, outline=INK, width=LW)
    return finish(img)


MOUTH_FRAMES = [(k, (lambda k=k: mouth(k))) for k in
                ["smile", "grin", "o", "frown", "gritted", "wavy", "flat", "talk_a", "talk_b", "talk_c"]]

# Must match expression_layering.gd EXPRESSIONS.
EXPRESSIONS = [
    ("Neutral", "open", "normal", "neutral", "smile"),
    ("Hurt", "squint", None, "worried", "gritted"),
    ("Stunned", "dizzy", None, "neutral", "wavy"),
    ("Strain", "squint", None, "furrow", "gritted"),
    ("Surprised", "wide", "small", "raised", "o"),
    ("Effort", "half", "normal", "angry", "o"),
    ("Spin", "half", "normal", "angry", "grin"),
    ("Excited", "wide", "normal", "raised", "grin"),
    ("Happy", "happy", None, "raised", "smile"),
    ("Sad", "sad", "normal", "worried", "frown"),
    ("Scared", "wide", "small", "worried", "wavy"),
    ("Talking", "open", "normal", "neutral", "flat"),
    ("Doomed", "wide", "small", "worried", "o"),
]
TALK_MOUTHS = [None, "talk_a", "talk_b", "talk_c"]

GRID_PARTS = 8  # columns


def build():
    groups = [EYE_FRAMES, PUPIL_FRAMES, BROW_FRAMES, MOUTH_FRAMES]
    cells = {}
    order = []
    for g in groups:
        for name, fn in g:
            cells[(id(g), name)] = fn()
            order.append(cells[(id(g), name)])
    rows = (len(order) + GRID_PARTS - 1) // GRID_PARTS
    parts = Image.new("RGBA", (GRID_PARTS * CELL, rows * CELL), (0, 0, 0, 0))
    for i, c in enumerate(order):
        parts.paste(c, ((i % GRID_PARTS) * CELL, (i // GRID_PARTS) * CELL))
    parts.save(HERE / "parts_atlas.png")
    print("parts:", len(order), "cells")

    def get(g, n):
        return cells[(id(g), n)]

    def composite(eye, pup, brow, mth):
        img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        e = get(EYE_FRAMES, eye)
        img.alpha_composite(e)
        if pup:
            pi = get(PUPIL_FRAMES, pup)
            # pupils only show on the white of the eye
            ew = e.convert("RGB").point(lambda v: 255 if v > 216 else 0).convert("L")
            from PIL import ImageChops
            mask = ImageChops.multiply(ImageChops.multiply(ew, e.getchannel("A")), pi.getchannel("A"))
            pi2 = pi.copy()
            pi2.putalpha(mask)
            img.alpha_composite(pi2)
        img.alpha_composite(get(BROW_FRAMES, brow))
        img.alpha_composite(get(MOUTH_FRAMES, mth))
        return img

    cols = 16
    frames = Image.new("RGBA", (cols * CELL, 7 * CELL), (0, 0, 0, 0))
    for ei, (_, eye, pup, brow, mth) in enumerate(EXPRESSIONS):
        for blink in (0, 1):
            for ti, tm in enumerate(TALK_MOUTHS):
                idx = ei * 8 + blink * 4 + ti
                f = composite("closed" if blink and eye in ("open", "wide", "half", "sad") else eye,
                              pup, brow, tm or mth)
                frames.paste(f, ((idx % cols) * CELL, (idx // cols) * CELL))
    frames.save(HERE / "frames_atlas.png")
    print("frames:", len(EXPRESSIONS) * 8, "cells")


if __name__ == "__main__":
    build()

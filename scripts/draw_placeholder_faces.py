"""Draws the placeholder parts for the common and rubbley Face Styles (ADR 0023).

Run: python3 scripts/draw_placeholder_faces.py

It writes 256 x 256 RGBA parts into each style's parts/ folder, then run
scripts/pack_face_style.py on both folders. Descended from the
prototype/expression-layering branch's make_placeholder_atlases.py (ADR 0008):
the same 25 parts, renamed to the asset contract. Rubbley's style draws heavier
brows so the two read apart. The common style adds a tint mask for every eye
part, covering the lid ink and not the eye-white, so a planet's tint colours its
lids. Rubbley's style ships no masks. Each parts/ folder gets a .gdignore, since
only the packer reads parts and the game samples the packed atlases.
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
STYLES = {
    "common": ROOT / "game" / "characters" / "faces" / "common" / "parts",
    "rubbley": ROOT / "game" / "bodies" / "rubbley" / "face" / "parts",
}
CELL = 256
DESIGN = 128  # the prototype's coordinates are in a 128 px cell
SS = 4  # supersample for anti-aliasing
S = CELL * SS
K = S / DESIGN  # design units to supersampled pixels
INK = (40, 28, 30, 255)
WHITE = (255, 255, 255, 255)
MOUTH_IN = (110, 30, 40, 255)
TONGUE = (230, 110, 120, 255)
LW = round(4 * K / 2)  # line width: 4 px at 128, so 8 px at 256
EYES = [(40, 58), (88, 58)]


def p(x, y):
    return (x * K, y * K)


def box(cx, cy, rx, ry):
    return [p(cx - rx, cy - ry), p(cx + rx, cy + ry)]


def new():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def finish(img):
    return img.resize((CELL, CELL), Image.LANCZOS)


# Eyes: the white fill is where the pupils show; an eye with no white has none.
def eye_round(rx, ry, lid=None):
    img = new()
    d = ImageDraw.Draw(img)
    for i, (cx, cy) in enumerate(EYES):
        d.ellipse(box(cx, cy, rx, ry), fill=WHITE, outline=INK, width=LW)
        if lid:
            # Clear everything above the lid line, then draw the lid.
            (lx0, ly0), (lx1, ly1) = lid(i, cx, cy)
            poly = [p(lx0, ly0), p(lx1, ly1), p(lx1, cy - 40), p(lx0, cy - 40)]
            mask = Image.new("L", (S, S), 0)
            ImageDraw.Draw(mask).polygon(poly, fill=255)
            img.paste((0, 0, 0, 0), (0, 0), mask)
            d = ImageDraw.Draw(img)
            d.line([p(lx0, ly0), p(lx1, ly1)], fill=INK, width=round(LW * 1.25))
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
                d.arc(box(cx, cy, r, r), k * 40, 300 + k * 40, fill=INK, width=round(LW * 0.75))
    return finish(img)


def _sad_lid(i, cx, cy):
    if i == 0:
        return (cx - 16, cy - 2), (cx + 16, cy - 14)
    return (cx - 16, cy - 14), (cx + 16, cy - 2)


EYES_PARTS = {
    "eye_open": lambda: eye_round(13, 15),
    "eye_wide": lambda: eye_round(16, 19),
    "eye_half": lambda: eye_round(13, 15, lambda i, cx, cy: ((cx - 16, cy - 3), (cx + 16, cy - 3))),
    "eye_squint": lambda: eye_lines("squint"),
    "eye_closed": lambda: eye_lines("closed"),
    "eye_happy": lambda: eye_lines("happy"),
    "eye_dizzy": lambda: eye_lines("dizzy"),
    "eye_sad": lambda: eye_round(13, 15, _sad_lid),
}


def pupil(r):
    img = new()
    d = ImageDraw.Draw(img)
    for cx, cy in EYES:
        d.ellipse(box(cx, cy + 1, r, r), fill=INK)
        d.ellipse(box(cx + r * 0.35, cy + 1 - r * 0.35, r * 0.3, r * 0.3), fill=WHITE)
    return finish(img)


PUPIL_PARTS = {
    "pupil_dot": lambda: pupil(7.5),
    "pupil_small": lambda: pupil(4),
}


def brows(kind, width):
    img = new()
    d = ImageDraw.Draw(img)
    for i, (cx, cy) in enumerate(EYES):
        s = 1 if i == 0 else -1  # +1: the inner end is to the right
        y = cy - 26
        if kind == "neutral":
            d.arc(box(cx, y + 4, 12, 5), 200, 340, fill=INK, width=width)
        elif kind == "raised":
            d.arc(box(cx, y - 2, 13, 7), 200, 340, fill=INK, width=width)
        elif kind == "angry":
            d.line([p(cx - 12 * s, y - 4), p(cx + 12 * s, y + 5)], fill=INK, width=width)
        elif kind == "worried":
            d.line([p(cx - 12 * s, y + 4), p(cx + 12 * s, y - 5)], fill=INK, width=width)
        elif kind == "furrow":
            d.line([p(cx - 12 * s, y), p(cx + 12 * s, y + 8)], fill=INK, width=round(width * 1.5))
    return finish(img)


BROW_KINDS = ["neutral", "raised", "angry", "worried", "furrow"]


def mouth(kind):
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 64, 96
    if kind == "neutral":  # the prototype's smile
        d.arc(box(cx, cy - 8, 16, 10), 20, 160, fill=INK, width=LW)
    elif kind == "grin":
        d.chord(box(cx, cy - 10, 20, 18), 0, 180, fill=MOUTH_IN, outline=INK, width=LW)
        d.chord(box(cx, cy + 4, 9, 5), 180, 360, fill=TONGUE)
    elif kind == "o":
        d.ellipse(box(cx, cy, 8, 10), fill=MOUTH_IN, outline=INK, width=LW)
    elif kind == "frown":
        d.arc(box(cx, cy + 8, 15, 9), 200, 340, fill=INK, width=LW)
    elif kind == "gritted":
        d.rounded_rectangle(box(cx, cy, 18, 8), radius=4 * K, fill=WHITE, outline=INK, width=LW)
        d.line([p(cx - 17, cy), p(cx + 17, cy)], fill=INK, width=round(LW / 2))
        for x in (-9, 0, 9):
            d.line([p(cx + x, cy - 7), p(cx + x, cy + 7)], fill=INK, width=round(LW / 2))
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


MOUTH_KINDS = ["neutral", "grin", "o", "frown", "gritted", "wavy", "flat", "talk_a", "talk_b", "talk_c"]


def lid_mask(eye):
    """White on transparent over the eye part's ink, leaving the eye-white unmasked."""
    rgb = eye.convert("RGB")
    alpha = eye.getchannel("A")
    # The eye-white is the near-white fill, the same test the shader uses for pupils.
    not_white = rgb.convert("L").point(lambda v: 0 if v > 216 else 255)
    mask = Image.new("RGBA", eye.size, (255, 255, 255, 0))
    mask.putalpha(Image.composite(alpha, Image.new("L", eye.size, 0), not_white))
    return mask


def draw(style, parts_dir):
    parts_dir.mkdir(parents=True, exist_ok=True)
    for old in parts_dir.glob("*.png"):
        old.unlink()
    # Only the packer reads parts; .gdignore keeps Godot from importing them.
    (parts_dir / ".gdignore").touch()
    brow_width = round(LW * 1.75) if style == "rubbley" else LW
    parts = {}
    parts.update({name: fn() for name, fn in EYES_PARTS.items()})
    parts.update({name: fn() for name, fn in PUPIL_PARTS.items()})
    parts.update({f"brow_{kind}": brows(kind, brow_width) for kind in BROW_KINDS})
    parts.update({f"mouth_{kind}": mouth(kind) for kind in MOUTH_KINDS})
    for name, img in parts.items():
        img.save(parts_dir / f"{name}.png")
        if style == "common" and name.startswith("eye_"):
            lid_mask(img).save(parts_dir / f"{name}_tint.png")
    return len(parts)


def main():
    for style, parts_dir in STYLES.items():
        count = draw(style, parts_dir)
        print(f"{style}: {count} parts in {parts_dir.relative_to(ROOT)}")


if __name__ == "__main__":
    main()

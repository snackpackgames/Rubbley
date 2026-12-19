"""Packs a Face Style's parts into its atlases (ADR 0023).

Run by hand after a style's parts change, and commit what it writes:

    python3 scripts/pack_face_style.py <style_dir>

It reads <style_dir>/parts/<slot>_<name>.png (256 x 256 RGBA, slot one of eye,
pupil, brow, mouth) and each optional <part>_tint.png mask. It writes, beside
parts/:

- <style>_atlas.png: every part in its own cell, in sorted part-name order, on a
  grid of ceil(sqrt(n)) columns.
- <style>_tint.png: a single-channel atlas on the same grid, white where a
  part's tint mask is set and black elsewhere.
- <style>_atlas.tres: the FaceAtlas resource naming both textures, the grid
  and each part's cell. A re-pack keeps the resource's uid.

<style> is the style folder's name, or for a bespoke style kept beside its body
in a folder named face/ (game/bodies/rubbley/face/), the body folder's name. The hand-written <style>_face.tres is never
touched. It exits non-zero, naming the file, if a part isn't 256 x 256, has an
unknown slot, or a tint mask has no matching part.
"""

import math
import re
import secrets
import sys
from pathlib import Path

from PIL import Image

CELL = 256
SLOTS = ("eye", "pupil", "brow", "mouth")
TINT_SUFFIX = "_tint"
SCRIPT_PATH = "res://game/characters/faces/face_atlas.gd"
_UID_CHARS = "abcdefghijklmnopqrstuvwxyz0123456789"


class PackError(Exception):
    """A part or mask breaks the asset contract."""


def _project_root(start):
    for folder in [start, *start.parents]:
        if (folder / "project.godot").is_file():
            return folder
    raise PackError(f"{start}: no project.godot above the style folder")


def _res_path(path, root):
    return "res://" + path.resolve().relative_to(root.resolve()).as_posix()


def _new_uid():
    # Godot's ResourceUID text form: a positive 63-bit id in base 36, a-z then 0-9.
    value = secrets.randbits(63) or 1
    digits = ""
    while value:
        value, rem = divmod(value, 36)
        digits = _UID_CHARS[rem] + digits
    return "uid://" + digits


def _existing_uid(tres):
    if not tres.is_file():
        return None
    match = re.search(r'^\[gd_resource [^\]]*uid="([^"]+)"', tres.read_text(), re.MULTILINE)
    return match.group(1) if match else None


def read_parts(parts_dir):
    """Returns ({part: image}, {part: mask}) from a parts folder, checked."""
    parts = {}
    masks = {}
    for path in sorted(parts_dir.glob("*.png")):
        name = path.stem
        if name.endswith(TINT_SUFFIX):
            masks[name[: -len(TINT_SUFFIX)]] = path
            continue
        slot = name.split("_", 1)[0]
        if slot not in SLOTS or "_" not in name:
            raise PackError(f"{path.name}: unknown slot {slot!r}; expected one of {', '.join(SLOTS)}")
        parts[name] = path
    if not parts:
        raise PackError(f"{parts_dir}: no parts")
    for part, path in masks.items():
        if part not in parts:
            raise PackError(f"{path.name}: tint mask has no matching part {part}.png")

    images = {}
    for name, path in parts.items():
        images[name] = _load(path).convert("RGBA")
    mask_images = {}
    for name, path in masks.items():
        mask_images[name] = _load(path).convert("RGBA").getchannel("A")
    return images, mask_images


def _load(path):
    with Image.open(path) as img:
        if img.size != (CELL, CELL):
            raise PackError(f"{path.name}: is {img.size[0]} x {img.size[1]}, must be {CELL} x {CELL}")
        img.load()
        return img.copy()


def style_name(style_dir):
    """The style's name: its folder's, or its body's for a bespoke face/ folder."""
    folder = Path(style_dir).resolve()
    return folder.parent.name if folder.name == "face" else folder.name


def pack(style_dir):
    """Packs one style folder and writes its atlases and FaceAtlas resource."""
    style_dir = Path(style_dir)
    style = style_name(style_dir)
    root = _project_root(style_dir.resolve())
    images, masks = read_parts(style_dir / "parts")

    names = sorted(images)
    columns = math.ceil(math.sqrt(len(names)))
    rows = math.ceil(len(names) / columns)
    atlas = Image.new("RGBA", (columns * CELL, rows * CELL), (0, 0, 0, 0))
    tint = Image.new("L", (columns * CELL, rows * CELL), 0)
    for index, name in enumerate(names):
        origin = ((index % columns) * CELL, (index // columns) * CELL)
        atlas.paste(images[name], origin)
        if name in masks:
            tint.paste(masks[name], origin)

    atlas_png = style_dir / f"{style}_atlas.png"
    tint_png = style_dir / f"{style}_tint.png"
    tres = style_dir / f"{style}_atlas.tres"
    atlas.save(atlas_png)
    tint.save(tint_png)

    uid = _existing_uid(tres) or _new_uid()
    cells = ", ".join(f'&"{name}": {index}' for index, name in enumerate(names))
    tres.write_text(
        f'[gd_resource type="Resource" script_class="FaceAtlas" format=3 uid="{uid}"]\n'
        "\n"
        f'[ext_resource type="Script" path="{SCRIPT_PATH}" id="1_script"]\n'
        f'[ext_resource type="Texture2D" path="{_res_path(atlas_png, root)}" id="2_color"]\n'
        f'[ext_resource type="Texture2D" path="{_res_path(tint_png, root)}" id="3_tint"]\n'
        "\n"
        "[resource]\n"
        'script = ExtResource("1_script")\n'
        'color = ExtResource("2_color")\n'
        'tint = ExtResource("3_tint")\n'
        f"columns = {columns}\n"
        f"rows = {rows}\n"
        f"cells = Dictionary[StringName, int]({{{cells}}})\n"
    )
    return names


def main(argv):
    if len(argv) != 2:
        print("Usage: python3 scripts/pack_face_style.py <style_dir>", file=sys.stderr)
        return 2
    try:
        names = pack(argv[1])
    except PackError as error:
        print(f"pack_face_style: {error}", file=sys.stderr)
        return 1
    print(f"packed {len(names)} parts from {argv[1]}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

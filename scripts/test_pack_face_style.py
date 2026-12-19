"""Tests for scripts/pack_face_style.py (ADR 0023).

Run: python3 -m unittest scripts/test_pack_face_style.py
"""

import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

PACKER = Path(__file__).resolve().parent / "pack_face_style.py"
CELL = 256


def _part(path, colour, size=CELL):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.paste(colour, (10, 10, 30, 30))
    img.save(path)


def _mask(path, box):
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    img.paste((255, 255, 255, 255), box)
    img.save(path)


class PackFaceStyleTest(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        (self.root / "project.godot").write_text("")
        self.style = self.root / "game" / "faces" / "demo"
        self.parts = self.style / "parts"
        self.parts.mkdir(parents=True)

    def tearDown(self):
        self._tmp.cleanup()

    def _pack(self):
        return subprocess.run(
            [sys.executable, str(PACKER), str(self.style)],
            capture_output=True,
            text=True,
            check=False,
        )

    def test_packs_parts_into_a_grid_and_names_cells(self):
        _part(self.parts / "mouth_o.png", (255, 0, 0, 255))
        _part(self.parts / "eye_open.png", (0, 255, 0, 255))
        _part(self.parts / "brow_neutral.png", (0, 0, 255, 255))

        result = self._pack()

        self.assertEqual(result.returncode, 0, result.stderr)
        atlas = Image.open(self.style / "demo_atlas.png")
        self.assertEqual(atlas.size, (2 * CELL, 2 * CELL))
        tint = Image.open(self.style / "demo_tint.png")
        self.assertEqual(tint.mode, "L")
        self.assertEqual(tint.size, (2 * CELL, 2 * CELL))
        tres = (self.style / "demo_atlas.tres").read_text()
        self.assertIn('script_class="FaceAtlas"', tres)
        self.assertIn("columns = 2", tres)
        self.assertIn("rows = 2", tres)
        # Sorted part-name order: brow_neutral, eye_open, mouth_o.
        self.assertIn('&"brow_neutral": 0', tres)
        self.assertIn('&"eye_open": 1', tres)
        self.assertIn('&"mouth_o": 2', tres)
        self.assertIn('path="res://game/faces/demo/demo_atlas.png"', tres)
        # Cell 1 (top right) holds eye_open's green.
        self.assertEqual(atlas.getpixel((CELL + 20, 20)), (0, 255, 0, 255))

    def test_rejects_a_part_of_the_wrong_size(self):
        _part(self.parts / "eye_open.png", (0, 255, 0, 255), size=128)

        result = self._pack()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("eye_open.png", result.stderr)

    def test_rejects_an_unknown_slot(self):
        _part(self.parts / "nose_round.png", (0, 255, 0, 255))

        result = self._pack()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("nose_round.png", result.stderr)

    def test_rejects_a_tint_mask_with_no_part(self):
        _part(self.parts / "eye_open.png", (0, 255, 0, 255))
        _mask(self.parts / "eye_wide_tint.png", (0, 0, 8, 8))

        result = self._pack()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("eye_wide_tint.png", result.stderr)

    def test_tint_mask_lands_in_its_part_cell(self):
        _part(self.parts / "brow_neutral.png", (0, 0, 255, 255))
        _part(self.parts / "eye_open.png", (0, 255, 0, 255))
        _mask(self.parts / "eye_open_tint.png", (100, 100, 120, 120))

        result = self._pack()

        self.assertEqual(result.returncode, 0, result.stderr)
        tint = Image.open(self.style / "demo_tint.png")
        # eye_open is cell 1 of a 2 x 1 grid.
        self.assertEqual(tint.getpixel((CELL + 110, 110)), 255)
        self.assertEqual(tint.getpixel((110, 110)), 0)
        self.assertEqual(tint.getpixel((CELL + 20, 20)), 0)

    def test_a_bespoke_face_folder_takes_its_bodys_name(self):
        parts = self.root / "game" / "bodies" / "hero" / "face" / "parts"
        parts.mkdir(parents=True)
        _part(parts / "eye_open.png", (0, 255, 0, 255))
        self.style = parts.parent

        result = self._pack()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.style / "hero_atlas.png").is_file())
        self.assertTrue((self.style / "hero_tint.png").is_file())
        self.assertTrue((self.style / "hero_atlas.tres").is_file())

    def test_repacking_keeps_the_atlas_uid(self):
        _part(self.parts / "eye_open.png", (0, 255, 0, 255))
        self.assertEqual(self._pack().returncode, 0)
        first = re.search(r'uid="([^"]+)"', (self.style / "demo_atlas.tres").read_text())

        _part(self.parts / "mouth_o.png", (255, 0, 0, 255))
        self.assertEqual(self._pack().returncode, 0)
        second = re.search(r'uid="([^"]+)"', (self.style / "demo_atlas.tres").read_text())

        self.assertIsNotNone(first)
        self.assertEqual(first.group(1), second.group(1))


if __name__ == "__main__":
    unittest.main()

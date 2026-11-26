"""Focused regression checks for facility overlay asset validation."""

from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from PIL import Image

from validate_facility_assets import validate_image


class ForegroundTransparencyTests(unittest.TestCase):
    def test_rejects_fully_opaque_foreground_layer(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fg.png"
            Image.new("RGBA", (2, 2), (10, 20, 30, 255)).save(path)
            errors: list[str] = []

            validate_image(path, (2, 2), errors, "fg", require_transparent_pixels=True)

        self.assertEqual(len(errors), 1)
        self.assertIn("no transparent pixels", errors[0])

    def test_accepts_transparent_foreground_overlay(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fg.png"
            image = Image.new("RGBA", (2, 2), (0, 0, 0, 0))
            image.putpixel((0, 0), (10, 20, 30, 255))
            image.save(path)
            errors: list[str] = []

            validate_image(path, (2, 2), errors, "fg", require_transparent_pixels=True)

        self.assertEqual(errors, [])

    def test_accepts_intentionally_empty_foreground_layer(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fg.png"
            Image.new("RGBA", (2, 2), (0, 0, 0, 0)).save(path)
            errors: list[str] = []

            validate_image(path, (2, 2), errors, "fg", require_transparent_pixels=True)

        self.assertEqual(errors, [])


if __name__ == "__main__":
    unittest.main()

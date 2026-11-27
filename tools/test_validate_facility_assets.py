"""Focused regression checks for facility overlay asset validation."""

from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from PIL import Image

from validate_facility_assets import validate_image, validate_manifest


class ForegroundTransparencyTests(unittest.TestCase):
    def validate_manifest_fixture(self, foreground_alpha: int) -> list[str]:
        with tempfile.TemporaryDirectory() as directory:
            asset_dir = Path(directory) / "test_room"
            asset_dir.mkdir()
            for layer in ("bg", "fg", "night"):
                alpha = foreground_alpha if layer == "fg" else 255
                Image.new("RGBA", (128, 160), (24, 32, 40, alpha)).save(asset_dir / f"{layer}.png")
            manifest = {
                "id": "test_room",
                "widthCells": 1,
                "heightFloors": 1,
                "pixelWidth": 128,
                "pixelHeight": 160,
                "floorAnchors": [144],
                "entrances": [{"x": 64, "floorIndex": 0}],
                "layers": {"bg": "bg.png", "fg": "fg.png", "night": "night.png"},
                "source": "test fixture",
                "license": "test fixture only",
                "version": 1,
            }
            definition = {
                "widthCells": 1,
                "heightFloors": 1,
                "entrances": [{"xOffsetCells": 0.5, "floorOffset": 0}],
            }
            errors: list[str] = []
            validate_manifest(
                asset_dir / "manifest.json", manifest, "test_room", definition, errors
            )
        return errors

    def test_manifest_rejects_opaque_foreground_layer(self) -> None:
        errors = self.validate_manifest_fixture(255)
        self.assertEqual(len(errors), 1)
        self.assertIn("[fg]", errors[0])
        self.assertIn("no transparent pixels", errors[0])

    def test_manifest_accepts_transparent_foreground_layer(self) -> None:
        self.assertEqual(self.validate_manifest_fixture(0), [])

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

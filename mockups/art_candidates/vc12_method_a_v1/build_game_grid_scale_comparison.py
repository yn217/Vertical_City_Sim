#!/usr/bin/env python3
"""Place actual Godot 3x3 game captures side by side for floor-scale review."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[3]
SCREENSHOTS = ROOT / "mockups" / "screenshots"
INPUTS = [
    ("30 px / floor (candidate asset scale)", SCREENSHOTS / "vc12_main_view_candidate_art_3x3_1280x720.png"),
    ("64 px / floor (current runtime scale)", SCREENSHOTS / "vc12_main_view_candidate_art_3x3_current_floor_scale_1280x720.png"),
]
OUTPUT = SCREENSHOTS / "vc12_main_view_candidate_art_3x3_scale_comparison_1584x674.png"
MANIFEST = SCREENSHOTS / "vc12_main_view_candidate_art_3x3_scale_comparison_1584x674_manifest.json"
CAPTURE_CROP = (234, 56, 1006, 674)
PANEL_WIDTH = CAPTURE_CROP[2] - CAPTURE_CROP[0]
PANEL_HEIGHT = CAPTURE_CROP[3] - CAPTURE_CROP[1]
MARGIN = 12
GAP = 16
HEADER_HEIGHT = 44
BOARD_SIZE = (MARGIN * 2 + PANEL_WIDTH * 2 + GAP, HEADER_HEIGHT + PANEL_HEIGHT + MARGIN)
BACKGROUND = "#f4f1ea"
INK = "#20343c"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    output = Image.new("RGB", BOARD_SIZE, BACKGROUND)
    draw = ImageDraw.Draw(output)
    font = ImageFont.load_default()
    sources = []
    for index, (label, path) in enumerate(INPUTS):
        if not path.is_file():
            raise FileNotFoundError(path)
        with Image.open(path) as source:
            if source.size != (1280, 720):
                raise ValueError(f"{path.name}: expected 1280x720, got {source.size}")
            crop = source.crop(CAPTURE_CROP).convert("RGB")
        x = MARGIN + index * (PANEL_WIDTH + GAP)
        draw.text((x, 14), label, fill=INK, font=font)
        output.paste(crop, (x, HEADER_HEIGHT))
        sources.append({
            "label": label,
            "path": path.relative_to(ROOT).as_posix(),
            "sha256": sha256(path),
            "sourceSizePx": [1280, 720],
            "cropRectPx": list(CAPTURE_CROP),
            "cropSizePx": [PANEL_WIDTH, PANEL_HEIGHT],
        })
    output.save(OUTPUT, format="PNG", optimize=True)
    manifest = {
        "schemaVersion": 1,
        "status": "candidate_scale_comparison_only",
        "generator": Path(__file__).resolve().relative_to(ROOT).as_posix(),
        "output": OUTPUT.relative_to(ROOT).as_posix(),
        "outputSizePx": list(output.size),
        "outputSha256": sha256(OUTPUT),
        "sources": sources,
        "limitations": [
            "Both panels crop the world viewport from actual Godot main-game captures using the same 3x3 simulation fixture.",
            "The 30 px floor step is an art-scale-derived candidate; the 64 px step is current runtime behavior. This comparison does not select a final value.",
            "Candidate art, construction completion, operational states, route reachability, occlusion, style approval, and distribution rights are not accepted by this image.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Created {OUTPUT.relative_to(ROOT)} {output.width}x{output.height}")


if __name__ == "__main__":
    main()

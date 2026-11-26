#!/usr/bin/env python3
"""Build a labeled frame-by-frame comparison for VC-12 walk candidates."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
VERSIONS = (
    ("v1 / prompt only", "character_walk_candidate"),
    ("v2 / prompt only", "character_walk_candidate_v2"),
    ("v3 / prompt only", "character_walk_candidate_v3"),
    ("v4 / pose control", "character_walk_candidate_v4"),
    ("v5 / pose control + reduced style LoRA", "character_walk_candidate_v5"),
    ("v6 / pose control + style LoRA 0", "character_walk_candidate_v6"),
)
FRAME_SIZE = (96, 96)
HEADER_HEIGHT = 16


def main() -> None:
    review = Image.new("RGBA", (FRAME_SIZE[0] * 8, (FRAME_SIZE[1] + HEADER_HEIGHT) * len(VERSIONS)), (20, 25, 31, 255))
    draw = ImageDraw.Draw(review)
    font = ImageFont.load_default()
    manifest = {"purpose": "VC-12 walk-candidate comparison only; not runtime registration or animation acceptance", "versions": []}

    for row, (label, directory) in enumerate(VERSIONS):
        folder = ROOT / directory
        candidate = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
        if candidate["frames"] != 8 or candidate["frameSizePx"] != list(FRAME_SIZE):
            raise ValueError(f"unexpected walk sheet contract for {directory}")
        sheet = Image.open(folder / candidate["spriteSheet"]["file"]).convert("RGBA")
        if sheet.size != (FRAME_SIZE[0] * 8, FRAME_SIZE[1]):
            raise ValueError(f"unexpected sheet size for {directory}: {sheet.size}")
        y = row * (FRAME_SIZE[1] + HEADER_HEIGHT)
        draw.text((4, y + 3), label, fill=(245, 245, 245, 255), font=font)
        review.alpha_composite(sheet, (0, y + HEADER_HEIGHT))
        manifest["versions"].append({"label": label, "directory": directory, "settings": candidate.get("settings", candidate.get("generationSettings")), "visualReviewStatus": candidate.get("reviewStatus", candidate.get("visualReviewStatus"))})

    png = ROOT / "character_walk_versions_review.png"
    review.save(png, optimize=True)
    manifest["file"] = png.name
    manifest["sizePx"] = list(review.size)
    (ROOT / "character_walk_versions_review_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS {png.name}: {review.width}x{review.height}; {len(VERSIONS)} versions")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build an offline scale-detail review for non-runtime facility candidates."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / "facility_scale_review.png"
MANIFEST = ROOT / "facility_scale_review_manifest.json"
ROOM_IDS = ("lobby", "office", "apartment", "convenience", "cafe")
SCALES = ((1.0, "100%", 1), (0.5, "50%", 2), (0.25, "25%", 4))
CELL_WIDTH = 800
CELL_HEIGHT = 196
HEADER_HEIGHT = 36
BACKGROUND = (245, 241, 233)
INK = (38, 50, 56)


def main() -> None:
    sheet = Image.new("RGB", (CELL_WIDTH * len(SCALES), HEADER_HEIGHT + CELL_HEIGHT * len(ROOM_IDS)), BACKGROUND)
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    samples = []

    for column, (_, label, enlargement) in enumerate(SCALES):
        draw.text((column * CELL_WIDTH + 16, 12), f"{label} output; {enlargement}x nearest inspection enlargement", fill=INK, font=font)

    for row, room_id in enumerate(ROOM_IDS):
        source_path = ROOT / f"{room_id}_method_a.png"
        with Image.open(source_path) as opened:
            source = opened.convert("RGB")
        width, height = source.size
        y = HEADER_HEIGHT + row * CELL_HEIGHT
        draw.text((16, y + 8), f"{room_id} | source {width}x{height}", fill=INK, font=font)
        row_data = {"facilityId": room_id, "sourceSizePx": [width, height], "sourceSha256": hashlib.sha256(source_path.read_bytes()).hexdigest(), "scales": []}

        for column, (factor, label, enlargement) in enumerate(SCALES):
            scaled_size = (max(1, round(width * factor)), max(1, round(height * factor)))
            reduced = source.resize(scaled_size, Image.Resampling.BILINEAR)
            inspected = reduced.resize((width, height), Image.Resampling.NEAREST) if enlargement > 1 else reduced.copy()
            x = column * CELL_WIDTH + 16
            cell_y = y + 30
            sheet.paste(inspected, (x, cell_y))
            draw.rectangle((x, cell_y, x + width - 1, cell_y + height - 1), outline=(160, 150, 136), width=1)
            row_data["scales"].append(
                {
                    "label": label,
                    "gameDisplaySizePx": list(scaled_size),
                    "inspectionEnlargement": enlargement,
                    "downscaleFilter": "Pillow bilinear approximation; not Godot capture",
                    "inspectionFilter": "nearest; inspection-only enlargement",
                }
            )
            reduced.close()
            inspected.close()
        samples.append(row_data)
        source.close()

    sheet.save(OUTPUT)
    result = {
        "schemaVersion": 1,
        "purpose": "VC-12 offline facility scale-detail review; design candidates only",
        "output": OUTPUT.name,
        "outputSizePx": list(sheet.size),
        "outputSha256": hashlib.sha256(OUTPUT.read_bytes()).hexdigest(),
        "inspectionNote": "Each preview is downscaled to its labeled display size with bilinear filtering, then enlarged with nearest-neighbor solely to expose lost detail. This is not a Godot runtime screenshot and does not prove legibility or art acceptance.",
        "facilities": samples,
        "acceptance": "not accepted; Godot display capture at 25/50/100 percent, user art-direction approval, and rights review remain open",
    }
    MANIFEST.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    sheet.close()
    print(f"PASS {OUTPUT.name}: {result['outputSizePx'][0]}x{result['outputSizePx'][1]}; {len(samples)} facilities x {len(SCALES)} scales")


if __name__ == "__main__":
    main()

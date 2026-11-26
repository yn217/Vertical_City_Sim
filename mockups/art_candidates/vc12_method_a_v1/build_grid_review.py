#!/usr/bin/env python3
"""Compose fixed-size VC-12 room previews into non-runtime seam-review layouts."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / "grid_review"
SEAM_OVERLAP_PX = 5
FLOOR_HEIGHT_PX = 160
ROWS = [
    ["lobby", "lobby", "lobby"],
    ["lobby", "office", "apartment"],
    ["convenience", "cafe", "office"],
]
BACKGROUND = (245, 241, 233)
SHARED_COLUMN = (195, 184, 168)
FLOOR_TOP = (67, 84, 91)


def load_room(room_id: str) -> Image.Image:
    path = ROOT / f"{room_id}_method_a.png"
    image = Image.open(path).convert("RGB")
    expected_width = {"lobby": 512, "office": 768, "apartment": 640, "convenience": 512, "cafe": 640}[room_id]
    if image.size != (expected_width, FLOOR_HEIGHT_PX):
        raise ValueError(f"{room_id}: expected {expected_width}x{FLOOR_HEIGHT_PX}, got {image.size}")
    return image


def compose_row(room_ids: list[str]) -> tuple[Image.Image, dict]:
    rooms = [load_room(room_id) for room_id in room_ids]
    row_width = sum(image.width for image in rooms) - SEAM_OVERLAP_PX * (len(rooms) - 1)
    row = Image.new("RGB", (row_width, FLOOR_HEIGHT_PX), BACKGROUND)
    placements = []
    x = 0
    seams = []
    for index, (room_id, image) in enumerate(zip(room_ids, rooms)):
        row.paste(image, (x, 0))
        placements.append({"id": room_id, "x": x, "width": image.width})
        if index < len(rooms) - 1:
            seams.append(x + image.width - SEAM_OVERLAP_PX)
            x += image.width - SEAM_OVERLAP_PX
    return row, {"rooms": placements, "seamsPx": seams, "sizePx": list(row.size)}


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    max_width = max(sum(load_room(room_id).width for room_id in row) - 2 * SEAM_OVERLAP_PX for row in ROWS)
    review = Image.new("RGB", (max_width, FLOOR_HEIGHT_PX * len(ROWS)), BACKGROUND)
    row_metadata = []
    for index, room_ids in enumerate(ROWS):
        row_image, metadata = compose_row(room_ids)
        x = (max_width - row_image.width) // 2
        review.paste(row_image, (x, index * FLOOR_HEIGHT_PX))
        metadata.update({"y": index * FLOOR_HEIGHT_PX, "canvasX": x})
        metadata["seamsPx"] = [x + seam for seam in metadata["seamsPx"]]
        row_metadata.append(metadata)

    png_path = OUTPUT / "same_mixed_three_floor_3x3.png"
    review.save(png_path)
    seams_checked = 0
    for row_index, row in enumerate(row_metadata):
        y0 = row_index * FLOOR_HEIGHT_PX
        for seam in row["seamsPx"]:
            # Each joined shell has one common 5px column; verify its full wall height.
            for y in range(y0 + 8, y0 + 144):
                if review.getpixel((seam, y)) != SHARED_COLUMN:
                    raise ValueError(f"wall seam mismatch at ({seam},{y})")
                seams_checked += 1
            # The continuous floor top line must match exactly across the joined module boundary.
            for x in range(seam - 1, seam + 6):
                if review.getpixel((x, y0 + 144)) != FLOOR_TOP:
                    raise ValueError(f"floor line mismatch at ({x},{y0 + 144})")

    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 visual seam-review candidate only; not runtime art or acceptance approval",
        "inputPreviews": [f"../{room}_method_a.png" for row in ROWS for room in row],
        "layout": "three facilities per floor across three floors; first row tests same-type joins, following rows test mixed-type joins",
        "seamOverlapPx": SEAM_OVERLAP_PX,
        "canvasSizePx": list(review.size),
        "rows": row_metadata,
        "checks": {
            "sharedWallColor": list(SHARED_COLUMN),
            "floorLineColor": list(FLOOR_TOP),
            "sharedWallPixelsVerified": seams_checked,
            "pixelCheck": "PASS",
        },
        "pngSha256": hashlib.sha256(png_path.read_bytes()).hexdigest(),
        "acceptance": "not accepted; zoom, entrance-flow routing, art direction, rights, night/closed layers, and runtime integration remain open",
    }
    (OUTPUT / "grid_review_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS {png_path.name}: {review.width}x{review.height}; {seams_checked} shared-wall pixels; {len(ROWS)} rows")


if __name__ == "__main__":
    main()

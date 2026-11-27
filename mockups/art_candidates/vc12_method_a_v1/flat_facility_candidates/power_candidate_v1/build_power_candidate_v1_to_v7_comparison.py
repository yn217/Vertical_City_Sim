#!/usr/bin/env python3
"""Build a native-scale comparison of power-room art iterations v1 through v7."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent
INPUTS = [
    ("v1: equipment", ROOT / "power_flat_candidate_v1.png"),
    ("v2: flatter", ROOT / "power_flat_candidate_v2.png"),
    ("v3: edit", ROOT / "power_flat_candidate_v3.png"),
    ("v4: flat-shape edit", ROOT / "power_flat_candidate_v4.png"),
    ("v5: style-reference edit", ROOT / "power_flat_candidate_v5.png"),
    ("v6: generated with style guide", ROOT / "power_flat_candidate_v6.png"),
    ("v7: corrected cabinet count", ROOT / "power_flat_candidate_v7.png"),
]
PANEL_SIZE = (512, 160)
GAP = 16
HEADER_HEIGHT = 32
MARGIN = 12
OUTPUT = ROOT / "power_flat_candidate_v1_to_v7_comparison.png"
MANIFEST = ROOT / "manifest_v1_to_v7_comparison.json"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    width = MARGIN * 2 + PANEL_SIZE[0] * len(INPUTS) + GAP * (len(INPUTS) - 1)
    height = MARGIN * 2 + HEADER_HEIGHT + PANEL_SIZE[1]
    canvas = Image.new("RGB", (width, height), "#f4f1ea")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()
    records = []
    for index, (label, path) in enumerate(INPUTS):
        with Image.open(path) as opened:
            image = opened.convert("RGB")
        if image.size != PANEL_SIZE:
            raise ValueError(f"unexpected candidate size for {path.name}: {image.size}")
        x = MARGIN + index * (PANEL_SIZE[0] + GAP)
        y = MARGIN + HEADER_HEIGHT
        draw.text((x, MARGIN + 4), label, fill="#263238", font=font)
        canvas.paste(image, (x, y))
        records.append({"path": path.name, "sha256": sha256(path), "sizePx": list(image.size), "label": label})
    canvas.save(OUTPUT, optimize=True)
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 power candidate comparison for owner review; no acceptance implied",
        "status": "owner_review_pending",
        "inputImages": records,
        "comparisonScale": "native candidate pixels, no resize",
        "knownDeviations": {
            "v6": "four visible cabinet sections on the right instead of the prompted three",
            "v7": "corrects the right cabinet count but remains a generated candidate pending detailed review",
        },
        "output": {"path": OUTPUT.name, "sizePx": [width, height], "sha256": sha256(OUTPUT)},
        "acceptance": "pending owner visual review and rights/distribution review",
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUTPUT.name} and {MANIFEST.name}; input hashes and output hash recorded.")


if __name__ == "__main__":
    main()

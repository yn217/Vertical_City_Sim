#!/usr/bin/env python3
"""Build a native-scale review comparison of power candidates v7, v8, and v9."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent
INPUTS = [
    ("v7: 408x124 equipment", ROOT / "power_flat_candidate_v7.png"),
    ("v8: simplified, shorter", ROOT / "power_flat_candidate_v8.png"),
    ("v9: taller flat shapes", ROOT / "power_flat_candidate_v9.png"),
]
PANEL_SIZE = (512, 160)
GAP = 16
HEADER_HEIGHT = 32
MARGIN = 12
OUTPUT = ROOT / "power_flat_candidate_v7_v9_comparison.png"
MANIFEST = ROOT / "manifest_v7_v9_comparison.json"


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
        "purpose": "VC-12 power candidate visual comparison only; no acceptance implied",
        "status": "owner_review_pending",
        "inputImages": records,
        "comparisonScale": "native candidate pixels, no resize",
        "observedDifferences": [
            "v8 equipment crop renders at 408x106; v9 renders at 408x122, nearly matching v7 at 408x124",
            "v9 has a taller equipment silhouette than v8 while preserving three cabinet bays on each side",
            "v9 still has mild tonal shading and thicker outlines than the office style reference",
        ],
        "output": {"path": OUTPUT.name, "sizePx": [width, height], "sha256": sha256(OUTPUT)},
        "acceptance": "pending owner visual review, runtime-scale review, and rights/distribution review",
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUTPUT.name} and {MANIFEST.name}; input and output hashes recorded.")


if __name__ == "__main__":
    main()

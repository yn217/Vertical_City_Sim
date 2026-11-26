#!/usr/bin/env python3
"""Run the existing 3x3 seam/grid review with the five flat art previews."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
HERE = Path(__file__).resolve().parent
PROJECT_ROOT = ROOT.parents[2]
OUTPUT = HERE / "grid_review"
sys.path.insert(0, str(ROOT))

import build_grid_review as grid_review


def candidate_path(room_id: str) -> Path:
    if room_id == "lobby":
        return ROOT / "lobby_flat_candidate_v1_method_a.png"
    return HERE / f"{room_id}_flat_candidate_v1.png"


def load_candidate_room(room_id: str) -> Image.Image:
    path = candidate_path(room_id)
    image = Image.open(path).convert("RGB")
    runtime = json.loads((PROJECT_ROOT / "data" / "facilities" / f"{room_id}.json").read_text(encoding="utf-8"))
    expected = (runtime["widthCells"] * 128, runtime["heightFloors"] * 160)
    if image.size != expected:
        raise ValueError(f"{room_id}: candidate {image.size}, runtime definition requires {expected}")
    return image


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    grid_review.OUTPUT = OUTPUT
    grid_review.load_room = load_candidate_room
    grid_review.main()

    manifest_path = OUTPUT / "grid_review_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    manifest["purpose"] = "VC-12 flat facility-art candidate 3x3 seam review only; not runtime art or acceptance approval"
    manifest["inputPreviews"] = [
        Path(os.path.relpath(candidate_path(room_id), OUTPUT)).as_posix()
        for row in grid_review.ROWS
        for room_id in row
    ]
    manifest["generationMethod"] = "ChatGPT ImageGen furniture sheets composed through existing fixed SVG shell"
    manifest["runtimeAssetRegistration"] = False
    manifest["acceptance"] = "not accepted; human art approval, zoom review, rights, layering, and Godot viewport integration remain open"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS flat candidate 3x3 review: {manifest['canvasSizePx'][0]}x{manifest['canvasSizePx'][1]}; shared wall pixels={manifest['checks']['sharedWallPixelsVerified']}")


if __name__ == "__main__":
    main()

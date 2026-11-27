#!/usr/bin/env python3
"""Compare a selected power candidate against v3 in the same game scene."""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[5]
SCREENSHOTS = PROJECT_ROOT / "mockups" / "screenshots"
V3_IMAGE = SCREENSHOTS / "vc12_main_view_candidate_art_power_v3_six_floor_1280x720.png"
V3_MANIFEST = SCREENSHOTS / "vc12_main_view_candidate_art_power_v3_six_floor_1280x720_manifest.json"
CANDIDATE_VERSION = next((arg.split("=", 1)[1] for arg in sys.argv[1:] if arg.startswith("--candidate-version=")), "v4")
if CANDIDATE_VERSION not in {"v4", "v5", "v6", "v7", "v8", "v9"}:
    raise ValueError(f"unsupported comparison candidate: {CANDIDATE_VERSION}")
CANDIDATE_IMAGE = SCREENSHOTS / f"vc12_main_view_candidate_art_power_{CANDIDATE_VERSION}_six_floor_1280x720.png"
CANDIDATE_MANIFEST = SCREENSHOTS / f"vc12_main_view_candidate_art_power_{CANDIDATE_VERSION}_six_floor_1280x720_manifest.json"
OUTPUT = Path(__file__).resolve().parent / f"power_candidate_v3_{CANDIDATE_VERSION}_game_view_comparison.png"
MANIFEST = Path(__file__).resolve().parent / f"manifest_game_view_v3_{CANDIDATE_VERSION}_comparison.json"
POWER_REGION = (560, 400, 790, 510)
PANEL_SIZE = (POWER_REGION[2] - POWER_REGION[0], POWER_REGION[3] - POWER_REGION[1])
MARGIN = 12
GAP = 16
HEADER = 24


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_json(path: Path) -> dict:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict):
        raise ValueError(f"expected JSON object: {path}")
    return value


def main() -> None:
    v3_manifest = load_json(V3_MANIFEST)
    candidate_manifest = load_json(CANDIDATE_MANIFEST)
    for key in ("captureSizePx", "renderer", "componentsPreview", "floorMapping", "simulation", "placements"):
        left = v3_manifest.get(key)
        right = candidate_manifest.get(key)
        if key == "placements":
            left = [dict(record) for record in left]
            right = [dict(record) for record in right]
            for records in (left, right):
                for record in records:
                    if record.get("facilityId") == "power":
                        record.pop("sourceImage", None)
                        record.pop("sourceSha256", None)
        if left != right:
            raise ValueError(f"scene mismatch in {key}")
    if v3_manifest.get("powerCandidateVersion") != "v3" or candidate_manifest.get("powerCandidateVersion") != CANDIDATE_VERSION:
        raise ValueError("game screenshots do not contain the expected power candidates")
    if v3_manifest.get("runtimeAssetRegistryChanged") or candidate_manifest.get("runtimeAssetRegistryChanged"):
        raise ValueError("candidate review unexpectedly changed runtime assets")

    with Image.open(V3_IMAGE) as opened:
        v3 = opened.convert("RGB")
    with Image.open(CANDIDATE_IMAGE) as opened:
        candidate = opened.convert("RGB")
    if v3.size != (1280, 720) or candidate.size != v3.size:
        raise ValueError(f"unexpected screenshot dimensions: {v3.size}, {candidate.size}")
    difference = ImageChops.difference(v3, candidate)
    bbox = difference.getbbox()
    if bbox is None:
        raise ValueError(f"v3 and {CANDIDATE_VERSION} screenshots are pixel-identical")
    x0, y0, x1, y1 = bbox
    rx0, ry0, rx1, ry1 = POWER_REGION
    if x0 < rx0 or y0 < ry0 or x1 > rx1 or y1 > ry1:
        raise ValueError(f"changes escaped the power region: {bbox}")
    changed_pixels = sum(1 for pixel in difference.getdata() if pixel != (0, 0, 0))

    width = MARGIN * 2 + PANEL_SIZE[0] * 2 + GAP
    height = MARGIN * 2 + HEADER + PANEL_SIZE[1]
    canvas = Image.new("RGB", (width, height), "#f4f1ea")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()
    for index, (label, image) in enumerate((("v3 / same game scene", v3), (f"{CANDIDATE_VERSION} / same game scene", candidate))):
        x = MARGIN + index * (PANEL_SIZE[0] + GAP)
        y = MARGIN + HEADER
        draw.text((x, MARGIN + 4), label, fill="#263238", font=font)
        canvas.paste(image.crop(POWER_REGION), (x, y))
    canvas.save(OUTPUT, optimize=True)
    record = {
        "schemaVersion": 1,
        "purpose": f"VC-12 owner review; same main-game scene, power v3 versus {CANDIDATE_VERSION}; no asset acceptance implied",
        "status": "owner_review_pending",
        "sceneEquality": "same renderer, fixture, placements, floor mapping, simulation state, and runtime registry; only power candidate source differs",
        "powerRegionPx": list(POWER_REGION),
        "changedPixels": changed_pixels,
        "changedBoundingBox": list(bbox),
        "inputs": [
            {"image": V3_IMAGE.relative_to(PROJECT_ROOT).as_posix(), "imageSha256": sha256(V3_IMAGE), "manifest": V3_MANIFEST.relative_to(PROJECT_ROOT).as_posix(), "manifestSha256": sha256(V3_MANIFEST)},
            {"image": CANDIDATE_IMAGE.relative_to(PROJECT_ROOT).as_posix(), "imageSha256": sha256(CANDIDATE_IMAGE), "manifest": CANDIDATE_MANIFEST.relative_to(PROJECT_ROOT).as_posix(), "manifestSha256": sha256(CANDIDATE_MANIFEST)},
        ],
        "output": {"path": OUTPUT.name, "sizePx": [width, height], "sha256": sha256(OUTPUT)},
        "acceptance": "pending owner visual review, rights review, and runtime asset acceptance",
    }
    MANIFEST.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(record, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Compare v2 and v3 power candidates in the same six-floor game capture."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[5]
SCREENSHOTS = PROJECT_ROOT / "mockups" / "screenshots"
BASELINE_IMAGE = SCREENSHOTS / "vc12_main_view_candidate_art_six_floor_1280x720.png"
BASELINE_MANIFEST = SCREENSHOTS / "vc12_main_view_candidate_art_six_floor_1280x720_manifest.json"
CANDIDATE_IMAGE = SCREENSHOTS / "vc12_main_view_candidate_art_power_v3_six_floor_1280x720.png"
CANDIDATE_MANIFEST = SCREENSHOTS / "vc12_main_view_candidate_art_power_v3_six_floor_1280x720_manifest.json"
OUTPUT = Path(__file__).resolve().parent / "power_candidate_v2_v3_game_view_comparison.png"
MANIFEST = Path(__file__).resolve().parent / "manifest_game_view_comparison.json"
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


def assert_only_power_candidate_changed(baseline: dict, candidate: dict) -> None:
    for key in ("captureSizePx", "renderer", "componentsPreview", "floorMapping"):
        if baseline.get(key) != candidate.get(key):
            raise ValueError(f"scene mismatch in {key}: {baseline.get(key)!r} != {candidate.get(key)!r}")
    base_sim = baseline.get("simulation", {})
    next_sim = candidate.get("simulation", {})
    for key in ("seed", "timeMs", "speed", "floorCount", "facilityCount", "minFloor", "maxFloor"):
        if base_sim.get(key) != next_sim.get(key):
            raise ValueError(f"simulation mismatch in {key}: {base_sim.get(key)!r} != {next_sim.get(key)!r}")
    if next_sim.get("personCount", 0) != 0:
        raise ValueError("capture unexpectedly contains simulation people")
    base_records = baseline.get("placements", [])
    next_records = candidate.get("placements", [])
    if len(base_records) != len(next_records):
        raise ValueError("facility placement count changed")
    for left_record, right_record in zip(base_records, next_records, strict=True):
        left = dict(left_record)
        right = dict(right_record)
        if left.get("facilityId") == "power" and right.get("facilityId") == "power":
            for record in (left, right):
                record.pop("sourceImage", None)
                record.pop("sourceSha256", None)
        if left != right:
            raise ValueError(f"non-art facility placement changed: {left!r} != {right!r}")


def main() -> None:
    baseline_manifest = load_json(BASELINE_MANIFEST)
    candidate_manifest = load_json(CANDIDATE_MANIFEST)
    baseline_power = next((item for item in baseline_manifest.get("facilityCandidateAssets", []) if item.get("facilityId") == "power"), None)
    if baseline_power is None or not str(baseline_power.get("image", "")).endswith("power_flat_candidate_v2.png"):
        raise ValueError("baseline screenshot does not reference power candidate v2")
    if candidate_manifest.get("powerCandidateVersion") != "v3":
        raise ValueError("candidate screenshot is not tagged as power candidate v3")
    assert_only_power_candidate_changed(baseline_manifest, candidate_manifest)

    with Image.open(BASELINE_IMAGE) as opened:
        baseline = opened.convert("RGB")
    with Image.open(CANDIDATE_IMAGE) as opened:
        candidate = opened.convert("RGB")
    if baseline.size != (1280, 720) or candidate.size != baseline.size:
        raise ValueError(f"unexpected screenshot dimensions: {baseline.size}, {candidate.size}")

    difference = ImageChops.difference(baseline, candidate)
    changed_bbox = difference.getbbox()
    if changed_bbox is None:
        raise ValueError("v2 and v3 game captures are pixel-identical")
    x0, y0, x1, y1 = changed_bbox
    rx0, ry0, rx1, ry1 = POWER_REGION
    if x0 < rx0 or y0 < ry0 or x1 > rx1 or y1 > ry1:
        raise ValueError(f"pixel changes escaped the power facility review region: {changed_bbox}")

    changed_pixels = sum(1 for pixel in difference.getdata() if pixel != (0, 0, 0))
    width = MARGIN * 2 + PANEL_SIZE[0] * 2 + GAP
    height = MARGIN * 2 + HEADER + PANEL_SIZE[1]
    canvas = Image.new("RGB", (width, height), "#f4f1ea")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()
    labels = [("v2 baseline / same game scene", baseline), ("v3 candidate / same game scene", candidate)]
    input_records = []
    for index, (label, image) in enumerate(labels):
        x = MARGIN + index * (PANEL_SIZE[0] + GAP)
        y = MARGIN + HEADER
        draw.text((x, MARGIN + 4), label, fill="#263238", font=font)
        canvas.paste(image.crop(POWER_REGION), (x, y))
        source_path = BASELINE_IMAGE if index == 0 else CANDIDATE_IMAGE
        source_manifest_path = BASELINE_MANIFEST if index == 0 else CANDIDATE_MANIFEST
        input_records.append({
            "image": source_path.relative_to(PROJECT_ROOT).as_posix(),
            "imageSha256": sha256(source_path),
            "manifest": source_manifest_path.relative_to(PROJECT_ROOT).as_posix(),
            "manifestSha256": sha256(source_manifest_path),
            "candidateVersion": "v2" if index == 0 else "v3",
        })
    canvas.save(OUTPUT, optimize=True)

    result = {
        "schemaVersion": 1,
        "purpose": "VC-12 power v2/v3 comparison inside identical main-game six-floor capture; review only",
        "status": "candidate_review_only_not_approved",
        "cropRegionPx": list(POWER_REGION),
        "comparisonScale": "native screenshot pixels; no resize",
        "sceneEqualityChecks": ["captureSizePx", "renderer", "componentsPreview", "floorMapping", "simulation", "facility placements except power source image"],
        "pixelDifference": {"bboxPx": list(changed_bbox), "changedPixelCount": changed_pixels, "containedWithinPowerRegion": True},
        "inputs": input_records,
        "output": {"image": OUTPUT.name, "sizePx": [width, height], "sha256": sha256(OUTPUT)},
        "acceptance": "visual style and distribution rights remain pending; no runtime adoption implied",
    }
    MANIFEST.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"output": str(OUTPUT), "manifest": str(MANIFEST), "pixelDifference": result["pixelDifference"]}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

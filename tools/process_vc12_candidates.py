"""Prepare a visual-only 1x/3x3 review sheet from VC-12 ComfyUI outputs.

Outputs stay under artifacts/vc12_review. This script does not create runtime
manifests and does not make generated artwork an approved game asset.
"""
from __future__ import annotations

import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageStat

ROOT = Path(__file__).resolve().parents[1]
REVIEW_DIR = ROOT / "artifacts" / "vc12_review"
OUTPUT_DIR = REVIEW_DIR / "normalized"


def remove_connected_white(image: Image.Image, threshold: int = 20) -> Image.Image:
    image = image.convert("RGBA")
    draw = ImageDraw.Draw(image)
    points = set()
    width, height = image.size
    points.update((x, 0) for x in range(width))
    points.update((x, height - 1) for x in range(width))
    points.update((0, y) for y in range(height))
    points.update((width - 1, y) for y in range(height))
    for point in points:
        color = image.getpixel(point)
        if color[3] > 0 and min(color[:3]) >= 238 and max(color[:3]) - min(color[:3]) <= 18:
            ImageDraw.floodfill(image, point, (255, 255, 255, 0), thresh=threshold)
    return image


def row_edge_scores(image: Image.Image) -> list[tuple[int, float]]:
    gray = image.convert("L")
    width, height = gray.size
    x1, x2 = int(width * 0.10), int(width * 0.90)
    first = max(1, int(height * 0.68))
    last = min(height - 1, int(height * 0.91))
    scores = []
    for y in range(first, last):
        a = gray.crop((x1, y - 1, x2, y))
        b = gray.crop((x1, y, x2, y + 1))
        scores.append((y, ImageStat.Stat(Image.frombytes("L", (x2 - x1, 1), bytes(
            abs(a.getpixel((x, 0)) - b.getpixel((x, 0))) for x in range(x2 - x1)
        ))).mean[0]))
    return scores


def floor_baseline(image: Image.Image) -> int:
    scores = row_edge_scores(image)
    if not scores:
        return round(image.height * 0.72)
    maximum = max(score for _, score in scores)
    threshold = max(2.0, maximum * 0.35)
    candidates = [y for y, score in scores if score >= threshold]
    return candidates[0] if candidates else max(scores, key=lambda item: item[1])[0]


def normalize(record: dict) -> Path:
    source = REVIEW_DIR / record["rawFile"]
    target_width, target_height = record["targetSize"]
    if not source.is_file():
        raise FileNotFoundError(source)
    image = Image.open(source)
    baseline = floor_baseline(image)
    image = remove_connected_white(image)
    image = image.resize((target_width, target_height), Image.Resampling.LANCZOS)
    baseline_at_target = round(baseline * target_height / record["renderSize"][1])
    offset = 144 - baseline_at_target
    canvas = Image.new("RGBA", (target_width, target_height), (0, 0, 0, 0))
    canvas.alpha_composite(image, (0, offset))
    destination = OUTPUT_DIR / f"{record['id']}_candidate_s{record['seed']}.png"
    destination.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(destination)
    record["normalizedFile"] = destination.relative_to(REVIEW_DIR).as_posix()
    record["floorBaselineRawPx"] = baseline
    record["floorBaselineTargetPx"] = 144
    record["verticalOffsetTargetPx"] = offset
    return destination


def make_contact_sheet(records: list[dict], seed: int) -> None:
    panel_w, panel_h = 640, 225
    sheet = Image.new("RGB", (panel_w * 2, panel_h * 4), (31, 43, 57))
    draw = ImageDraw.Draw(sheet)
    for index, record in enumerate(records):
        path = REVIEW_DIR / record["normalizedFile"]
        image = Image.open(path).convert("RGBA")
        preview = Image.new("RGBA", image.size, (230, 235, 240, 255))
        preview.alpha_composite(image)
        preview.thumbnail((panel_w - 24, 160), Image.Resampling.LANCZOS)
        x = (index % 2) * panel_w + 12
        y = (index // 2) * panel_h + 50
        draw.text((x, (index // 2) * panel_h + 12), f"{record['id']}  {record['targetSize'][0]}x{record['targetSize'][1]}", fill=(245, 248, 252))
        sheet.paste(preview.convert("RGB"), (x, y))
    sheet.save(REVIEW_DIR / f"vc12_normalized_candidates_s{seed}.png")


def make_three_by_three(records: list[dict]) -> None:
    by_id = {record["id"]: record for record in records}
    row_ids = ["lobby", "office", "apartment"]
    row_widths = [by_id[value]["targetSize"][0] for value in row_ids]
    elevator_width = by_id["elevator_standard"]["targetSize"][0]
    width, height = sum(row_widths) + elevator_width, 3 * 160
    scene = Image.new("RGBA", (width, height), (240, 243, 246, 255))
    # The review includes three neighboring facilities on three consecutive
    # floors. The same generated panels repeat to reveal seam and baseline drift.
    for floor in range(3):
        x = 0
        y = floor * 160
        for identifier, item_width in zip(row_ids, row_widths):
            asset = Image.open(REVIEW_DIR / by_id[identifier]["normalizedFile"]).convert("RGBA")
            scene.alpha_composite(asset, (x, y))
            x += item_width
        elevator = Image.open(REVIEW_DIR / by_id["elevator_standard"]["normalizedFile"]).convert("RGBA")
        scene.alpha_composite(elevator, (x, y))

    # The requested Koharu-Rikka coordinator portrait is included only as the
    # person scale reference for this local review. It is not a crowd sprite.
    character_path = ROOT / "assets" / "characters" / "koharu_rikka" / "full_front.png"
    character = Image.open(character_path).convert("RGBA")
    bounds = character.getchannel("A").getbbox()
    if bounds:
        character = character.crop(bounds)
        character.thumbnail((128, 72), Image.Resampling.LANCZOS)
        foot_y = 2 * 160 + 144
        scene.alpha_composite(character, (24, foot_y - character.height))
    scene.save(REVIEW_DIR / "vc12_3x3_candidate_check.png")


def main() -> int:
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", type=Path, help="candidate_manifest_sNNNNNN.json (default: newest manifest)")
    args = parser.parse_args()
    manifests = sorted(REVIEW_DIR.glob("candidate_manifest_s*.json"))
    if args.manifest is not None:
        manifest_path = args.manifest if args.manifest.is_absolute() else REVIEW_DIR / args.manifest
    elif manifests:
        manifest_path = manifests[-1]
    else:
        print("No candidate manifests found", file=sys.stderr)
        return 2
    if not manifest_path.is_file():
        print(f"Candidate manifest not found: {manifest_path}", file=sys.stderr)
        return 2
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    records = manifest["assets"]
    try:
        for record in records:
            path = normalize(record)
            print(f"normalized {record['id']} -> {path}", flush=True)
        make_contact_sheet(records, manifest["assets"][0]["seed"])
        if {record["id"] for record in records}.issuperset({"lobby", "office", "apartment", "elevator_standard"}):
            make_three_by_three(records)
        manifest["normalization"] = "background flood removal, 2x Lanczos downsample, floor baseline row analysis and vertical alignment to y=144; review-only"
        manifest["approval"] = "pending visual review"
        manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        return 0
    except (OSError, KeyError, ValueError, json.JSONDecodeError) as error:
        print(f"Candidate processing failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

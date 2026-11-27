#!/usr/bin/env python3
"""Assemble a compact, same-scale review sheet for five facility candidates."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[0]
PROJECT_ROOT = HERE.parents[3]
ROOMS = ("lobby", "office", "apartment", "convenience", "cafe")
LABELS = {
    "lobby": "Lobby",
    "office": "Office",
    "apartment": "Apartment",
    "convenience": "Convenience store",
    "cafe": "Cafe",
}
OUTPUT = HERE / "flat_facility_candidates_contact_sheet.png"
MANIFEST = HERE / "flat_facility_candidates_contact_sheet_manifest.json"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def image_paths(room_id: str) -> tuple[Path, Path]:
    current = ROOT / f"{room_id}_method_a.png"
    if room_id == "lobby":
        candidate = ROOT / "lobby_flat_candidate_v2" / "lobby_flat_candidate_v2.png"
    else:
        candidate = HERE / f"{room_id}_flat_candidate_v1.png"
    return current, candidate


def main() -> None:
    font = ImageFont.load_default()
    images: dict[str, tuple[Image.Image, Image.Image]] = {}
    widths: dict[str, int] = {}
    max_room_width = 0
    for room_id in ROOMS:
        current_path, candidate_path = image_paths(room_id)
        current = Image.open(current_path).convert("RGB")
        candidate = Image.open(candidate_path).convert("RGB")
        runtime = json.loads((PROJECT_ROOT / "data" / "facilities" / f"{room_id}.json").read_text(encoding="utf-8"))
        expected = (runtime["widthCells"] * 128, runtime["heightFloors"] * 160)
        if current.size != expected or candidate.size != expected:
            raise ValueError(f"{room_id} preview dimensions {current.size}/{candidate.size}, runtime expects {expected}")
        images[room_id] = (current, candidate)
        widths[room_id] = expected[0]
        max_room_width = max(max_room_width, expected[0])

    header_height = 54
    label_height = 24
    room_height = 160
    gap = 10
    sheet = Image.new("RGB", (max_room_width * 2, header_height + len(ROOMS) * (label_height + room_height + gap) - gap), "#f4f1ea")
    draw = ImageDraw.Draw(sheet)
    draw.text((16, 8), "VC-12 Representative facility candidates", fill="#1d2b31", font=font)
    draw.text((16, 27), "Original method A", fill="#263238", font=font)
    draw.text((max_room_width + 16, 27), "Flat 2D candidate (no facility LoRA)", fill="#263238", font=font)

    rows = []
    y = header_height
    for room_id in ROOMS:
        current, candidate = images[room_id]
        current_path, candidate_path = image_paths(room_id)
        width = widths[room_id]
        left = (max_room_width - width) // 2
        draw.text((left, y + 4), LABELS[room_id], fill="#263238", font=font)
        draw.text((max_room_width + left, y + 4), LABELS[room_id], fill="#263238", font=font)
        image_y = y + label_height
        sheet.paste(current, (left, image_y))
        sheet.paste(candidate, (max_room_width + left, image_y))
        rows.append(
            {
                "id": room_id,
                "sizePx": [width, room_height],
                "current": {"path": current_path.relative_to(ROOT).as_posix(), "sha256": sha256(current_path)},
                "flatCandidate": {
                    "path": candidate_path.relative_to(ROOT).as_posix(),
                    "sha256": sha256(candidate_path),
                    "candidateManifest": (
                        "lobby_flat_candidate_v2/manifest.json" if room_id == "lobby"
                        else f"flat_facility_candidates/{room_id}_flat_candidate_v1_manifest.json"
                    ),
                },
                "rowY": y,
            }
        )
        y += label_height + room_height + gap

    sheet.save(OUTPUT, optimize=True)
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 five-facility art candidate review only; not runtime or style approval",
        "status": "candidate_review_only",
        "tool": "Pillow contact sheet assembly from saved previews",
        "sizePx": list(sheet.size),
        "outputSha256": sha256(OUTPUT),
        "columnHeaders": ["Original method A", "Flat 2D candidate (no facility LoRA)"],
        "rows": rows,
        "limitations": [
            "Compares saved previews at each facility's runtime-definition pixel dimensions; the facility rows have different widths.",
            "Not a Godot viewport screenshot or runtime asset acceptance.",
            "Facility art style, source rights, foreground/night/closed layers remain unaccepted.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS contact sheet {sheet.width}x{sheet.height}; five runtime-sized rows")


if __name__ == "__main__":
    main()

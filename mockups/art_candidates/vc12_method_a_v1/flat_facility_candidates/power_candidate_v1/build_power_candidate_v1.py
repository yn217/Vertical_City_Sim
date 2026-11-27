#!/usr/bin/env python3
"""Build a review-only power facility preview from a ChatGPT ImageGen sheet."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw


OUT = Path(__file__).resolve().parent
PROJECT_ROOT = Path(__file__).resolve().parents[5]
SOURCE = OUT / "power_equipment_flat_candidate_v1.png"
OUTPUT = OUT / "power_flat_candidate_v1.png"
MANIFEST = OUT / "manifest.json"
TARGET_SIZE = (512, 160)
GENERATION_OUTPUT = (
    "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
    "exec-fdc369c4-0ebd-4e89-92da-23113a11431c.png"
)
INPUT_REFERENCE = (
    "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
    "exec-d26f01ed-3763-46a6-8c92-014e293fa4ed.png"
)
PROMPT = (
    "Use case: stylized-concept\n"
    "Asset type: review-only transparent furniture sheet for a flat 2D management simulation game.\n"
    "Input image: Image 1 is the equipment subject and layout reference. Preserve the visible categories and shared baseline: two switchgear cabinets, one central transformer, and the overhead cable tray.\n"
    "Primary request: redraw the equipment in a clearly front-facing, flat 2D illustration style. Simplify the forms into clean color planes with crisp consistent outlines and very few interior details; remove metallic photorealistic shading, 3D bevels, gradients, specular highlights, and texture. Make it read as a polished hand-drawn game sprite at small size.\n"
    "Composition/framing: keep the same horizontal lineup, no perspective, objects fully visible, transparent background.\n"
    "Color palette: restrained light warm-gray cabinet faces, medium-gray outlines, cool-gray transformer, small safety-yellow accents, dark simple control panels.\n"
    "Constraints: preserve the three equipment categories and overall lineup. Do not add room walls, background, floor slab, labels, text, logos, people, shadows, or watermark."
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    definition_path = PROJECT_ROOT / "data" / "facilities" / "power.json"
    definition = json.loads(definition_path.read_text(encoding="utf-8"))
    expected_size = [definition["widthCells"] * 128, definition["heightFloors"] * 160]
    if expected_size != list(TARGET_SIZE):
        raise ValueError(f"power runtime size mismatch: {expected_size}")

    entrance = definition["entrances"][0]
    entrance_anchor = [entrance["xOffsetCells"] * 128, 144 - entrance["floorOffset"] * 160]
    if entrance_anchor != [64.0, 144.0]:
        raise ValueError(f"power entrance anchor mismatch: {entrance_anchor}")

    with Image.open(SOURCE) as opened:
        source = opened.convert("RGBA")
    alpha = source.getchannel("A")
    visible = alpha.point(lambda value: 255 if value > 8 else 0).getbbox()
    if visible is None:
        raise ValueError("power source sheet has no visible pixels")
    equipment = source.crop(visible)

    canvas = Image.new("RGBA", TARGET_SIZE, (245, 241, 233, 255))
    draw = ImageDraw.Draw(canvas)
    # Keep the fixed building shell separate from the generated equipment.
    draw.rectangle((0, 0, 511, 7), fill="#d1c7b9")
    draw.rectangle((0, 8, 511, 143), fill="#e4e0d8")
    draw.rectangle((0, 8, 4, 143), fill="#c3b8a8")
    draw.rectangle((507, 8, 511, 143), fill="#c3b8a8")
    for x in (128, 256, 384):
        draw.rectangle((x, 8, x + 4, 143), fill="#c3b8a8")
        draw.line((x + 6, 12, x + 6, 143), fill="#eee9df", width=1)
    draw.rectangle((45, 108, 82, 143), fill="#d9e7e5", outline="#596b70", width=2)
    draw.line((63, 109, 63, 142), fill="#829396", width=1)
    draw.rectangle((0, 144, 511, 159), fill="#87979b")
    draw.rectangle((0, 144, 511, 145), fill="#43545b")
    for x in (128, 256, 384):
        draw.line((x, 146, x, 159), fill="#697a7e", width=1)

    target_box = (96, 8, 504, 144)
    target_width = target_box[2] - target_box[0]
    target_height = target_box[3] - target_box[1]
    scale = min(target_width / equipment.width, target_height / equipment.height)
    rendered_size = (
        max(1, round(equipment.width * scale)),
        max(1, round(equipment.height * scale)),
    )
    equipment = equipment.resize(rendered_size, Image.Resampling.LANCZOS)
    paste_x = target_box[0] + (target_width - rendered_size[0]) // 2
    paste_y = target_box[3] - rendered_size[1]
    canvas.alpha_composite(equipment, (paste_x, paste_y))
    canvas.convert("RGB").save(OUTPUT, optimize=True)

    preview = Image.open(OUTPUT).convert("RGBA")
    entrance_crop = preview.crop((0, 0, 96, 144)).getchannel("A")
    floor_crop = preview.crop((0, 144, 512, 160)).getchannel("A")
    geometry = {
        "sizePx": list(preview.size),
        "runtimeDerivedSizePx": expected_size,
        "entranceAnchorPx": entrance_anchor,
        "floorLineY": 144,
        "entranceRegionOpaquePixels": sum(value == 255 for value in entrance_crop.tobytes()),
        "floorRegionOpaquePixels": sum(value == 255 for value in floor_crop.tobytes()),
        "equipmentCropSourcePx": list(visible),
        "equipmentRenderedSizePx": list(rendered_size),
        "equipmentTargetBoxPx": list(target_box),
    }
    if preview.size != TARGET_SIZE:
        raise ValueError(f"unexpected preview size: {preview.size}")
    if geometry["entranceRegionOpaquePixels"] == 0 or geometry["floorRegionOpaquePixels"] == 0:
        raise ValueError("fixed entry/floor shell is missing")

    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 power facility flat 2D candidate review only; not runtime art or approval",
        "status": "candidate_review_only",
        "facilityId": "power",
        "generationTool": "ChatGPT ImageGen built-in",
        "facilityLoRA": "none",
        "generationPrompt": PROMPT,
        "generationOutputPath": GENERATION_OUTPUT,
        "inputReference": {
            "path": INPUT_REFERENCE,
            "role": "initial ChatGPT ImageGen equipment-sheet result, edited to a flatter 2D presentation",
            "sha256": sha256(Path(INPUT_REFERENCE)) if Path(INPUT_REFERENCE).exists() else "source file retained outside repository; hash unavailable in this environment",
        },
        "sourceImage": {
            "path": SOURCE.name,
            "sizePx": list(source.size),
            "mode": "RGBA",
            "sha256": sha256(SOURCE),
            "alphaExtrema": list(source.getchannel("A").getextrema()),
            "visibleBoundsThreshold8Px": list(visible),
        },
        "renderer": "fixed power-room wall, doorway, and floor shell plus uniformly scaled transparent equipment crop",
        "runtimeDefinitionCrosscheck": {
            "path": "data/facilities/power.json",
            "previewSizePx": list(TARGET_SIZE),
            "runtimeDerivedSizePx": expected_size,
            "previewEntranceAnchorPx": {"x": 64, "y": 144},
            "runtimeDerivedEntranceAnchorPx": {"x": 64.0, "y": 144.0},
        },
        "geometryInspection": geometry,
        "outputs": {OUTPUT.name: {"sizePx": list(TARGET_SIZE), "sha256": sha256(OUTPUT)}},
        "rightsStatus": "not_approved_for_distribution",
        "imageAcceptance": "pending_owner_visual_review",
        "limitations": [
            "This is a generated review candidate, not an approved asset or runtime registration.",
            "The generated equipment uses visible tonal shading; strict style consistency with other facility candidates remains pending visual review.",
            "Entrance and floor checks validate the composed image only; they do not establish gameplay connectivity or semantic furniture masks.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"preview": str(OUTPUT), "manifest": str(MANIFEST), "geometry": geometry}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

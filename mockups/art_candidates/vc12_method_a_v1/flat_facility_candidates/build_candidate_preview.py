#!/usr/bin/env python3
"""Render isolated flat facility-art candidates through the existing shell."""

from __future__ import annotations

import base64
import hashlib
import json
import sys
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(__file__).resolve().parent
PROJECT_ROOT = ROOT.parents[2]
sys.path.insert(0, str(ROOT))

from build_previews import LAYOUTS, TARGETS, render_room

# Candidate-sheet crops are independent of the accepted source sheets. The
# destination boxes remain the existing method-A furniture placement guides.
CANDIDATE_LAYOUTS = {
    "office": [
        ((50, 90, 680, 410), (112, 77, 230, 67)),
        ((1260, 160, 220, 360), (365, 87, 74, 57)),
        ((70, 590, 610, 380), (494, 92, 185, 52)),
    ],
    "apartment": [
        ((30, 140, 510, 285), (108, 81, 143, 63)),
        ((980, 135, 520, 310), (260, 81, 145, 63)),
        ((20, 535, 520, 440), (420, 78, 105, 66)),
        ((565, 555, 530, 430), (520, 82, 100, 62)),
    ],
    "convenience": [
        ((32, 35, 620, 575), (105, 76, 112, 68)),
        ((1125, 65, 390, 550), (370, 76, 92, 68)),
        ((220, 635, 720, 370), (230, 88, 125, 56)),
    ],
    "cafe": [
        ((20, 120, 710, 425), (105, 76, 195, 68)),
        ((720, 150, 360, 405), (320, 84, 84, 60)),
        ((15, 635, 1045, 370), (420, 82, 165, 62)),
        ((1285, 595, 230, 400), (580, 96, 48, 48)),
    ],
}

PROMPTS = {
    "office": "Create a new isolated office furniture sprite sheet for a 2D management simulation. Canvas 3:2 landscape with transparent background. Six separated groups: (1) one long warm oak office desk with two teal swivel chairs, two blank dark monitors, books and pencil cup; (2) one shorter matching desk with one chair, one blank monitor, books and pencil cup; (3) cream two-drawer filing cabinet; (4) small meeting table with four teal chairs; (5) simple potted green indoor plant; (6) framed abstract teal-and-cream geometric print with no text. Arrange desk groups upper-left, cabinet upper-right, meeting group lower-left, plant lower-middle, framed print lower-right. Generous transparent gaps; no overlap. Strict front elevation, orthographic, clean flat 2D game illustration, bold consistent dark outlines, solid muted wood, teal, cream and navy fills, minimal cel shading. No wall/floor, glow, shadow, gradient, blur, texture, 3D, people, text, logo or watermark.",
    "apartment": "Create a new isolated apartment furniture sprite sheet for a 2D management simulation. Canvas 3:2 landscape with transparent background. Six separate groups: a cream two-seat sofa with muted navy and sage cushions; one low oval wooden coffee table; a compact wooden dining table with two matching chairs; a straight-on kitchenette with sink, stovetop, oven and refrigerator; a front-facing double bed with cream pillows and teal/navy bedding; a tall simple two-door wooden wardrobe. Arrange sofa, coffee table and dining set across upper row; kitchenette, bed and wardrobe across lower row. Generous transparent gaps, no overlap. Front elevation, orthographic, clean flat 2D game illustration, crisp consistent dark outlines, solid muted warm wood/cream/teal/navy fills, minimal cel shading. No wall/floor, glow, shadows, gradients, blur, texture, 3D, people, text, logos or watermark.",
    "convenience": "Create a new isolated convenience-store furniture sprite sheet for a 2D management simulation. Wide 3:2 landscape canvas with transparent background. Five groups: a tall four-door glass refrigerated drink cabinet with simple blank bottles and cartons; a shorter two-door glass refrigerated deli case with blank packages; a tall wooden snack shelf with plain colorful unlabelled bags and boxes; a straight-on checkout counter with blank dark monitor and a few plain packages; one simple potted green plant. Arrange two coolers along top-left and top-center, snack shelf top-right, checkout lower-left/center, plant lower-right. Generous transparent gaps, no overlap. Front elevation, orthographic, clean flat 2D game art, crisp dark outlines, solid muted teal/navy/cream/wood fills, minimal cel shading. No wall/floor, glow, shadows, gradients, blur, texture, photographic detail, 3D, people, labels, logos or watermark.",
    "cafe": "Create a new isolated cafe furniture sprite sheet for a 2D management simulation. Landscape 3:2 with transparent background. Reusable groups, front-facing: wide cafe counter with espresso machine, grinder, cups, faucet and plain containers; glass pastry display with simple pastries; wall shelf with cups, plates, books and a small trailing plant; small round table with one vase; small square table with one vase; four wooden cafe chairs with teal seats; two pendant lamps; one potted leafy plant. Arrange counter upper-left, pastry case upper-middle, shelf upper-right; tables and chairs lower-left/center; lamps lower-right-center; plant far lower-right. Generous gaps and no overlap. Strict front elevation, clean flat 2D vector-like art, crisp dark outlines, solid muted wood, teal, cream and navy fills, restrained cel shading. No wall/floor, no people, no text, logos, glow, shadows, gradients, blur, texture or 3D.",
}

GENERATION_OUTPUTS = {
    "office": "exec-9c66fe30-5577-4ea8-ba47-4b811770a3ba.png",
    "apartment": "exec-2ae28887-13b3-44a7-bd40-eeda6a4719ce.png",
    "convenience": "exec-d65734ce-7168-419d-87a5-ac84c9f78b24.png",
    "cafe": "exec-ae79abf0-ba12-4f11-8a44-d6fc0df52587.png",
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def inspect_projected_alpha(sheet: Image.Image, room_id: str) -> dict:
    """Project source alpha through the candidate crop/placement guides."""
    width, height = TARGETS[room_id]
    projected = Image.new("L", (width, height), 0)
    source_alpha = sheet.convert("RGBA").getchannel("A")
    for source_box, target_box in CANDIDATE_LAYOUTS[room_id]:
        sx, sy, sw, sh = source_box
        tx, ty, tw, th = target_box
        crop = source_alpha.crop((sx, sy, sx + sw, sy + sh))
        scale = min(tw / sw, th / sh)
        rendered_width = max(1, round(sw * scale))
        rendered_height = max(1, round(sh * scale))
        rendered = crop.resize((rendered_width, rendered_height), Image.Resampling.LANCZOS)
        x = round(tx + (tw - rendered_width) / 2)
        y = round(ty + th - rendered_height)
        projected.paste(rendered, (x, y))

    entrance_reservation = projected.crop((0, 0, min(96, width), min(144, height)))
    door_frame = projected.crop((45, 108, min(83, width), min(144, height)))
    floor_region = projected.crop((0, min(144, height), width, height))
    alpha_pixels = projected.tobytes()
    report = {
        "projectedFurnitureAlphaPixels": sum(value > 0 for value in alpha_pixels),
        "projectedFurnitureBoundsPx": list(projected.getbbox()) if projected.getbbox() else None,
        "entranceReservationAlphaPixelsX0To95": sum(value > 0 for value in entrance_reservation.tobytes()),
        "doorFrameAlphaPixels": sum(value > 0 for value in door_frame.tobytes()),
        "floorSlabAlphaPixelsY144AndBelow": sum(value > 0 for value in floor_region.tobytes()),
        "floorTopY": 144,
        "entranceAnchorPx": {"x": 64, "y": 144},
    }
    if report["entranceReservationAlphaPixelsX0To95"] or report["doorFrameAlphaPixels"]:
        raise ValueError(f"candidate furniture overlaps the entrance reservation: {room_id}: {report}")
    if report["floorSlabAlphaPixelsY144AndBelow"]:
        raise ValueError(f"candidate furniture overlaps the floor slab: {room_id}: {report}")
    return report


def render_candidate(room_id: str) -> dict:
    sheet = OUT / f"{room_id}_furniture_flat_candidate_v1.png"
    svg_path = OUT / f"{room_id}_flat_candidate_v1.svg"
    png_path = OUT / f"{room_id}_flat_candidate_v1.png"
    comparison_path = OUT / f"{room_id}_flat_candidate_v1_comparison.png"
    manifest_path = OUT / f"{room_id}_flat_candidate_v1_manifest.json"

    previous = LAYOUTS[room_id]
    LAYOUTS[room_id] = CANDIDATE_LAYOUTS[room_id]
    try:
        width, height = TARGETS[room_id]
        svg, room_meta = render_room(room_id, width, height, sheet)
    finally:
        LAYOUTS[room_id] = previous
    svg_path.write_text(svg + "\n", encoding="utf-8")
    embedded = "data:image/png;base64," + base64.b64encode(sheet.read_bytes()).decode("ascii")
    cairosvg.svg2png(
        bytestring=svg.replace(f'href="{sheet.name}"', f'href="{embedded}"').encode("utf-8"),
        write_to=str(png_path),
        output_width=width,
        output_height=height,
    )

    with Image.open(sheet) as source:
        source_rgba = source.convert("RGBA")
        alpha = source_rgba.getchannel("A")
        alpha_values = alpha.tobytes()
        alpha_meta = {
            "extrema": list(alpha.getextrema()),
            "transparentPixels": sum(value == 0 for value in alpha_values),
            "partialAlphaPixels": sum(0 < value < 255 for value in alpha_values),
            "opaquePixels": sum(value == 255 for value in alpha_values),
        }
        source_meta = {
            "path": sheet.name,
            "sizePx": list(source.size),
            "mode": source.mode,
            "sha256": sha256(sheet),
            "alpha": alpha_meta,
        }
        clearance = inspect_projected_alpha(source_rgba, room_id)
    runtime_definition = json.loads((PROJECT_ROOT / "data" / "facilities" / f"{room_id}.json").read_text(encoding="utf-8"))
    runtime_size = [runtime_definition["widthCells"] * 128, runtime_definition["heightFloors"] * 160]
    if runtime_size != list(TARGETS[room_id]):
        raise ValueError(f"preview size {TARGETS[room_id]} does not match runtime {room_id} size {runtime_size}")
    runtime_entrance = runtime_definition["entrances"][0]
    runtime_anchor = {
        "x": runtime_entrance["xOffsetCells"] * 128,
        "y": 144 - runtime_entrance["floorOffset"] * 160,
    }
    if runtime_anchor != {"x": 64, "y": 144}:
        raise ValueError(f"preview shell anchor does not match runtime {room_id} entrance {runtime_anchor}")
    with Image.open(png_path) as candidate, Image.open(ROOT / f"{room_id}_method_a.png") as original:
        if candidate.size != TARGETS[room_id]:
            raise ValueError(f"unexpected preview size: {candidate.size}")
        scale = 2
        panel = Image.new("RGB", (width * scale, height * scale + 34), "#f4f1ea")
        draw = ImageDraw.Draw(panel)
        font = ImageFont.load_default()
        draw.text((8, 9), "current method A", fill="#263238", font=font)
        draw.text((width + 8, 9), "flat candidate v1", fill="#263238", font=font)
        panel.paste(original.convert("RGB").resize((width, height), Image.Resampling.NEAREST), (0, 34))
        panel.paste(candidate.convert("RGB").resize((width, height), Image.Resampling.NEAREST), (width, 34))
        panel.save(comparison_path, optimize=True)

    manifest = {
        "schemaVersion": 1,
        "purpose": f"VC-12 {room_id} flat facility-art candidate review; not runtime art or approval",
        "status": "candidate_review_only",
        "generationTool": "ChatGPT ImageGen",
        "facilityLoRA": "none",
        "generationPrompt": PROMPTS[room_id],
        "generationOutputPath": f"C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/{GENERATION_OUTPUTS[room_id]}",
        "sourceImage": source_meta,
        "renderer": "existing fixed SVG shell and candidate-only crops",
        "runtimeDefinitionCrosscheck": {
            "path": f"data/facilities/{room_id}.json",
            "previewSizePx": [width, height],
            "runtimeDerivedSizePx": runtime_size,
            "previewEntranceAnchorPx": {"x": 64, "y": 144},
            "runtimeDerivedEntranceAnchorPx": runtime_anchor,
        },
        "layout": room_meta["layout"],
        "projectedGeometryInspection": clearance,
        "outputs": {
            png_path.name: {"sizePx": [width, height], "sha256": sha256(png_path)},
            comparison_path.name: {"sha256": sha256(comparison_path)},
            svg_path.name: {"sha256": sha256(svg_path)},
        },
        "limitations": [
            "Generated illustration contains semi-transparent antialiased/soft-edge pixels; alpha and visual style need review.",
            "Only the furniture groups selected by this candidate layout appear in the room preview.",
            "No runtime registration, art-style approval, rights acceptance, or VC-12 acceptance is implied.",
        ],
        "rightsStatus": "unreviewed for distribution; generated with no facility LoRA; candidate only",
    }
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return {"preview": str(png_path), "comparison": str(comparison_path), "manifest": str(manifest_path)}


if __name__ == "__main__":
    results = {room_id: render_candidate(room_id) for room_id in CANDIDATE_LAYOUTS}
    print(json.dumps(results, ensure_ascii=False, indent=2))

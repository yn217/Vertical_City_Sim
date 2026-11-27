#!/usr/bin/env python3
"""Build a review-only power facility preview from a ChatGPT ImageGen sheet."""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw


OUT = Path(__file__).resolve().parent
PROJECT_ROOT = Path(__file__).resolve().parents[5]
VERSION = next((arg.split("=", 1)[1] for arg in sys.argv[1:] if arg.startswith("--version=")), None)
if VERSION is None:
    VERSION = "v9" if "--v9" in sys.argv else ("v8" if "--v8" in sys.argv else ("v7" if "--v7" in sys.argv else ("v6" if "--v6" in sys.argv else ("v5" if "--v5" in sys.argv else ("v4" if "--v4" in sys.argv else ("v3" if "--v3" in sys.argv else ("v2" if "--v2" in sys.argv else "v1")))))))
if VERSION not in {"v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8", "v9"}:
    raise ValueError(f"unsupported candidate version: {VERSION}")
SOURCE = OUT / f"power_equipment_flat_candidate_{VERSION}.png"
OUTPUT = OUT / f"power_flat_candidate_{VERSION}.png"
MANIFEST = OUT / ("manifest.json" if VERSION == "v1" else f"manifest_{VERSION}.json")
TARGET_SIZE = (512, 160)
GENERATION_OUTPUTS = {
    "v1": (
    "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
    "exec-fdc369c4-0ebd-4e89-92da-23113a11431c.png"
    ),
    "v2": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-7ed2ef21-8796-4f26-a994-76b4943cde02.png"
    ),
    "v3": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-2bae4a02-c4b9-4ec6-a35d-26398c587147.png"
    ),
    "v4": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-ff9ef2ed-43d2-455b-b913-edd50f94a918.png"
    ),
    "v5": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-a8266ab6-aa44-44f7-a775-cd9a07a3340e.png"
    ),
    "v6": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-69d4b0ba-9162-4734-a0ba-a1a88d0b0def.png"
    ),
    "v7": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-ce8f6c9f-1fbb-4cee-8f20-6b3e578856ec.png"
    ),
    "v8": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-19c2931d-2ab3-470d-8c5c-f02583889e9d.png"
    ),
    "v9": (
        "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
        "exec-37fb4f5a-4e57-4716-813f-639e03d7f0a7.png"
    ),
}
INPUT_REFERENCES = {
    "v1": [(
    "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/"
    "exec-d26f01ed-3763-46a6-8c92-014e293fa4ed.png",
    "initial ChatGPT ImageGen equipment-sheet result, edited to a flatter 2D presentation",
    )],
    "v2": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png", "visual style reference only: right-column Flat 2D candidate art"),
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v1.png", "equipment content reference: switchgear, transformer, and cable tray"),
    ],
    "v3": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png", "visual style reference only: existing Flat 2D facility candidates"),
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v3_input.png", "image-edit input: preserve the power equipment layout while flattening the fills"),
    ],
    "v4": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v3.png", "image-edit reference: preserve the power equipment layout while simplifying the flat fills"),
    ],
    "v5": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png", "visual style reference only: use the right-column flat facility art"),
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v4.png", "image-edit content reference: preserve the exact power equipment layout"),
    ],
    "v6": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/flat_facility_candidates_contact_sheet.png", "style guide only: right-column flat facility candidates"),
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v1.png", "power equipment layout guide only"),
    ],
    "v7": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v6.png", "image-edit input: correct the right cabinet count while preserving remaining details"),
    ],
    "v8": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png", "style reference only: simple front-facing flat facility shapes, muted solid fills, and restrained outlines"),
    ],
    "v9": [
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/power_candidate_v1/power_equipment_flat_candidate_v8.png", "equipment layout reference only: exact cabinet count, transformer, insulator, and busbar grouping"),
        ("mockups/art_candidates/vc12_method_a_v1/flat_facility_candidates/office_flat_candidate_v1.png", "style reference only: simple front-facing flat facility shapes, muted solid fills, and restrained outlines"),
    ],
}
PROMPTS = {
    "v1": (
    "Use case: stylized-concept\n"
    "Asset type: review-only transparent furniture sheet for a flat 2D management simulation game.\n"
    "Input image: Image 1 is the equipment subject and layout reference. Preserve the visible categories and shared baseline: two switchgear cabinets, one central transformer, and the overhead cable tray.\n"
    "Primary request: redraw the equipment in a clearly front-facing, flat 2D illustration style. Simplify the forms into clean color planes with crisp consistent outlines and very few interior details; remove metallic photorealistic shading, 3D bevels, gradients, specular highlights, and texture. Make it read as a polished hand-drawn game sprite at small size.\n"
    "Composition/framing: keep the same horizontal lineup, no perspective, objects fully visible, transparent background.\n"
    "Color palette: restrained light warm-gray cabinet faces, medium-gray outlines, cool-gray transformer, small safety-yellow accents, dark simple control panels.\n"
    "Constraints: preserve the three equipment categories and overall lineup. Do not add room walls, background, floor slab, labels, text, logos, people, shadows, or watermark."
    ),
    "v2": (
        "Use case: stylized-concept\n"
        "Asset type: isolated transparent equipment sprite sheet for the power facility of a 2D building-management game.\n"
        "Input images: Image 1 is the visual style reference only: match the right-column flat candidates' simple shapes, bold dark-brown outlines, muted fills, and low-detail hand-drawn game-art look. Ignore its labels and room layouts. Image 2 is the equipment-content reference only: preserve the categories of switchgear cabinets, one transformer, and a cable tray.\n"
        "Primary request: create a clean, front-facing 2D equipment sheet with two compact switchgear cabinet groups and one compact transformer, with a short cable tray running above and visually attached to the equipment. Make the cabinet faces simple cream/light gray panels with a few teal control screens and small muted yellow safety accents. Use broad flat color areas, crisp consistent dark outlines, minimal cel shading only. Keep the equipment low and wide, readable when reduced to 408×126 pixels.\n"
        "Composition/framing: one horizontal lineup, shared bottom baseline, no perspective, generous transparent background, fully visible objects.\n"
        "Constraints: strict orthographic front elevation; no photographic or 3D rendering, gradients, metallic shine, bevels, texture, tiny dense controls, room shell, windows, floor slab, people, labels, text, logos, shadows, or watermark."
    ),
    "v3": (
        "Edit the existing power equipment sprite while keeping its layout and transparent background. Flatten the rendering to match the simple 2D furniture art in the style reference. Replace every gradient or softly shaded area with one uniform solid fill per shape. Keep outlines a consistent flat dark brown. Remove all specular highlights, rim lighting, drop shadows, glow, soft shadows, and metallic sheen. The transformer should be a single medium cool gray fill with a few darker flat vertical slots. Cabinet fronts should be uniform warm cream. Cable tray should be uniform light gray with solid yellow inserts. Keep only crisp shape boundaries, no smooth color transitions. Preserve the front view, baseline, two cabinet groups, center transformer, overhead cable tray, and transparent background. Do not add, remove, or move major components."
    ),
    "v4": (
        "Use the supplied power-room equipment image as a content and composition reference. Create a new candidate illustration for a tiny 2D vertical city management game facility sprite. Preserve the exact front-facing orthographic layout and all equipment: one continuous upper yellow busbar on supports, three cream electrical cabinets on the left, one central gray transformer with three orange insulators and downward leads, three cream cabinets on the right, and one thin dark floor baseline. Keep the overall wide horizontal silhouette and transparent background. Style: strict flat 2D game art, crisp vector-like filled shapes, a small restrained palette of warm ivory, charcoal brown outlines, muted gray, signal yellow, teal and orange. Use uniform bold dark outlines and solid colors only. Remove all gradients, lighting, soft shadows, bevels, metallic reflections, highlights, surface texture, and 3D depth. Simplify small details so they remain legible at 512x160 pixels. No text, labels, logos, perspective, extra equipment, people, background, border, or watermark. Output one standalone transparent PNG candidate; this is a visual-art iteration, not a final accepted game asset."
    ),
    "v5": (
        "Create a new image edit for a 2D game facility sprite. Reference image 1 is a contact sheet of flat facility candidates: use only the illustrations in its right column as a style guide. Match their flat muted fills, simple hand-drawn 2D outlines, minimal shading, low detail, and small-sprite readability. Do not copy their room backgrounds, furniture, labels, windows, or layouts. Reference image 2 is the power-equipment content and composition to redraw. Preserve its wide transparent canvas and exact front-facing arrangement: long yellow overhead busbar and supports, three cream electrical cabinets on the left, central gray transformer with three orange insulators and downward leads, three cream electrical cabinets on the right, and a thin dark shared baseline. Use one uniform warm-ivory solid fill per cabinet body; one uniform cool-gray transformer fill with a few flat dark slots; one solid muted yellow busbar; solid orange insulators. Use crisp flat dark-brown outlines and solid color planes. No gradients, tonal transitions, highlights, rim light, cast shadows, metallic reflections, glossy surfaces, bevels, or texture. No perspective, extra equipment, text, logos, background, floor shell, people, or watermark. Keep the equipment legible at 512x160 pixels. This is a review candidate, not a final accepted game asset."
    ),
    "v6": (
        "Generate a new, original, isolated 2D game-art sprite sheet for a power room, using the reference images only as guides. Image 1 is a contact sheet: use only the simple front-facing furniture illustrations in its right column as the exact style target. Image 2 is an equipment-layout guide only. Draw this scene as new art from scratch; do not trace or preserve Image 2's shading or rendering. Composition: a long horizontal electrical bus bar mounted across the upper part, three cream switchgear cabinets on the left, one central gray transformer with three orange insulators and short connecting leads, three cream switchgear cabinets on the right, and a single common baseline. Strict straight-on front elevation, no perspective, no room shell. Style must match the reference furniture: simple flat 2D shapes, neat medium-weight dark-brown outlines, mostly solid muted color fills, very few interior lines, no glossy or realistic appearance. Use uniform solid ivory on cabinets, solid cool gray on transformer, solid muted yellow on the bus bar, solid teal/yellow simple controls, and solid orange on insulators. A tiny amount of simple cel shading is acceptable only if it matches the furniture examples; avoid smooth gradients, metallic reflections, bevels, rim light, cast shadows, glow, surface texture, or 3D depth. Preserve clear gaps between cabinets and transformer. Transparent background, wide low silhouette, leave margin above equipment, equipment fits well within the horizontal area. No labels, text, logos, people, border, watermark, windows, wall, floor slab, extra categories of equipment."
    ),
    "v7": (
        "Edit only the right-hand cabinet group in the supplied image. It currently has four cabinet sections; make it exactly three cabinet sections, matching the three-section group on the left. Remove one divider/door section while keeping the right group centered in its current area and preserving its outer left and right edges. Keep the central transformer, orange insulators, bus bar, vertical supports, left cabinet group, shared baseline, transparent canvas, front elevation, palette, outlines, and all other details unchanged. Do not add any equipment, text, logo, background, shadows, or watermark. Maintain the current simple front-facing 2D style and image dimensions."
    ),
    "v8": (
        "Use case: stylized-concept\n"
        "Asset type: review candidate furniture/equipment layer for a flat 2D tower-management game\n"
        "Primary request: Create a single wide, transparent-background illustration of power-room equipment in the restrained flat 2D visual language of Image 1. This is a fresh illustration; do not copy Image 1's objects or layout.\n"
        "Input images: Image 1: style reference only. Match the simple straight outlines, solid fills, limited detail, and quiet palette.\n"
        "Subject: A front-facing electrical distribution bank with a yellow horizontal busbar held by four simple brackets; three orange insulator stacks centered above one gray transformer; three cream-colored switchgear cabinets on the left and three on the right. Each cabinet is a simple rectangular bay with one or two small colored indicator lights, a dark blue-gray display, and a minimal door seam. Exactly 3 cabinets on each side, one transformer in the center, three insulator stacks.\n"
        "Style/medium: very simple flat 2D game art matching the restrained asset style of Image 1: mostly solid-color geometric shapes, thin clean muted dark slate outlines, no gradients, no shadows, no light effects, no metallic highlights, no textured surfaces, no dimensional bevels. Keep line detail low and consistent. Colors: warm cream cabinets, pale gray transformer, muted blue-gray panels, golden yellow busbar, orange insulators, a few teal and yellow status lights.\n"
        "Composition/framing: isolated equipment only on transparent background, extremely wide horizontal arrangement, front elevation, centered with equipment fully inside frame; no room walls, floor, doorway, windows, furniture, scenery, or ground shadow.\n"
        "Constraints: no text, labels, numbers, logos, watermark, people, extra equipment, additional cabinet bays, split or duplicate transformer, perspective. Preserve clean visible spaces between groups. Exactly three cabinet divisions on each side of the central transformer."
    ),
    "v9": (
        "Use case: stylized-concept\n"
        "Asset type: review-only transparent power-room equipment layer for a flat 2D building-management game\n"
        "Primary request: Create a fresh simplified flat 2D power-equipment illustration. Use Image 1 as the design/layout reference only and Image 2 as the facility-art style reference only.\n"
        "Input images: Image 1: equipment content reference; preserve the group arrangement and counts but do not copy its glossy rendering. Image 2: style reference; match its restrained outlines, flat muted fills, and simple readable shapes.\n"
        "Subject: Exactly one long yellow horizontal busbar with four support brackets; exactly three orange insulator stacks above one central gray transformer; exactly three cream switchgear cabinet bays on the left and three on the right. Give each cabinet simple control lights, a dark blue-gray screen, and one door seam. Center the transformer between the two cabinet groups.\n"
        "Style/medium: low-detail front-facing flat 2D game illustration, mostly uniform solid color fills, thin even muted blue-gray outlines, no gradients, no cast shadows, no bevels, no metallic reflections, no glows, no textures. Keep it visually closer to the simple office furniture in Image 2 than the detailed equipment in Image 1.\n"
        "Composition/framing: equipment isolated on transparency, extra-wide horizontal silhouette. Target equipment content aspect ratio approximately 3.3:1 (width to height): make the cabinets and transformer noticeably taller relative to their width, with less empty transparent space above and below, so the full equipment crop fills a 408×124px display area without stretching. Keep busbar at the top, cabinets reaching down to a shared straight baseline, transformer centered and aligned to that baseline. Orthographic straight-on front elevation.\n"
        "Constraints: exactly three cabinet bays on each side, exactly one central transformer, exactly three insulators, exactly four upper brackets. Preserve clear separation between the two cabinet groups and transformer. Transparent background only; no room wall, doorway, floor shell, scenery, people, furniture, text, logo, watermark, extra equipment or extra cabinets."
    ),
}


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
        "candidateVersion": VERSION,
        "generationPrompt": PROMPTS[VERSION],
        "generationOutputPath": GENERATION_OUTPUTS[VERSION],
        "inputReferences": [
            {
                "path": path,
                "role": role,
                "sha256": sha256(PROJECT_ROOT / path) if not path.startswith("C:/") else (sha256(Path(path)) if Path(path).exists() else "source file retained outside repository; hash unavailable in this environment"),
            }
            for path, role in INPUT_REFERENCES[VERSION]
        ],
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
        "knownVisualDeviations": [
            "The generated image visibly shows four cabinet sections on the right side, although the prompt requested three."
        ] if VERSION == "v6" else ([
            "The new flat-shape rendering reduces internal panel detail, but still has mild tonal shading and heavier outlines than the office style reference.",
            "The visible equipment crop renders at 408x106 pixels, 18 pixels shorter than v7 at native preview scale.",
        ] if VERSION == "v8" else ([
            "The illustration retains mild tonal shading and heavier outlines than the office style reference.",
        ] if VERSION == "v9" else [])),
        "outputs": {OUTPUT.name: {"sizePx": list(TARGET_SIZE), "sha256": sha256(OUTPUT)}},
        "rightsStatus": "not_approved_for_distribution",
        "imageAcceptance": "pending_owner_visual_review",
        "limitations": [
            "This is a generated review candidate, not an approved asset or runtime registration.",
            "The generated equipment may retain visible tonal shading; strict style consistency with other facility candidates remains pending visual review.",
            "Entrance and floor checks validate the composed image only; they do not establish gameplay connectivity or semantic furniture masks.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"preview": str(OUTPUT), "manifest": str(MANIFEST), "geometry": geometry}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

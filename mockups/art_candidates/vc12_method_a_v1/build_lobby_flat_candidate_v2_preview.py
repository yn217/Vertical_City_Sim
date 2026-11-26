#!/usr/bin/env python3
"""Build a non-runtime v2 lobby furniture candidate and comparison sheet."""

from __future__ import annotations

import base64
import hashlib
import json
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

from build_previews import LAYOUTS, render_room


ROOT = Path(__file__).resolve().parent
OUT = ROOT / "lobby_flat_candidate_v2"
SHEET = OUT / "lobby_furniture_flat_candidate_v2.png"
SVG = OUT / "lobby_flat_candidate_v2.svg"
PNG = OUT / "lobby_flat_candidate_v2.png"
COMPARISON = OUT / "lobby_flat_candidates_v1_v2_comparison.png"
MANIFEST = OUT / "manifest.json"
EXPECTED_SIZE = (512, 160)
GENERATION_OUTPUT = Path(
    r"C:\Users\yuuna\.codex\generated_images\01a21280-a9a4-72b0-8f91-3a0003aa768a\exec-2cf38542-7602-4cd3-a739-9cfcccf24658.png"
)

# Crop bounds: grouped counter + its tabletop accessories, sofa, and tall plant.
LAYOUT = [
    ((18, 250, 700, 485), (105, 78, 165, 66)),
    ((742, 360, 805, 370), (282, 91, 150, 53)),
    ((1570, 90, 400, 665), (435, 83, 60, 61)),
]

PROMPT = """Use case: stylized-concept
Asset type: review-only furniture sprite sheet for a 2D vertical-city management game
Primary request: Create one transparent sheet with three separate, clearly spaced front-facing lobby furniture cutouts: a reception counter with a small monitor and one small potted plant on top; a low three-seat sofa; and a tall potted leafy plant. Keep each object fully inside the canvas and do not crop any part.
Scene/backdrop: transparent background, no room shell, no floor, no wall, no shadow plane.
Subject: only the three furniture groups listed above, with no people.
Style/medium: clean flat 2D game illustration, crisp dark-brown outlines of consistent medium thickness, simple readable silhouettes, broad solid color planes, restrained shading with at most one darker facet per object, small palette of warm wood, navy upholstery, muted green leaves, and beige/cream surfaces.
Composition/framing: wide horizontal sprite sheet, three groups aligned along the bottom with generous transparent gaps; each item viewed directly from the front with no perspective; furniture proportions should remain readable when displayed at small game scale.
Lighting/mood: even neutral illustration lighting.
Materials/textures: smooth matte colors; no texture noise, no gradients, no glossy highlights.
Constraints: genuine transparent background; front-facing orthographic views; clean, closed outlines; no overlap between the three groups; no text.
Avoid: room/background elements, floor line, cast shadows, glow, bloom, reflections, photorealism, 3D, perspective, extra furniture, extra decor, logos, labels, watermark."""


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    if not SHEET.exists():
        if not GENERATION_OUTPUT.is_file():
            raise FileNotFoundError(f"missing ImageGen output: {GENERATION_OUTPUT}")
        SHEET.write_bytes(GENERATION_OUTPUT.read_bytes())

    old_layout = LAYOUTS["lobby"]
    LAYOUTS["lobby"] = LAYOUT
    try:
        svg, room_meta = render_room("lobby", *EXPECTED_SIZE, SHEET)
    finally:
        LAYOUTS["lobby"] = old_layout

    if room_meta["floorLineY"] != 144 or room_meta["entranceAnchor"] != {"x": 64, "y": 144}:
        raise ValueError(f"shell anchor changed: {room_meta}")
    SVG.write_text(svg + "\n", encoding="utf-8")
    embedded = "data:image/png;base64," + base64.b64encode(SHEET.read_bytes()).decode("ascii")
    cairosvg.svg2png(
        bytestring=svg.replace(f'href="{SHEET.name}"', f'href="{embedded}"').encode("utf-8"),
        write_to=str(PNG),
        output_width=EXPECTED_SIZE[0],
        output_height=EXPECTED_SIZE[1],
    )

    with Image.open(SHEET) as source:
        rgba = source.convert("RGBA")
        alpha = rgba.getchannel("A")
        alpha_values = alpha.tobytes()
        alpha_meta = {
            "extrema": list(alpha.getextrema()),
            "transparentPixels": sum(v == 0 for v in alpha_values),
            "partialAlphaPixels": sum(0 < v < 255 for v in alpha_values),
            "opaquePixels": sum(v == 255 for v in alpha_values),
            "bbox": list(alpha.getbbox()) if alpha.getbbox() else None,
        }
        if alpha_meta["extrema"][0] != 0:
            raise ValueError("source sheet has no fully transparent background")

        projected = Image.new("L", EXPECTED_SIZE, 0)
        for source_box, target_box in LAYOUT:
            sx, sy, sw, sh = source_box
            tx, ty, tw, th = target_box
            crop = alpha.crop((sx, sy, sx + sw, sy + sh))
            scale = min(tw / sw, th / sh)
            size = (max(1, round(sw * scale)), max(1, round(sh * scale)))
            rendered = crop.resize(size, Image.Resampling.LANCZOS)
            x = round(tx + (tw - size[0]) / 2)
            y = round(ty + th - size[1])
            projected.paste(rendered, (x, y))

    entrance = projected.crop((0, 0, 96, 144))
    floor = projected.crop((0, 144, EXPECTED_SIZE[0], EXPECTED_SIZE[1]))
    clearance = {
        "projectedAlphaPixels": sum(v > 0 for v in projected.tobytes()),
        "projectedAlphaBoundsPx": list(projected.getbbox()) if projected.getbbox() else None,
        "entranceReservationAlphaPixelsX0To95Y0To143": sum(v > 0 for v in entrance.tobytes()),
        "floorSlabAlphaPixelsY144To159": sum(v > 0 for v in floor.tobytes()),
    }
    if clearance["entranceReservationAlphaPixelsX0To95Y0To143"] or clearance["floorSlabAlphaPixelsY144To159"]:
        raise ValueError(f"candidate overlaps entrance or floor: {clearance}")

    with Image.open(PNG) as candidate:
        if candidate.size != EXPECTED_SIZE:
            raise ValueError(f"unexpected room candidate size: {candidate.size}")
        current = Image.open(ROOT / "lobby_method_a.png").convert("RGB")
        prior = Image.open(ROOT / "lobby_flat_candidate_v1_method_a.png").convert("RGB")
        current = current.resize((EXPECTED_SIZE[0] * 2, EXPECTED_SIZE[1] * 2), Image.Resampling.NEAREST)
        prior = prior.resize((EXPECTED_SIZE[0] * 2, EXPECTED_SIZE[1] * 2), Image.Resampling.NEAREST)
        updated = candidate.convert("RGB").resize((EXPECTED_SIZE[0] * 2, EXPECTED_SIZE[1] * 2), Image.Resampling.NEAREST)
        panel = Image.new("RGB", (EXPECTED_SIZE[0] * 6, EXPECTED_SIZE[1] * 2 + 34), "#f4f1ea")
        draw = ImageDraw.Draw(panel)
        font = ImageFont.load_default()
        for index, label in enumerate(("current method A", "flat candidate v1", "flat candidate v2")):
            draw.text((index * EXPECTED_SIZE[0] * 2 + 8, 9), label, fill="#263238", font=font)
        panel.paste(current, (0, 34))
        panel.paste(prior, (EXPECTED_SIZE[0] * 2, 34))
        panel.paste(updated, (EXPECTED_SIZE[0] * 4, 34))
        panel.save(COMPARISON, optimize=True)

    manifest = {
        "schemaVersion": 1,
        "id": "vc12_lobby_flat_candidate_v2",
        "purpose": "review-only lobby furniture candidate; not runtime art or owner acceptance",
        "status": "candidate_review_only",
        "generationTool": "ChatGPT ImageGen built-in",
        "facilityLoRA": "none",
        "generationOutputPath": str(GENERATION_OUTPUT),
        "generationPrompt": PROMPT,
        "sourceImage": {
            "path": SHEET.name,
            "sizePx": list(rgba.size),
            "sha256": sha256(SHEET),
            "alpha": alpha_meta,
        },
        "renderer": "existing lobby method-A SVG shell with versioned source crops",
        "targetSizePx": list(EXPECTED_SIZE),
        "floorLineY": 144,
        "entranceAnchorPx": {"x": 64, "y": 144},
        "layout": [
            {"sourceCropPx": {"x": sx, "y": sy, "width": sw, "height": sh},
             "targetBoxPx": {"x": tx, "y": ty, "width": tw, "height": th},
             "scaling": "uniform-meet-bottom-aligned"}
            for (sx, sy, sw, sh), (tx, ty, tw, th) in LAYOUT
        ],
        "staticClearance": clearance,
        "outputs": {
            SVG.name: {"sha256": sha256(SVG)},
            PNG.name: {"sizePx": list(EXPECTED_SIZE), "sha256": sha256(PNG)},
            COMPARISON.name: {"sizePx": list(Image.open(COMPARISON).size), "sha256": sha256(COMPARISON)},
        },
        "limitations": [
            "Only three furniture groups are present; this is a style candidate, not a complete lobby asset contract.",
            "No runtime registry or data/spec contract changed.",
            "The preview does not establish semantic furniture masks, dynamic character occlusion, game-wide LOD, or rights clearance.",
            "Owner acceptance of this particular image is pending.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"manifest": str(MANIFEST), "status": manifest["status"], "clearance": clearance}, ensure_ascii=False))


if __name__ == "__main__":
    main()

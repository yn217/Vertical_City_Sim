#!/usr/bin/env python3
"""Render the flat lobby furniture candidate through the existing fixed shell."""

from __future__ import annotations

import base64
import hashlib
import json
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

from build_previews import LAYOUTS, render_room


ROOT = Path(__file__).resolve().parent
SHEET = ROOT / "lobby_furniture_flat_candidate_v1.png"
OUT_SVG = ROOT / "lobby_flat_candidate_v1_method_a.svg"
OUT_PNG = ROOT / "lobby_flat_candidate_v1_method_a.png"
COMPARISON = ROOT / "lobby_flat_candidate_v1_comparison.png"
MANIFEST = ROOT / "lobby_furniture_flat_candidate_v1_manifest.json"
EXPECTED_SIZE = (512, 160)
CANDIDATE_LAYOUT = [
    ((30, 110, 520, 360), (105, 78, 165, 66)),
    ((540, 160, 540, 300), (282, 91, 150, 53)),
    ((120, 545, 330, 380), (435, 83, 60, 61)),
]

GENERATION_PROMPT = """Use case: stylized-concept
Asset type: isolated furniture sprite sheet for a flat 2D front-view city simulation game
Scene/backdrop: transparent canvas, no room wall or floor
Subject: exactly six separate lobby furniture groups, arranged in a tidy grid with generous transparent gaps: (1) a warm wood reception counter with one small blank dark monitor and one small potted plant, (2) a three-seat navy waiting bench, (3) a two-seat navy waiting bench, (4) one leafy indoor plant in a simple dark teal pot, (5) one low rectangular wooden coffee table, (6) one freestanding blank directory stand.
Style/medium: clean flat 2D vector-like game art, strict front elevation, orthographic, no perspective; crisp dark outlines of consistent thickness; simple large color shapes; solid muted warm wood, navy, teal-gray, and leaf green; at most one hard-edged cel-shade region per object.
Composition/framing: wide landscape sprite sheet, objects separated and fully visible, each item independently reusable, no overlap between groups.
Lighting/mood: even neutral ambient appearance with no dramatic lighting.
Constraints: genuine transparent background; no cast shadows, no glow, no gradients, no texture, no glossy highlights, no 3D rendering, no photographic detail, no floor, no wall, no people, no brand marks, no logos, no letters, no readable text, no watermark, exactly the six listed groups and no additional objects."""

EDIT_PROMPT = """Use case: style-transfer
Asset type: reusable furniture sprite sheet for a front-view flat 2D game
Input image: Image 1 is the candidate layout. Preserve its six object groups, silhouettes, colors, relative scale, and positions.
Primary request: change only the rendering treatment to clean flat 2D. Use uniform solid fills, crisp dark outlines, and no more than one hard-edged cel-shade color block inside each object. Remove every background halo, glow, cast shadow, soft shadow, gradient, blur, floor contact shadow, and atmospheric lighting.
Constraints: keep the background genuinely transparent everywhere outside the object silhouettes and antialiased edges; preserve the transparent gaps between objects. Keep the furniture object groups and framing unchanged. No new items, no missing items, no perspective, no gradients, no textures, no glossy highlights, no photorealism, no text, no logos, no watermark."""


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    previous_layout = LAYOUTS["lobby"]
    LAYOUTS["lobby"] = CANDIDATE_LAYOUT
    candidate_svg, lobby = render_room("lobby", EXPECTED_SIZE[0], EXPECTED_SIZE[1], SHEET)
    LAYOUTS["lobby"] = previous_layout
    if lobby["floorLineY"] != 144 or lobby["entranceAnchor"] != {"x": 64, "y": 144}:
        raise ValueError("candidate shell changed its floor line or entrance anchor")
    OUT_SVG.write_text(candidate_svg, encoding="utf-8")

    source_reference = f'href="{SHEET.name}"'
    embedded = "data:image/png;base64," + base64.b64encode(SHEET.read_bytes()).decode("ascii")
    render_svg = candidate_svg.replace(source_reference, f'href="{embedded}"')
    cairosvg.svg2png(
        bytestring=render_svg.encode("utf-8"),
        write_to=str(OUT_PNG),
        output_width=EXPECTED_SIZE[0],
        output_height=EXPECTED_SIZE[1],
    )
    with Image.open(SHEET) as sheet, Image.open(OUT_PNG) as candidate, Image.open(ROOT / "lobby_method_a.png") as original:
        if candidate.size != EXPECTED_SIZE:
            raise ValueError(f"unexpected preview size: {candidate.size}")
        sheet_alpha = sheet.convert("RGBA").getchannel("A")
        if sheet_alpha.getextrema()[0] != 0:
            raise ValueError("furniture sheet is not transparent")
        candidate_rgb = candidate.convert("RGB")
        original_rgb = original.convert("RGB")
        scale = 2
        panel = Image.new("RGB", (EXPECTED_SIZE[0] * 2 * scale, EXPECTED_SIZE[1] * scale + 34), "#f4f1ea")
        draw = ImageDraw.Draw(panel)
        font = ImageFont.load_default()
        draw.text((8, 9), "current method A", fill="#263238", font=font)
        draw.text((EXPECTED_SIZE[0] * scale + 8, 9), "flat candidate v1", fill="#263238", font=font)
        panel.paste(original_rgb.resize((EXPECTED_SIZE[0] * scale, EXPECTED_SIZE[1] * scale), Image.Resampling.NEAREST), (0, 34))
        panel.paste(candidate_rgb.resize((EXPECTED_SIZE[0] * scale, EXPECTED_SIZE[1] * scale), Image.Resampling.NEAREST), (EXPECTED_SIZE[0] * scale, 34))
        panel.save(COMPARISON, optimize=True)

    with Image.open(SHEET) as sheet:
        alpha = sheet.convert("RGBA").getchannel("A")
        alpha_extrema = list(alpha.getextrema())
        partial_alpha_pixels = sum(1 for value in alpha.tobytes() if 0 < value < 255)
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 lobby furniture style candidate; not runtime art or approval",
        "status": "candidate_review_only",
        "generationTool": "ChatGPT ImageGen",
        "facilityLoRA": "none",
        "generationPrompt": GENERATION_PROMPT,
        "styleEditPrompt": EDIT_PROMPT,
        "generationHistory": [
            {
                "tool": "ChatGPT ImageGen",
                "operation": "new furniture-sheet candidate",
                "outputPath": "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-59300149-4bef-4c48-8dae-e2154a356a19.png",
            },
            {
                "tool": "ChatGPT ImageGen",
                "operation": "style edit to strengthen flat outlines",
                "inputPath": "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-59300149-4bef-4c48-8dae-e2154a356a19.png",
                "outputPath": "C:/Users/yuuna/.codex/generated_images/01a21280-a9a4-72b0-8f91-3a0003aa768a/exec-231a2a3b-9479-445e-873a-37bd14b7e4c0.png",
                "projectCopy": SHEET.name,
                "outputSha256": sha256(SHEET),
            },
        ],
        "sourceImage": {"path": SHEET.name, "sizePx": [1536, 1024], "sha256": sha256(SHEET), "alphaExtrema": alpha_extrema, "partialAlphaPixelCount": partial_alpha_pixels},
        "renderer": "existing SVG shell with a candidate-only source crop for the updated furniture sheet",
        "layout": lobby["layout"],
        "outputs": {
            OUT_SVG.name: {"sha256": sha256(OUT_SVG)},
            OUT_PNG.name: {"sizePx": list(EXPECTED_SIZE), "sha256": sha256(OUT_PNG)},
            COMPARISON.name: {"sha256": sha256(COMPARISON)},
        },
        "limitations": [
            "The ImageGen result contains soft transparent halos despite the no-glow instruction; visual style is not approved.",
            "Only the reception counter, one bench, and one planter are selected by the candidate lobby crop layout; other sheet objects are unused in this preview.",
            "No official runtime asset, player-facing UI, rights acceptance, or VC-12 acceptance is implied.",
        ],
        "rightsStatus": "unreviewed for distribution; generated with no facility LoRA; candidate only",
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS lobby flat candidate preview: {EXPECTED_SIZE[0]}x{EXPECTED_SIZE[1]}; shell/crop geometry unchanged")


if __name__ == "__main__":
    main()

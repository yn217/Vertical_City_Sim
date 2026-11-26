#!/usr/bin/env python3
"""Build a non-runtime sofa/person overlap review from existing candidates."""

from __future__ import annotations

import base64
import hashlib
import json
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

from build_previews import LAYOUTS


ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / "foreground_review"
ROOM_SIZE = (512, 160)
FLOOR_LINE_Y = 144
SOFA_LAYOUT_INDEX = 1
SOFA_FOREGROUND_START_SOURCE_Y = 300
PERSON_ANCHOR = (360, FLOOR_LINE_Y)
CHARACTER_SIZE = (96, 96)


def file_sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def render_sofa_patch(source: Path) -> tuple[Image.Image, dict]:
    (sx, sy, sw, sh), (x, y, w, h) = LAYOUTS["lobby"][SOFA_LAYOUT_INDEX]
    scale = min(w / sw, h / sh)
    rendered_width, rendered_height = sw * scale, sh * scale
    tx = x + (w - rendered_width) / 2 - sx * scale
    ty = y + h - rendered_height - sy * scale
    embedded = base64.b64encode(source.read_bytes()).decode("ascii")
    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
        width="{ROOM_SIZE[0]}" height="{ROOM_SIZE[1]}" viewBox="0 0 {ROOM_SIZE[0]} {ROOM_SIZE[1]}">
      <defs>
        <image id="sheet" width="1536" height="1024" href="data:image/png;base64,{embedded}"/>
        <clipPath id="sofa-crop" clipPathUnits="userSpaceOnUse">
          <rect x="{sx}" y="{sy}" width="{sw}" height="{sh}"/>
        </clipPath>
      </defs>
      <g transform="translate({tx:.8f} {ty:.8f}) scale({scale:.8f})" clip-path="url(#sofa-crop)">
        <use xlink:href="#sheet"/>
      </g>
    </svg>"""
    png = cairosvg.svg2png(bytestring=svg.encode("utf-8"), output_width=ROOM_SIZE[0], output_height=ROOM_SIZE[1])
    import io

    patch = Image.open(io.BytesIO(png)).convert("RGBA")

    # The generated source crop contains the full bench. Keep only its lower
    # cushion/apron/legs as a candidate foreground slice; the cut line is a
    # review input, not an approved furniture mask.
    foreground_start_y = round(ty + SOFA_FOREGROUND_START_SOURCE_Y * scale)
    alpha = patch.getchannel("A")
    lower_band = Image.new("L", ROOM_SIZE, 0)
    ImageDraw.Draw(lower_band).rectangle(
        (0, foreground_start_y, ROOM_SIZE[0] - 1, FLOOR_LINE_Y - 1), fill=255
    )
    alpha = Image.frombytes(
        "L",
        ROOM_SIZE,
        bytes(a if b else 0 for a, b in zip(alpha.tobytes(), lower_band.tobytes())),
    )
    patch.putalpha(alpha)
    return patch, {
        "sourceCropPx": [sx, sy, sw, sh],
        "targetBoxPx": [x, y, w, h],
        "scale": scale,
        "foregroundStartSourceY": SOFA_FOREGROUND_START_SOURCE_Y,
        "foregroundStartTargetY": foreground_start_y,
        "foregroundEndTargetYExclusive": FLOOR_LINE_Y,
    }


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    base_path = ROOT / "lobby_method_a.png"
    sheet_path = ROOT / "lobby_furniture_sheet.png"
    person_path = ROOT / "character_walk_candidate_v7" / "walk_right_00.png"
    with Image.open(base_path) as source:
        background = source.convert("RGBA")
    with Image.open(person_path) as source:
        person = source.convert("RGBA")
    if background.size != ROOM_SIZE or person.size != CHARACTER_SIZE:
        raise ValueError(f"unexpected source size: lobby={background.size}, person={person.size}")

    foreground, layout = render_sofa_patch(sheet_path)
    person_layer = Image.new("RGBA", ROOM_SIZE, (0, 0, 0, 0))
    px, py = PERSON_ANCHOR[0] - CHARACTER_SIZE[0] // 2, PERSON_ANCHOR[1] - 88
    person_layer.alpha_composite(person, (px, py))
    base_with_person = Image.alpha_composite(background, person_layer)
    composite = Image.alpha_composite(base_with_person, foreground)

    if foreground.getchannel("A").getextrema() == (0, 0):
        raise ValueError("foreground candidate has no opaque pixels")
    if foreground.getchannel("A").getextrema() == (255, 255):
        raise ValueError("foreground candidate must preserve transparent pixels")
    overlap_pixels = sum(
        1
        for a, b in zip(base_with_person.getdata(), composite.getdata())
        if a != b
    )
    occluded_character_pixels = sum(
        1
        for character_alpha, foreground_alpha in zip(
            person_layer.getchannel("A").tobytes(), foreground.getchannel("A").tobytes()
        )
        if character_alpha > 0 and foreground_alpha > 0
    )
    if overlap_pixels == 0:
        raise ValueError("foreground did not change the person composite")
    if occluded_character_pixels == 0:
        raise ValueError("foreground does not overlap any nontransparent character pixels")

    labels = ["background + walker", "walker + sofa foreground"]
    scale = 2
    panel_width, panel_height = ROOM_SIZE[0] * scale, ROOM_SIZE[1] * scale
    board = Image.new("RGB", (panel_width * 2, panel_height + 30), "#f3f0e9")
    font = ImageFont.load_default()
    draw = ImageDraw.Draw(board)
    previews = [base_with_person, composite]
    for index, preview in enumerate(previews):
        resized = preview.resize((panel_width, panel_height), Image.Resampling.NEAREST)
        board.paste(resized.convert("RGB"), (index * panel_width, 30))
        draw.text((index * panel_width + 8, 8), labels[index], fill="#222222", font=font)

    paths = {
        "foreground": OUTPUT / "lobby_sofa_fg_candidate.png",
        "personLayer": OUTPUT / "lobby_character_layer.png",
        "withoutForeground": OUTPUT / "lobby_walker_without_fg.png",
        "withForeground": OUTPUT / "lobby_walker_with_fg.png",
        "review": OUTPUT / "lobby_seating_occlusion_review.png",
    }
    foreground.save(paths["foreground"], optimize=True)
    person_layer.save(paths["personLayer"], optimize=True)
    base_with_person.save(paths["withoutForeground"], optimize=True)
    composite.save(paths["withForeground"], optimize=True)
    board.save(paths["review"], optimize=True)

    manifest = {
        "schemaVersion": 1,
        "purpose": "ART-08 foreground occlusion candidate only; not runtime art or acceptance",
        "status": "candidate_review_only",
        "facilityId": "lobby",
        "inputs": {
            "background": {"path": base_path.name, "sha256": file_sha256(base_path)},
            "furnitureSheet": {"path": sheet_path.name, "sha256": file_sha256(sheet_path)},
            "character": {
                "path": "character_walk_candidate_v7/walk_right_00.png",
                "sha256": file_sha256(person_path),
                "note": "walking pose used only to demonstrate draw order; not a seated pose",
            },
        },
        "layerOrder": ["background", "character", "candidateForeground"],
        "characterAnchorPx": list(PERSON_ANCHOR),
        "characterTopLeftPx": [px, py],
        "foregroundGeometry": layout,
        "checks": {
            "foregroundHasAlpha": foreground.getchannel("A").getextrema() != (255, 255),
            "foregroundNonTransparentPixelCount": sum(1 for a in foreground.getchannel("A").tobytes() if a > 0),
            "foregroundChangedPersonCompositePixels": overlap_pixels,
            "foregroundOverlapsCharacterPixels": occluded_character_pixels,
            "floorTopLineExcluded": True,
        },
        "limitations": [
            "The character is upright because a seated sprite is not available.",
            "The bottom-edge cut and foreground coordinates are experimental, not approved masks.",
            "The current design data marks furniture as bg; this image demonstrates a candidate layer order only.",
            "Character and furniture candidate rights and runtime acceptance remain unreviewed.",
        ],
        "files": {
            path.name: {"sha256": file_sha256(path), "sizePx": list(Image.open(path).size)}
            for path in paths.values()
        },
    }
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        "foreground occlusion candidate written: %d alpha pixels; %d character pixels under fg -> %s"
        % (
            manifest["checks"]["foregroundNonTransparentPixelCount"],
            occluded_character_pixels,
            paths["review"].relative_to(ROOT),
        )
    )


if __name__ == "__main__":
    main()

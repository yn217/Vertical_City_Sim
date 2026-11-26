#!/usr/bin/env python3
"""Build review-only foreground occlusion examples for the five flat candidates."""

from __future__ import annotations

import base64
import hashlib
import io
import json
import sys
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUTPUT = HERE / "foreground_occlusion_review"
sys.path.insert(0, str(ROOT))

import build_previews as shell  # noqa: E402
import build_candidate_preview as flat  # noqa: E402

CHARACTER = ROOT / "character_walk_candidate_v7" / "walk_right_00.png"
SPECS = {
    "lobby": {
        "sheet": ROOT / "lobby_furniture_sheet.png",
        "layout": shell.LAYOUTS["lobby"],
        "itemIndex": 1,
        "foregroundStartY": 110,
        "characterX": 360,
    },
    "office": {
        "sheet": HERE / "office_furniture_flat_candidate_v1.png",
        "layout": flat.CANDIDATE_LAYOUTS["office"],
        "itemIndex": 0,
        "foregroundStartY": 118,
        "characterX": 227,
    },
    "apartment": {
        "sheet": HERE / "apartment_furniture_flat_candidate_v1.png",
        "layout": flat.CANDIDATE_LAYOUTS["apartment"],
        "itemIndex": 0,
        "foregroundStartY": 118,
        "characterX": 179,
    },
    "convenience": {
        "sheet": HERE / "convenience_furniture_flat_candidate_v1.png",
        "layout": flat.CANDIDATE_LAYOUTS["convenience"],
        "itemIndex": 2,
        "foregroundStartY": 118,
        "characterX": 292,
    },
    "cafe": {
        "sheet": HERE / "cafe_furniture_flat_candidate_v1.png",
        "layout": flat.CANDIDATE_LAYOUTS["cafe"],
        "itemIndex": 0,
        "foregroundStartY": 116,
        "characterX": 202,
    },
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def svg_to_image(svg: str, sheet: Path, size: tuple[int, int]) -> Image.Image:
    embedded = base64.b64encode(sheet.read_bytes()).decode("ascii")
    svg = svg.replace(f'href="{sheet.name}"', f'href="data:image/png;base64,{embedded}"')
    png = cairosvg.svg2png(bytestring=svg.encode("utf-8"), output_width=size[0], output_height=size[1])
    return Image.open(io.BytesIO(png)).convert("RGBA")


def furniture_patch(sheet: Image.Image, layout: tuple[tuple[int, ...], tuple[int, ...]], size: tuple[int, int]) -> tuple[Image.Image, dict]:
    (sx, sy, sw, sh), (tx, ty, tw, th) = layout
    scale = min(tw / sw, th / sh)
    rw, rh = max(1, round(sw * scale)), max(1, round(sh * scale))
    crop = sheet.crop((sx, sy, sx + sw, sy + sh)).resize((rw, rh), Image.Resampling.LANCZOS)
    x, y = round(tx + (tw - rw) / 2), round(ty + th - rh)
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    layer.alpha_composite(crop, (x, y))
    return layer, {
        "sourceCropPx": [sx, sy, sw, sh],
        "targetBoxPx": [tx, ty, tw, th],
        "renderedItemBoundsPx": [x, y, rw, rh],
        "uniformScale": scale,
    }


def build_room(room_id: str, config: dict) -> dict:
    width, height = shell.TARGETS[room_id]
    size = (width, height)
    sheet_path: Path = config["sheet"]
    layout = list(config["layout"])
    selected = layout[config["itemIndex"]]
    other_layout = [item for index, item in enumerate(layout) if index != config["itemIndex"]]

    with Image.open(sheet_path) as opened:
        sheet = opened.convert("RGBA")
    old_layout = shell.LAYOUTS[room_id]
    try:
        shell.LAYOUTS[room_id] = other_layout
        svg, _ = shell.render_room(room_id, width, height, sheet_path)
    finally:
        shell.LAYOUTS[room_id] = old_layout
    bg = svg_to_image(svg, sheet_path, size)
    full_item, geometry = furniture_patch(sheet, selected, size)

    split_y = int(config["foregroundStartY"])
    upper_item = full_item.copy()
    upper_alpha = upper_item.getchannel("A")
    upper_alpha.paste(0, (0, split_y, width, height))
    upper_item.putalpha(upper_alpha)
    foreground = full_item.copy()
    fg_alpha = foreground.getchannel("A")
    fg_alpha.paste(0, (0, 0, width, split_y))
    fg_alpha.paste(0, (0, FLOOR_LINE_Y := 144, width, height))
    foreground.putalpha(fg_alpha)

    person = Image.open(CHARACTER).convert("RGBA")
    if person.size != (96, 96):
        raise ValueError(f"unexpected character frame size: {person.size}")
    px = int(config["characterX"]) - person.width // 2
    py = FLOOR_LINE_Y - 88
    person_layer = Image.new("RGBA", size, (0, 0, 0, 0))
    person_layer.alpha_composite(person, (px, py))

    back_composite = Image.alpha_composite(bg, upper_item)
    full_background = Image.alpha_composite(bg, full_item)
    # The current design data puts every furniture zone in bg, with the
    # walking lane and character drawn in front. Keep that as the baseline.
    without_fg = Image.alpha_composite(full_background, person_layer)
    with_fg = Image.alpha_composite(without_fg, foreground)

    foreground_alpha = foreground.getchannel("A").tobytes()
    person_alpha = person_layer.getchannel("A").tobytes()
    overlaps = sum(a > 0 and b > 0 for a, b in zip(foreground_alpha, person_alpha))
    entry_overlap = sum(foreground_alpha[y * width + x] > 0 for y in range(144) for x in range(min(96, width)))
    floor_overlap = sum(foreground_alpha[144 * width :])
    changed = sum(a != b for a, b in zip(without_fg.getdata(), with_fg.getdata()))
    if overlaps == 0 or changed == 0:
        raise ValueError(f"foreground does not visually occlude the character: {room_id}")
    if entry_overlap or floor_overlap:
        raise ValueError(f"foreground intersects entrance reservation or floor: {room_id}")
    if foreground.getchannel("A").getextrema() in [(0, 0), (255, 255)]:
        raise ValueError(f"foreground layer alpha is empty or fully opaque: {room_id}")

    without_path = OUTPUT / f"{room_id}_walker_without_foreground.png"
    with_path = OUTPUT / f"{room_id}_walker_with_foreground.png"
    full_background_path = OUTPUT / f"{room_id}_full_background_furniture.png"
    background_path = OUTPUT / f"{room_id}_background_for_character.png"
    foreground_path = OUTPUT / f"{room_id}_foreground_candidate.png"
    person_path = OUTPUT / f"{room_id}_character_layer.png"
    full_background.save(full_background_path, optimize=True)
    back_composite.save(background_path, optimize=True)
    without_fg.save(without_path, optimize=True)
    with_fg.save(with_path, optimize=True)
    foreground.save(foreground_path, optimize=True)
    person_layer.save(person_path, optimize=True)

    return {
        "facilityId": room_id,
        "roomSizePx": list(size),
        "inputs": {
            "furnitureSheet": {"path": str(sheet_path.relative_to(ROOT)), "sha256": sha256(sheet_path)},
            "characterFrame": {"path": str(CHARACTER.relative_to(ROOT)), "sha256": sha256(CHARACTER)},
        },
        "candidateFurnitureGeometry": geometry,
        "foregroundCandidateBand": {"startY": split_y, "endYExclusive": 144},
        "characterAnchorPx": [int(config["characterX"]), 144],
        "characterTopLeftPx": [px, py],
        "baselineLayerOrder": ["shell_and_all_furniture_bg", "front_walking_lane_character"],
        "candidateLayerOrder": ["shell_and_other_background_furniture", "selected_furniture_back_part", "character", "selected_furniture_foreground_part"],
        "checks": {
            "foregroundAlphaPixels": sum(a > 0 for a in foreground_alpha),
            "foregroundOverlapsCharacterAlphaPixels": overlaps,
            "compositeChangedPixels": changed,
            "entranceReservationOverlapPixels": entry_overlap,
            "floorSlabOverlapPixels": floor_overlap,
            "foregroundHasTransparentPixels": foreground.getchannel("A").getextrema()[0] == 0,
        },
        "outputs": {
            path.name: {"sha256": sha256(path), "sizePx": list(Image.open(path).size)}
            for path in (full_background_path, background_path, without_path, with_path, foreground_path, person_path)
        },
        "limitations": [
            "Foreground split line and furniture assignment are review candidates, not approved masks or data-spec changes.",
            "The upright walking frame demonstrates draw order; it is not a seated pose or runtime agent.",
            "Furniture input alpha has generated semi-transparent edges; per-pixel visual review remains required.",
            "No runtime registration, collision/path acceptance, rights approval, or VC-12 acceptance is implied.",
        ],
    }


def build_contact_sheet(rows: list[dict]) -> Path:
    scale = 2
    max_width = max(row["roomSizePx"][0] for row in rows)
    room_height = 160
    label_height = 28
    gutter = 20
    panel_width = max_width * scale
    sheet = Image.new("RGB", (panel_width * 2 + gutter * 3, (room_height * scale + label_height + gutter) * len(rows) + gutter), "#f3f0e9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    for index, row in enumerate(rows):
        y = gutter + index * (room_height * scale + label_height + gutter)
        x1, x2 = gutter, gutter * 2 + panel_width
        draw.text((x1, y + 6), f'{row["facilityId"]} / before foreground', fill="#263238", font=font)
        draw.text((x2, y + 6), f'{row["facilityId"]} / with foreground candidate', fill="#263238", font=font)
        for x, filename in ((x1, f'{row["facilityId"]}_walker_without_foreground.png'), (x2, f'{row["facilityId"]}_walker_with_foreground.png')):
            with Image.open(OUTPUT / filename) as image:
                preview = image.convert("RGB").resize((image.width * scale, image.height * scale), Image.Resampling.NEAREST)
            sheet.paste(preview, (x, y + label_height))
    output_path = OUTPUT / "five_facility_foreground_occlusion_review.png"
    sheet.save(output_path, optimize=True)
    return output_path


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    rows = [build_room(room_id, config) for room_id, config in SPECS.items()]
    sheet_path = build_contact_sheet(rows)
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 five-facility foreground occlusion review; candidate masks only",
        "status": "candidate_review_only",
        "generationStyle": "owner-directed front-facing flat 2D; facility art without facility LoRA",
        "sourceImageGenerationTool": "ChatGPT ImageGen",
        "sheet": {"path": sheet_path.name, "sha256": sha256(sheet_path), "sizePx": list(Image.open(sheet_path).size)},
        "facilities": rows,
        "limitations": [
            "The baseline renders every furnitureZone as bg with the walker in the front lane; this does not modify data/spec.",
            "Only the comparison candidate splits one selected furniture item into bg and fg.",
            "Horizontal split lines are illustrative review inputs, not final semantic masks.",
            "An upright walking sprite is used for each comparison; seated animation remains unresolved.",
            "This is static compositor evidence, not runtime occlusion or ART-08/VC-12 acceptance.",
        ],
    }
    manifest_path = OUTPUT / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"sheet": str(sheet_path), "manifest": str(manifest_path), "checks": {row["facilityId"]: row["checks"] for row in rows}}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

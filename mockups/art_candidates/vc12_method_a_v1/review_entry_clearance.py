#!/usr/bin/env python3
"""Record design-space entry clearance evidence for five VC-12 prototypes."""

from __future__ import annotations

import json
import hashlib
import base64
from io import BytesIO
from collections import deque
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
FACILITY_SPEC = REPO / "data/spec/facility_assets_v04.json"
RUNTIME_FACILITIES = REPO / "data/facilities"
METHOD_A = ROOT / "method_a_manifest.json"
OUTPUT = ROOT / "entry_clearance_review.json"
SHEET = ROOT / "entry_clearance_review.png"
ROOM_IDS = ("lobby", "office", "apartment", "convenience", "cafe")
RESERVED_X_END = 96  # Half-open x band stated in the candidate prompts/layout.
DOOR_RECT = (45, 108, 38, 36)  # Fixed-shell SVG entry frame.


def render_furniture_alpha(room: dict, sheet_path: Path) -> Image.Image:
    """Render only the furniture crops with the compositor's SVG transforms."""
    width, height = room["targetSizePx"]
    with Image.open(sheet_path) as opened:
        source = opened.convert("RGBA")
    source_width, source_height = source.size
    data_uri = "data:image/png;base64," + base64.b64encode(sheet_path.read_bytes()).decode("ascii")
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        f'<defs><image id="furniture-sheet" width="{source_width}" height="{source_height}" href="{data_uri}"/></defs>',
    ]
    for index, item in enumerate(room["layout"]):
        crop = item["sourceCropPx"]
        target = item["targetBoxPx"]
        sx, sy = crop["x"], crop["y"]
        sw, sh = crop["width"], crop["height"]
        x, y = target["x"], target["y"]
        box_width, box_height = target["width"], target["height"]
        scale = min(box_width / sw, box_height / sh)
        rendered_width, rendered_height = sw * scale, sh * scale
        tx = x + (box_width - rendered_width) / 2 - sx * scale
        ty = y + box_height - rendered_height - sy * scale
        parts.append(
            f'<defs><clipPath id="crop-{index}" clipPathUnits="userSpaceOnUse">'
            f'<rect x="{sx}" y="{sy}" width="{sw}" height="{sh}"/>'
            "</clipPath></defs>"
        )
        parts.append(
            f'<g transform="translate({tx:.4f} {ty:.4f}) scale({scale:.6f})" clip-path="url(#crop-{index})">'
            '<use href="#furniture-sheet"/></g>'
        )
    parts.append("</svg>")
    source.close()
    image_bytes = cairosvg.svg2png(
        bytestring="\n".join(parts).encode("utf-8"),
        output_width=width,
        output_height=height,
    )
    with Image.open(BytesIO(image_bytes)) as rendered:
        return rendered.getchannel("A").copy()


def alpha_pixels_in_rect(alpha: Image.Image, rect: tuple[int, int, int, int]) -> int:
    left, top, width, height = rect
    region = alpha.crop((left, top, left + width, top + height))
    try:
        return sum(region.histogram()[1:])
    finally:
        region.close()


def reachable_nodes(entrance_id: str, links: list[dict]) -> set[str]:
    graph: dict[str, list[str]] = {}
    for link in links:
        if link.get("kind") != "walk":
            continue
        graph.setdefault(link["from"], []).append(link["to"])
        graph.setdefault(link["to"], []).append(link["from"])
    reached = {entrance_id}
    queue = deque([entrance_id])
    while queue:
        current = queue.popleft()
        for neighbor in graph.get(current, []):
            if neighbor not in reached:
                reached.add(neighbor)
                queue.append(neighbor)
    return reached


def compare_runtime_geometry(room_id: str, asset: dict, target_size: list[int]) -> dict:
    """Compare art-space dimensions and entrances with the canonical runtime definition."""
    runtime_path = RUNTIME_FACILITIES / f"{room_id}.json"
    runtime = json.loads(runtime_path.read_text(encoding="utf-8"))
    width_cells = int(runtime["widthCells"])
    height_floors = int(runtime["heightFloors"])
    runtime_size = [width_cells * 128, height_floors * 160]
    runtime_entrances = sorted(
        (
            {
                "xPx": float(entrance["xOffsetCells"]) * 128,
                "floorTopIndex": height_floors - 1 - int(entrance["floorOffset"]),
            }
            for entrance in runtime["entrances"]
        ),
        key=lambda entrance: (entrance["floorTopIndex"], entrance["xPx"]),
    )
    visual_entrances = sorted(
        (
            {"xPx": float(entrance["xPx"]), "floorTopIndex": int(entrance["floorTopIndex"])}
            for entrance in asset["entrances"]
        ),
        key=lambda entrance: (entrance["floorTopIndex"], entrance["xPx"]),
    )
    same_entrances = len(runtime_entrances) == len(visual_entrances) and all(
        actual["floorTopIndex"] == expected["floorTopIndex"]
        and abs(actual["xPx"] - expected["xPx"]) < 1e-6
        for actual, expected in zip(runtime_entrances, visual_entrances)
    )
    matches = (
        runtime.get("assetId") == room_id
        and runtime_size == target_size
        and same_entrances
    )
    return {
        "definitionPath": runtime_path.relative_to(REPO).as_posix(),
        "assetId": runtime.get("assetId"),
        "runtimeSizePx": runtime_size,
        "visualSizePx": target_size,
        "runtimeEntrances": runtime_entrances,
        "visualEntrances": visual_entrances,
        "matchesVisualSpec": matches,
    }


def main() -> None:
    spec = json.loads(FACILITY_SPEC.read_text(encoding="utf-8"))
    manifest = json.loads(METHOD_A.read_text(encoding="utf-8"))
    assets = {asset["id"]: asset for asset in spec["assets"]}
    rooms = {room["id"]: room for room in manifest["rooms"]}
    results = []
    previews: list[tuple[str, Image.Image, Image.Image, int]] = []

    for room_id in ROOM_IDS:
        asset, room = assets[room_id], rooms[room_id]
        runtime_geometry = compare_runtime_geometry(room_id, asset, room["targetSizePx"])
        entrance = asset["entrances"][0]
        entry_node = next(
            node
            for node in asset["walkNodes"]
            if node["xPx"] == entrance["xPx"]
            and node["floorTopIndex"] == entrance["floorTopIndex"]
        )
        reached = reachable_nodes(entry_node["id"], asset["walkLinks"])
        furniture_min_x = min(zone["rectPx"][0] for zone in asset["furnitureZones"])
        target_min_x = min(item["targetBoxPx"]["x"] for item in room["layout"])
        source_path = ROOT / room["sourceSheet"]
        furniture_alpha = render_furniture_alpha(room, source_path)
        furniture_alpha_bounds = furniture_alpha.getbbox()
        if furniture_alpha_bounds is None:
            raise ValueError(f"Furniture layout has no rendered alpha pixels: {room_id}")
        alpha_min_x = furniture_alpha_bounds[0]
        alpha_in_reserved = alpha_pixels_in_rect(
            furniture_alpha,
            (0, 0, RESERVED_X_END, furniture_alpha.height),
        )
        alpha_in_door = alpha_pixels_in_rect(furniture_alpha, DOOR_RECT)
        door_right = DOOR_RECT[0] + DOOR_RECT[2]
        preview_path = ROOT / f"{room_id}_method_a.png"
        preview = Image.open(preview_path).convert("RGB")
        previews.append((room_id, preview, furniture_alpha, alpha_min_x))
        results.append(
            {
                "facilityId": room_id,
                "runtimeGeometry": runtime_geometry,
                "entranceAnchorPx": {"x": entrance["xPx"], "y": entry_node["yPx"]},
                "entranceNodeId": entry_node["id"],
                "reservedEntranceBandXHalfOpenPx": [0, RESERVED_X_END],
                "doorFrameRectPx": list(DOOR_RECT),
                "minimumFurnitureZoneX": furniture_min_x,
                "minimumRenderedFurnitureTargetX": target_min_x,
                "renderedFurnitureAlphaPixelBoundsPx": list(furniture_alpha_bounds),
                "renderedFurnitureAlphaPixelsInReservedEntranceBand": alpha_in_reserved,
                "renderedFurnitureAlphaPixelsInDoorFrame": alpha_in_door,
                "minimumRenderedFurnitureAlphaX": alpha_min_x,
                "minimumGapFromDoorFrameRightPx": furniture_min_x - door_right,
                "minimumAlphaGapFromDoorFrameRightPx": round(alpha_min_x - door_right, 3),
                "activitySlotIds": [slot["id"] for slot in asset["activitySlots"]],
                "activitySlotsReachableInSpecWalkGraph": all(
                    slot["id"] in reached for slot in asset["activitySlots"]
                ),
                "allFurnitureZonesOutsideReservedEntranceBand": all(
                    zone["rectPx"][0] >= RESERVED_X_END
                    for zone in asset["furnitureZones"]
                ),
                "allRenderedFurnitureTargetsOutsideReservedEntranceBand": all(
                    item["targetBoxPx"]["x"] >= RESERVED_X_END
                    for item in room["layout"]
                ),
                "allRenderedFurnitureAlphaPixelsOutsideReservedEntranceBand": alpha_in_reserved == 0,
                "renderedFurnitureAlphaPixelsClearDoorFrame": alpha_in_door == 0,
                "renderedPreviewSha256": room["previewPngSha256"],
            }
        )

    passed = all(
        room["runtimeGeometry"]["matchesVisualSpec"]
        and room["activitySlotsReachableInSpecWalkGraph"]
        and room["allFurnitureZonesOutsideReservedEntranceBand"]
        and room["allRenderedFurnitureTargetsOutsideReservedEntranceBand"]
        and room["allRenderedFurnitureAlphaPixelsOutsideReservedEntranceBand"]
        and room["renderedFurnitureAlphaPixelsClearDoorFrame"]
        and room["minimumGapFromDoorFrameRightPx"] > 0
        and room["minimumAlphaGapFromDoorFrameRightPx"] > 0
        for room in results
    )
    evidence = {
        "schemaVersion": 3,
        "purpose": "VC-12 ART-04 candidate geometry cross-check for non-runtime prototypes",
        "alphaInspection": "CairoSVG rasterization of each source furniture crop using the compositor crop and transform; any alpha value above zero counts as an occupied pixel",
        "result": "pass_static_geometry_crosscheck" if passed else "fail",
        "interpretation": (
            "The candidate art dimensions and entrance positions match the canonical runtime "
            "facility definitions; each entrance matches a spec walk node and all activity slots "
            "are reachable in the spec graph. Rendered source alpha has no pixels in the candidate's "
            "0..96px entrance reserve or door frame. This static data cross-check does not execute "
            "game pathfinding or prove front-depth occlusion or ART-04 acceptance."
        ),
        "facilities": results,
    }
    scale = 2
    row_height = 36 + 160 * scale + 12
    sheet = Image.new("RGB", (768 * scale + 40, row_height * len(previews) + 48), "#f3f0e9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((16, 12), "VC-12 entrance reserve review | candidate overlay, not game capture", fill="#263238", font=font)
    for index, (room_id, preview, furniture_alpha, alpha_min_x) in enumerate(previews):
        y = 40 + index * row_height
        draw.text((16, y + 10), f"{room_id} | doorway x=45..83 | furniture alpha starts x={alpha_min_x:.1f}px", fill="#263238", font=font)
        enlarged = preview.resize((preview.width * scale, preview.height * scale), Image.Resampling.LANCZOS)
        px = 20
        py = y + 28
        sheet.paste(enlarged, (px, py))
        overlay = Image.new("RGBA", enlarged.size, (0, 0, 0, 0))
        overlay_draw = ImageDraw.Draw(overlay)
        overlay_draw.rectangle(
            (0, 0, (RESERVED_X_END - 1) * scale, enlarged.height - 1),
            fill=(248, 171, 55, 68),
        )
        overlay_draw.line((RESERVED_X_END * scale, 0, RESERVED_X_END * scale, enlarged.height - 1), fill=(201, 104, 20, 240), width=2)
        overlay_draw.rectangle(
            (
                DOOR_RECT[0] * scale,
                DOOR_RECT[1] * scale,
                (DOOR_RECT[0] + DOOR_RECT[2]) * scale,
                (DOOR_RECT[1] + DOOR_RECT[3]) * scale,
            ),
            outline=(24, 105, 142, 255),
            width=2,
        )
        alpha_x_scaled = round(alpha_min_x * scale)
        overlay_draw.line((alpha_x_scaled, 0, alpha_x_scaled, enlarged.height - 1), fill=(185, 42, 49, 255), width=2)
        # The contact sheet is a review overlay, not a modified source asset.
        sheet.paste(overlay, (px, py), overlay)
        preview.close()
        furniture_alpha.close()
    sheet.save(SHEET)
    evidence["reviewSheet"] = {
        "path": SHEET.name,
        "sizePx": list(sheet.size),
        "sha256": hashlib.sha256(SHEET.read_bytes()).hexdigest(),
        "overlayLegend": "amber: x=0..95 reserve; blue: SVG door frame; red: nearest rendered alpha pixel x",
    }
    sheet.close()
    OUTPUT.write_text(json.dumps(evidence, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{evidence['result']}: {len(results)} facilities -> {OUTPUT.relative_to(REPO)}")
    if not passed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

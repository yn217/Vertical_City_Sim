#!/usr/bin/env python3
"""Record design-space entry clearance evidence for five VC-12 prototypes."""

from __future__ import annotations

import json
import hashlib
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
FACILITY_SPEC = REPO / "data/spec/facility_assets_v04.json"
METHOD_A = ROOT / "method_a_manifest.json"
OUTPUT = ROOT / "entry_clearance_review.json"
SHEET = ROOT / "entry_clearance_review.png"
ROOM_IDS = ("lobby", "office", "apartment", "convenience", "cafe")
RESERVED_X_END = 96  # Half-open x band stated in the candidate prompts/layout.
DOOR_RECT = (45, 108, 38, 36)  # Fixed-shell SVG entry frame.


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


def main() -> None:
    spec = json.loads(FACILITY_SPEC.read_text(encoding="utf-8"))
    manifest = json.loads(METHOD_A.read_text(encoding="utf-8"))
    assets = {asset["id"]: asset for asset in spec["assets"]}
    rooms = {room["id"]: room for room in manifest["rooms"]}
    results = []
    previews: list[tuple[str, Image.Image, float]] = []

    for room_id in ROOM_IDS:
        asset, room = assets[room_id], rooms[room_id]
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
        source_sheet = Image.open(ROOT / room["sourceSheet"]).convert("RGBA")
        alpha_bounds = []
        for item in room["layout"]:
            crop = item["sourceCropPx"]
            target = item["targetBoxPx"]
            source_alpha_box = source_sheet.getchannel("A").crop(
                (
                    crop["x"],
                    crop["y"],
                    crop["x"] + crop["width"],
                    crop["y"] + crop["height"],
                )
            ).getbbox()
            if source_alpha_box is None:
                raise ValueError(f"Furniture crop has no alpha pixels: {room_id}")
            scale = min(
                target["width"] / crop["width"],
                target["height"] / crop["height"],
            )
            rendered_width = crop["width"] * scale
            rendered_height = crop["height"] * scale
            tx = target["x"] + (target["width"] - rendered_width) / 2 - crop["x"] * scale
            ty = target["y"] + target["height"] - rendered_height - crop["y"] * scale
            alpha_bounds.append(
                [
                    round(tx + (crop["x"] + source_alpha_box[0]) * scale, 3),
                    round(ty + (crop["y"] + source_alpha_box[1]) * scale, 3),
                    round(tx + (crop["x"] + source_alpha_box[2]) * scale, 3),
                    round(ty + (crop["y"] + source_alpha_box[3]) * scale, 3),
                ]
            )
        source_sheet.close()
        alpha_min_x = min(bounds[0] for bounds in alpha_bounds)
        door_right = DOOR_RECT[0] + DOOR_RECT[2]
        preview_path = ROOT / f"{room_id}_method_a.png"
        preview = Image.open(preview_path).convert("RGB")
        previews.append((room_id, preview, alpha_min_x))
        results.append(
            {
                "facilityId": room_id,
                "entranceAnchorPx": {"x": entrance["xPx"], "y": entry_node["yPx"]},
                "entranceNodeId": entry_node["id"],
                "reservedEntranceBandXHalfOpenPx": [0, RESERVED_X_END],
                "doorFrameRectPx": list(DOOR_RECT),
                "minimumFurnitureZoneX": furniture_min_x,
                "minimumRenderedFurnitureTargetX": target_min_x,
                "furnitureAlphaBoundsPx": alpha_bounds,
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
                "allRenderedFurnitureAlphaOutsideReservedEntranceBand": all(
                    bounds[0] >= RESERVED_X_END for bounds in alpha_bounds
                ),
                "renderedPreviewSha256": room["previewPngSha256"],
            }
        )

    passed = all(
        room["activitySlotsReachableInSpecWalkGraph"]
        and room["allFurnitureZonesOutsideReservedEntranceBand"]
        and room["allRenderedFurnitureTargetsOutsideReservedEntranceBand"]
        and room["allRenderedFurnitureAlphaOutsideReservedEntranceBand"]
        and room["minimumGapFromDoorFrameRightPx"] > 0
        and room["minimumAlphaGapFromDoorFrameRightPx"] > 0
        for room in results
    )
    evidence = {
        "schemaVersion": 1,
        "purpose": "VC-12 ART-04 design-space evidence for non-runtime prototypes",
        "result": "pass_design_coordinates_only" if passed else "fail",
        "interpretation": (
            "The entrance anchor matches a spec walk node and all activity slots are reachable "
            "in the spec graph; furniture guide rectangles and rendered target boxes stay to the "
            "right of the candidate's 0..96px entrance reserve. This does not prove rendered "
            "alpha-pixel clearance, game runtime pathing, front-depth occlusion, or ART-04 acceptance."
        ),
        "facilities": results,
    }
    scale = 2
    row_height = 36 + 160 * scale + 12
    sheet = Image.new("RGB", (768 * scale + 40, row_height * len(previews) + 48), "#f3f0e9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((16, 12), "VC-12 entrance reserve review | candidate overlay, not game capture", fill="#263238", font=font)
    for index, (room_id, preview, alpha_min_x) in enumerate(previews):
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
    sheet.save(SHEET)
    evidence["reviewSheet"] = {
        "path": SHEET.name,
        "sizePx": list(sheet.size),
        "sha256": hashlib.sha256(SHEET.read_bytes()).hexdigest(),
        "overlayLegend": "amber: x=0..95 reserve; blue: SVG door frame; red: nearest projected source-alpha x",
    }
    sheet.close()
    OUTPUT.write_text(json.dumps(evidence, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{evidence['result']}: {len(results)} facilities -> {OUTPUT.relative_to(REPO)}")
    if not passed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

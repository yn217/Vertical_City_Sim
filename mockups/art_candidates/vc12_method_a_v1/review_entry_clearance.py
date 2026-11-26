#!/usr/bin/env python3
"""Record design-space entry clearance evidence for five VC-12 prototypes."""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
FACILITY_SPEC = REPO / "data/spec/facility_assets_v04.json"
METHOD_A = ROOT / "method_a_manifest.json"
OUTPUT = ROOT / "entry_clearance_review.json"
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
    OUTPUT.write_text(json.dumps(evidence, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{evidence['result']}: {len(results)} facilities -> {OUTPUT.relative_to(REPO)}")
    if not passed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

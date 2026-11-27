#!/usr/bin/env python3
"""Build and verify the review-only VC-12 representative facility bundle."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
CANDIDATE_ROOT = ROOT / "mockups" / "art_candidates" / "vc12_method_a_v1"
OUTPUT_PATH = CANDIDATE_ROOT / "representative_facility_candidate_bundle.json"
ROOMS = {
    "lobby": {
        "image": "lobby_flat_candidate_v2/lobby_flat_candidate_v2.png",
        "manifest": "lobby_flat_candidate_v2/manifest.json",
    },
    "office": {
        "image": "flat_facility_candidates/office_flat_candidate_v1.png",
        "manifest": "flat_facility_candidates/office_flat_candidate_v1_manifest.json",
    },
    "apartment": {
        "image": "flat_facility_candidates/apartment_flat_candidate_v1.png",
        "manifest": "flat_facility_candidates/apartment_flat_candidate_v1_manifest.json",
    },
    "convenience": {
        "image": "flat_facility_candidates/convenience_flat_candidate_v1.png",
        "manifest": "flat_facility_candidates/convenience_flat_candidate_v1_manifest.json",
    },
    "cafe": {
        "image": "flat_facility_candidates/cafe_flat_candidate_v1.png",
        "manifest": "flat_facility_candidates/cafe_flat_candidate_v1_manifest.json",
    },
}
MAIN_VIEW_CAPTURE = CANDIDATE_ROOT / "lobby_flat_candidate_v2" / "main_view_3x3_1280x720.png"
MAIN_VIEW_MANIFEST = CANDIDATE_ROOT / "lobby_flat_candidate_v2" / "main_view_3x3_1280x720_manifest.json"
CONTACT_SHEET = CANDIDATE_ROOT / "flat_facility_candidates" / "flat_facility_candidates_contact_sheet.png"
CONTACT_SHEET_MANIFEST = CANDIDATE_ROOT / "flat_facility_candidates" / "flat_facility_candidates_contact_sheet_manifest.json"
ENTRY_CLEARANCE_REVIEW = CANDIDATE_ROOT / "entry_clearance_review.json"


class BundleError(ValueError):
    pass


def read_json(path: Path) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise BundleError(f"cannot read JSON {path.relative_to(ROOT)}: {error}") from error
    if not isinstance(data, dict):
        raise BundleError(f"JSON root must be an object: {path.relative_to(ROOT)}")
    return data


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require_within(path: Path, parent: Path) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(parent.resolve())
    except ValueError as error:
        raise BundleError(f"path escapes candidate root: {path}") from error
    if not resolved.is_file():
        raise BundleError(f"file does not exist: {path.relative_to(ROOT)}")
    return resolved


def image_metadata(path: Path) -> dict[str, Any]:
    try:
        with Image.open(path) as image:
            image.verify()
        with Image.open(path) as image:
            return {
                "sizePx": [int(image.width), int(image.height)],
                "mode": image.mode,
                "format": image.format,
            }
    except Exception as error:  # Pillow's decoder exceptions vary by format.
        raise BundleError(f"cannot decode image {path.relative_to(ROOT)}: {error}") from error


def entrance_points(definition: dict[str, Any]) -> list[dict[str, int | float]]:
    points = []
    for entrance in definition.get("entrances", []):
        points.append({
            "x": float(entrance["xOffsetCells"]) * 128,
            "floorIndex": int(entrance["floorOffset"]),
        })
    return points


def build_room(room_id: str, files: dict[str, str]) -> dict[str, Any]:
    image_path = require_within(CANDIDATE_ROOT / files["image"], CANDIDATE_ROOT)
    source_manifest_path = require_within(CANDIDATE_ROOT / files["manifest"], CANDIDATE_ROOT)
    definition_path = ROOT / "data" / "facilities" / f"{room_id}.json"
    definition = read_json(definition_path)
    source_manifest = read_json(source_manifest_path)
    if definition.get("id") != room_id:
        raise BundleError(f"facility definition ID mismatch: {definition_path.relative_to(ROOT)}")
    if source_manifest.get("status") != "candidate_review_only":
        raise BundleError(f"source manifest is not marked review-only: {source_manifest_path.relative_to(ROOT)}")
    if str(source_manifest.get("facilityLoRA", "")).lower() != "none":
        raise BundleError(f"facility LoRA must be none: {source_manifest_path.relative_to(ROOT)}")

    source_info = source_manifest.get("sourceImage", {})
    source_image_path = require_within(source_manifest_path.parent / str(source_info.get("path", "")), CANDIDATE_ROOT)
    source_hash = sha256(source_image_path)
    if source_hash != source_info.get("sha256"):
        raise BundleError(f"source image hash mismatch: {source_image_path.relative_to(ROOT)}")

    output_name = image_path.name
    output_info = source_manifest.get("outputs", {}).get(output_name)
    if not isinstance(output_info, dict):
        raise BundleError(f"source manifest does not describe candidate output {output_name}")
    output_meta = image_metadata(image_path)
    expected_size = [int(definition["widthCells"]) * 128, int(definition["heightFloors"]) * 160]
    if output_meta["sizePx"] != expected_size:
        raise BundleError(f"{room_id} candidate is {output_meta['sizePx']}, expected {expected_size}")
    if output_info.get("sizePx") != expected_size:
        raise BundleError(f"{room_id} source manifest output dimensions do not match runtime geometry")
    output_hash = sha256(image_path)
    if output_hash != output_info.get("sha256"):
        raise BundleError(f"candidate image hash mismatch: {image_path.relative_to(ROOT)}")

    declared_anchors = source_manifest.get("entranceAnchorPx")
    if declared_anchors is None:
        declared_anchors = source_manifest.get("runtimeDefinitionCrosscheck", {}).get("previewEntranceAnchorPx")
    expected_entrances = entrance_points(definition)
    if not isinstance(declared_anchors, dict) or not expected_entrances:
        raise BundleError(f"{room_id} entrance anchor evidence is missing")
    if float(declared_anchors.get("x", -1)) != expected_entrances[0]["x"]:
        raise BundleError(f"{room_id} entrance x does not match runtime definition")
    if int(declared_anchors.get("y", -1)) != 144:
        raise BundleError(f"{room_id} entrance floor line must be y=144")
    if float(source_manifest.get("floorLineY", 144)) != 144:
        raise BundleError(f"{room_id} source manifest floor line must be y=144")

    generation_tool = str(source_manifest.get("generationTool", "")).strip()
    if "chatgpt imagegen" not in generation_tool.lower():
        raise BundleError(f"{room_id} generation tool is not documented as ChatGPT ImageGen")

    return {
        "id": room_id,
        "status": "candidate_review_only",
        "candidateImage": image_path.relative_to(ROOT).as_posix(),
        "candidateImageSha256": output_hash,
        "candidateImageSizePx": output_meta["sizePx"],
        "candidateImageMode": output_meta["mode"],
        "expectedRuntimeDimensionsPx": expected_size,
        "sourceManifest": source_manifest_path.relative_to(ROOT).as_posix(),
        "sourceManifestSha256": sha256(source_manifest_path),
        "sourceImage": source_image_path.relative_to(ROOT).as_posix(),
        "sourceImageSha256": source_hash,
        "generationTool": generation_tool,
        "facilityLoRA": "none",
        "entrances": expected_entrances,
        "floorAnchorsPx": [144 + 160 * index for index in range(int(definition["heightFloors"]))],
        "rightsStatus": "not_approved_for_distribution",
        "imageAcceptance": "pending_owner_visual_review",
    }


def main() -> int:
    try:
        facilities = [build_room(room_id, files) for room_id, files in ROOMS.items()]
        entry_review_path = require_within(ENTRY_CLEARANCE_REVIEW, CANDIDATE_ROOT)
        entry_review = read_json(entry_review_path)
        if entry_review.get("result") != "pass_static_geometry_crosscheck":
            raise BundleError("entry clearance review is not marked as a passing static geometry cross-check")
        entry_records = {
            str(record.get("facilityId", "")): record
            for record in entry_review.get("facilities", [])
            if isinstance(record, dict)
        }
        activity_review_records = []
        for facility in facilities:
            record = entry_records.get(facility["id"])
            if not isinstance(record, dict):
                raise BundleError(f"entry clearance review is missing {facility['id']}")
            geometry = record.get("runtimeGeometry", {})
            activity_ids = record.get("activitySlotIds", [])
            if (
                not isinstance(geometry, dict)
                or geometry.get("matchesVisualSpec") is not True
                or not activity_ids
                or record.get("activitySlotsReachableInSpecWalkGraph") is not True
                or int(record.get("renderedFurnitureAlphaPixelsInReservedEntranceBand", -1)) != 0
            ):
                raise BundleError(f"entry/activity geometry review is incomplete for {facility['id']}")
            activity_review_records.append({
                "facilityId": facility["id"],
                "activitySlotIds": activity_ids,
                "activitySlotCount": len(activity_ids),
                "activitySlotsReachableInStaticSpecWalkGraph": True,
                "renderedFurnitureAlphaPixelsInReservedEntranceBand": 0,
            })
        activity_slot_count = sum(record["activitySlotCount"] for record in activity_review_records)
        contact_sheet = require_within(CONTACT_SHEET, CANDIDATE_ROOT)
        contact_manifest_path = require_within(CONTACT_SHEET_MANIFEST, CANDIDATE_ROOT)
        contact_manifest = read_json(contact_manifest_path)
        contact_meta = image_metadata(contact_sheet)
        contact_hash = sha256(contact_sheet)
        if contact_meta["sizePx"] != contact_manifest.get("sizePx") or contact_hash != contact_manifest.get("outputSha256"):
            raise BundleError("contact sheet dimensions or SHA-256 do not match its manifest")
        contact_rows = contact_manifest.get("rows", [])
        if len(contact_rows) != len(facilities):
            raise BundleError("contact sheet must contain exactly five representative facilities")
        for facility, row in zip(facilities, contact_rows):
            candidate = row.get("flatCandidate", {})
            contact_candidate_path = (CANDIDATE_ROOT / str(candidate.get("path", ""))).resolve()
            if (
                not contact_candidate_path.is_file()
                or contact_candidate_path.relative_to(ROOT.resolve()).as_posix() != facility["candidateImage"]
                or candidate.get("sha256") != facility["candidateImageSha256"]
            ):
                raise BundleError(f"contact sheet candidate source does not match bundle for {facility['id']}")
        main_view = None
        if MAIN_VIEW_CAPTURE.is_file() or MAIN_VIEW_MANIFEST.is_file():
            if not MAIN_VIEW_CAPTURE.is_file() or not MAIN_VIEW_MANIFEST.is_file():
                raise BundleError("main-view capture and manifest must either both exist or both be absent")
            capture = require_within(MAIN_VIEW_CAPTURE, CANDIDATE_ROOT)
            capture_manifest = require_within(MAIN_VIEW_MANIFEST, CANDIDATE_ROOT)
            manifest = read_json(capture_manifest)
            meta = image_metadata(capture)
            actual_hash = sha256(capture)
            if meta["sizePx"] != manifest.get("captureSizePx") or actual_hash != manifest.get("captureSha256"):
                raise BundleError("main-view capture dimensions or SHA-256 do not match its manifest")
            if manifest.get("lobbyCandidate") != "flat_v2" or manifest.get("runtimeAssetRegistryChanged") is not False:
                raise BundleError("main-view capture must be the review-only lobby-v2 fixture")
            floor_mapping = manifest.get("floorMapping", {})
            if floor_mapping.get("stepPx") != 30.0 or floor_mapping.get("bandPx") != 3.0:
                raise BundleError("main-view capture must use the owner-selected 30px floor step and 3px band")
            placements = manifest.get("placements", [])
            if len(placements) != 9:
                raise BundleError(f"main-view capture must contain nine facility placements; got {len(placements)}")
            access_review = manifest.get("facilityAccessReview", {})
            if not isinstance(access_review, dict):
                raise BundleError("main-view capture is missing its facility access review")
            access_records = access_review.get("facilities", [])
            if (
                access_review.get("status") != "static_fixture_routes_reachable"
                or access_review.get("fixtureTransportLifecycleOverride") is not True
                or access_review.get("persistentGameStateModified") is not False
                or len(access_records) != len(placements)
                or any(record.get("reachableFromBuildingEntrance") is not True for record in access_records)
            ):
                raise BundleError("main-view fixture must record a reachable entrance route for every facility placement")
            if any(float(record.get("routeCostSeconds", -1)) < 0 for record in access_records):
                raise BundleError("main-view fixture has an invalid facility route cost")
            facility_by_id = {facility["id"]: facility for facility in facilities}
            for placement in placements:
                facility_id = str(placement.get("facilityId", ""))
                facility = facility_by_id.get(facility_id)
                if facility is None:
                    raise BundleError(f"main-view capture contains unknown facility {facility_id!r}")
                expected_image = f"res://{facility['candidateImage']}"
                if placement.get("sourceImage") != expected_image:
                    raise BundleError(f"main-view capture uses an unexpected image for {facility_id}")
                if placement.get("sourceSha256") != facility["candidateImageSha256"]:
                    raise BundleError(f"main-view capture image hash does not match the bundle for {facility_id}")
            main_view = {
                "image": capture.relative_to(ROOT).as_posix(),
                "sha256": actual_hash,
                "sizePx": meta["sizePx"],
                "manifest": capture_manifest.relative_to(ROOT).as_posix(),
                "manifestSha256": sha256(capture_manifest),
                "floorMappingPx": floor_mapping,
                "facilityPlacementCount": len(placements),
                "reachableFacilityEntranceCount": len(access_records),
                "status": "review_capture_only_not_gameplay_acceptance",
            }

        bundle = {
            "schemaVersion": 1,
            "id": "vc12_representative_facility_candidate_bundle",
            "purpose": "Consolidated review index for the five representative facility art candidates.",
            "status": "candidate_review_only",
            "runtimeAssetRegistryChanged": False,
            "approvedArtDirection": {
                "projection": "front_flat_2d",
                "generationTool": "ChatGPT ImageGen",
                "facilityLoRA": "none",
                "floorStepPx": 30,
                "floorBandPx": 3,
            },
            "facilityCount": len(facilities),
            "facilities": facilities,
            "entryAndActivityGeometryReview": {
                "sourceFile": entry_review_path.relative_to(ROOT).as_posix(),
                "sourceSha256": sha256(entry_review_path),
                "status": "static_geometry_and_spec_graph_only",
                "facilityCount": len(activity_review_records),
                "activitySlotCount": activity_slot_count,
                "facilities": activity_review_records,
            },
            "contactSheet": {
                "image": contact_sheet.relative_to(ROOT).as_posix(),
                "sha256": contact_hash,
                "sizePx": contact_meta["sizePx"],
                "manifest": contact_manifest_path.relative_to(ROOT).as_posix(),
                "manifestSha256": sha256(contact_manifest_path),
                "status": "same_scale_current_vs_candidate_review_only",
            },
            "mainGameReviewCapture": main_view,
            "acceptance": {
                "imageStyleAndContent": "pending_owner_visual_review",
                "rightsAndDistribution": "pending_source_review",
                "foregroundOcclusion": "pending_semantic_masks_and_owner_decision",
                "runtimeRegistration": "prohibited_until_art_and_rights_acceptance",
            },
            "limitations": [
                "This bundle verifies files, dimensions, metadata, runtime-derived entrance anchors, hashes, static fixture route reachability to facility entrances, and static facility-spec graph reachability to activity slots.",
                "The main-game capture is a static 3-floor/9-facility preview. Its disposable fixture temporarily activates transport connectors to verify that each defined entrance can route from the building entrance; it does not verify construction timing, interior pathfinding, collision, or operations. Activity-slot paths come from the static facility-spec walk graph, not runtime pathfinding.",
                "Candidate textures remain under mockups/; no runtime facility asset or assetId is assigned by this tool.",
                "The character candidates use a separate model/character rights review and are not covered by this facility bundle.",
            ],
        }
        OUTPUT_PATH.write_text(json.dumps(bundle, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    except (BundleError, KeyError, TypeError, ValueError) as error:
        print(f"VC-12 candidate bundle failed: {error}")
        return 1

    print(f"PASS VC-12 review bundle: {len(facilities)} facilities, exact runtime dimensions/anchors and source/output hashes")
    if "activity_slot_count" in locals():
        print(f"PASS static facility walk graphs: {len(facilities)} facilities, {activity_slot_count} reachable activity slots; runtime pathfinding still covers entrances only")
    if main_view is not None:
        print(f"PASS main-game capture: {main_view['sizePx'][0]}x{main_view['sizePx'][1]}, {main_view['facilityPlacementCount']} placements, {main_view['reachableFacilityEntranceCount']} reachable entrances, {main_view['floorMappingPx']}")
    print(f"Wrote {OUTPUT_PATH.relative_to(ROOT).as_posix()} (candidate only; rights and owner acceptance remain pending)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

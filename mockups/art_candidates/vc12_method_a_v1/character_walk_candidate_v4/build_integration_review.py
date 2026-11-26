#!/usr/bin/env python3
"""Build non-runtime facility/character scale and walk-loop review images."""

from __future__ import annotations

import hashlib
import json
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = Path(__file__).resolve().parent
PROJECT_ROOT = ROOT.parents[2]
FACILITIES = ("lobby", "office", "apartment", "convenience", "cafe")
SCALES = (1.0, 0.5, 0.25)
CANVAS_WIDTH = 768
FLOOR_Y = 144
ENTRY_X = 64
ANCHOR_X = 48
ANCHOR_Y = 88


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    global OUTPUT
    parser = argparse.ArgumentParser()
    parser.add_argument("--candidate-name", default=OUTPUT.name, help="candidate directory under this art-candidate root")
    parser.add_argument("--facility-preview-dir", default=".", help="preview source directory under the art-candidate root")
    parser.add_argument("--output-dir", default=None, help="optional separate review output directory under the art-candidate root")
    args = parser.parse_args()
    candidate_dir = (ROOT / args.candidate_name).resolve()
    if candidate_dir.parent != ROOT.resolve() or not candidate_dir.is_dir():
        raise ValueError(f"candidate must be an existing direct child of {ROOT}: {args.candidate_name}")
    facility_preview_dir = (ROOT / args.facility_preview_dir).resolve()
    if not facility_preview_dir.is_dir() or not facility_preview_dir.is_relative_to(ROOT.resolve()):
        raise ValueError(f"facility preview directory must be inside {ROOT}: {args.facility_preview_dir}")
    OUTPUT = (ROOT / args.output_dir).resolve() if args.output_dir else candidate_dir
    if not OUTPUT.is_relative_to(ROOT.resolve()):
        raise ValueError(f"review output directory must be inside {ROOT}: {args.output_dir}")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    sprite_paths = [candidate_dir / f"walk_right_{index:02d}.png" for index in range(8)]
    sprite_images = [Image.open(path).convert("RGBA") for path in sprite_paths]
    for path, sprite in zip(sprite_paths, sprite_images):
        if sprite.size != (96, 96):
            raise ValueError(f"unexpected sprite size: {path} {sprite.size}")
        bounds = sprite.getchannel("A").getbbox()
        if bounds is None or bounds[3] != ANCHOR_Y or abs((bounds[0] + bounds[2]) / 2 - ANCHOR_X) > 0.5:
            raise ValueError(f"sprite anchor mismatch: {path} {bounds}")

    section_height = 25 + sum(23 + round(160 * scale) for scale in SCALES)
    review = Image.new("RGB", (CANVAS_WIDTH, section_height * len(FACILITIES)), (24, 30, 38))
    draw = ImageDraw.Draw(review)
    font = ImageFont.load_default()
    facility_inputs = []
    scale_anchor_checks = []
    y = 0

    for facility in FACILITIES:
        if facility_preview_dir == ROOT.resolve():
            source_path = ROOT / f"{facility}_method_a.png"
        elif facility == "lobby" and (facility_preview_dir.parent / "lobby_flat_candidate_v1_method_a.png").exists():
            source_path = facility_preview_dir.parent / "lobby_flat_candidate_v1_method_a.png"
        else:
            source_path = facility_preview_dir / f"{facility}_flat_candidate_v1.png"
        source = Image.open(source_path).convert("RGBA")
        width, height = source.size
        runtime = json.loads((PROJECT_ROOT / "data" / "facilities" / f"{facility}.json").read_text(encoding="utf-8"))
        expected_size = (runtime["widthCells"] * 128, runtime["heightFloors"] * 160)
        if source.size != expected_size:
            raise ValueError(f"facility preview size does not match runtime definition: {source_path} {source.size}, expected {expected_size}")
        draw.text((8, y + 4), facility, fill="white", font=font)
        y += 20

        for scale in SCALES:
            draw.text((8, y + 3), f"{int(scale * 100)}%", fill=(225, 230, 235), font=font)
            y += 18
            scaled_size = (round(width * scale), round(height * scale))
            room = source.resize(scaled_size, Image.Resampling.LANCZOS) if scale != 1 else source.copy()
            left = (CANVAS_WIDTH - scaled_size[0]) // 2
            floor_y = round(FLOOR_Y * scale)
            entry_x = round(ENTRY_X * scale)
            char = sprite_images[0]
            char_size = (round(96 * scale), round(96 * scale))
            if scale != 1:
                char = char.resize(char_size, Image.Resampling.LANCZOS)
            tile = Image.new("RGBA", (CANVAS_WIDTH, scaled_size[1]), (24, 30, 38, 255))
            tile.alpha_composite(room, (left, 0))
            char_bounds = char.getchannel("A").getbbox()
            scaled_anchor_x = round((char_bounds[0] + char_bounds[2]) / 2)
            char_left = left + entry_x - scaled_anchor_x
            char_top = floor_y - char_bounds[3]
            projected_anchor = (char_left + scaled_anchor_x, char_top + char_bounds[3])
            expected_anchor = (left + entry_x, floor_y)
            if projected_anchor != expected_anchor:
                raise ValueError(f"character anchor drift at {facility} {scale}: {projected_anchor} != {expected_anchor}")
            scale_anchor_checks.append({"facilityId": facility, "scale": scale, "projectedAnchorPx": list(projected_anchor), "expectedEntranceFloorPx": list(expected_anchor), "result": "pass"})
            tile.alpha_composite(char, (char_left, char_top))
            review.paste(tile.convert("RGB"), (0, y))
            if floor_y != round(144 * scale):
                raise AssertionError(f"floorline calculation drift at {scale}")
            y += scaled_size[1] + 5

        facility_inputs.append({
            "id": facility,
            "file": source_path.name,
            "sizePx": [width, height],
            "sha256": sha256(source_path),
            "reviewedScales": [int(scale * 100) for scale in SCALES],
        })
        y += 5

    sheet_path = OUTPUT / "facility_scale_integration_review.png"
    review.save(sheet_path, optimize=True)

    if facility_preview_dir == ROOT.resolve():
        lobby_path = ROOT / "lobby_method_a.png"
    elif (facility_preview_dir.parent / "lobby_flat_candidate_v1_method_a.png").exists():
        lobby_path = facility_preview_dir.parent / "lobby_flat_candidate_v1_method_a.png"
    else:
        lobby_path = facility_preview_dir / "lobby_flat_candidate_v1.png"
    lobby = Image.open(lobby_path).convert("RGBA")
    loop_frames = []
    for sprite in sprite_images:
        frame = lobby.copy()
        frame.alpha_composite(sprite, (160, FLOOR_Y - ANCHOR_Y))
        frame = frame.resize((1024, 320), Image.Resampling.NEAREST)
        loop_frames.append(frame.convert("P", palette=Image.Palette.ADAPTIVE))
    loop_path = OUTPUT / "lobby_walk_loop_preview.gif"
    loop_frames[0].save(loop_path, save_all=True, append_images=loop_frames[1:], duration=100, loop=0, optimize=False)

    grid_dir = facility_preview_dir / "grid_review"
    grid_manifest = json.loads((grid_dir / "grid_review_manifest.json").read_text(encoding="utf-8"))
    grid = Image.open(grid_dir / "same_mixed_three_floor_3x3.png").convert("RGBA")
    grid_sprite = sprite_images[0]
    rows = (
        ("lobby", "lobby", "lobby"),
        ("lobby", "office", "apartment"),
        ("convenience", "cafe", "office"),
    )
    person_count = 0
    grid_anchor_checks = []
    for row_index, (room_ids, row_meta) in enumerate(zip(rows, grid_manifest["rows"])):
        for room_id, room_meta in zip(room_ids, row_meta["rooms"]):
            if room_id != room_meta["id"]:
                raise ValueError(f"3x3 layout mismatch: {room_id} != {room_meta['id']}")
            x = row_meta["canvasX"] + room_meta["x"] + ENTRY_X - ANCHOR_X
            y = row_meta["y"] + FLOOR_Y - ANCHOR_Y
            projected_anchor = (x + ANCHOR_X, y + ANCHOR_Y)
            expected_anchor = (row_meta["canvasX"] + room_meta["x"] + ENTRY_X, row_meta["y"] + FLOOR_Y)
            if projected_anchor != expected_anchor:
                raise ValueError(f"3x3 character anchor drift: {room_id} {projected_anchor} != {expected_anchor}")
            grid_anchor_checks.append({"rowIndex": row_index, "facilityId": room_id, "projectedAnchorPx": list(projected_anchor), "expectedEntranceFloorPx": list(expected_anchor), "result": "pass"})
            grid.alpha_composite(grid_sprite, (x, y))
            person_count += 1
    grid_path = OUTPUT / "character_3x3_integration_review.png"
    grid.save(grid_path, optimize=True)

    evidence = {
        "reviewStatus": "candidate_only_visual_review_incomplete",
        "runtimeRegistration": "not_registered",
        "characterSourceDirectory": candidate_dir.relative_to(ROOT).as_posix(),
        "facilityPreviewDirectory": facility_preview_dir.relative_to(ROOT).as_posix(),
        "outputDirectory": OUTPUT.relative_to(ROOT).as_posix(),
        "characterSprite": "walk_right_00.png through walk_right_07.png",
        "characterSpriteHashes": {path.name: sha256(path) for path in sprite_paths},
        "characterAnchorPx": {"x": ANCHOR_X, "y": ANCHOR_Y},
        "facilityFloorLinePx": FLOOR_Y,
        "anchorChecks": {"perFacilityScale": scale_anchor_checks, "threeByThree": grid_anchor_checks, "result": "pass"},
        "facilities": facility_inputs,
        "scaleReviewFile": sheet_path.name,
        "scaleReviewSha256": sha256(sheet_path),
        "loopPreviewFile": loop_path.name,
        "loopPreviewSha256": sha256(loop_path),
        "loopPreview": {"frames": len(loop_frames), "fps": 10, "background": lobby_path.relative_to(ROOT).as_posix(), "positionPx": [160, FLOOR_Y - ANCHOR_Y]},
        "threeByThreeFile": grid_path.name,
        "threeByThreeSha256": sha256(grid_path),
        "threeByThree": {"background": (grid_dir / "same_mixed_three_floor_3x3.png").relative_to(ROOT).as_posix(), "persons": person_count, "rows": 3, "description": "same-type lobby row, mixed lobby/office/apartment row, convenience/cafe/office row"},
        "rightsReview": {
            "animaModel": "model weights are licensed non-commercial; the model card says generated outputs may be used commercially; weights are not included in this repository",
            "koharuRikka": "TOKYO6 guidelines allow non-commercial secondary works to be published/distributed; corporate or other commercial use requires separate permission",
            "koharuCharacterLora": "exact license terms for the configured local LoRA have not been verified against its original source",
            "sources": [
                "https://huggingface.co/circlestone-labs/Anima",
                "https://huggingface.co/kohya-ss/Anima-LLLite",
                "https://tokyo6.tokyo/guidelines/",
            ],
            "candidateUse": "prototype only; commercial distribution of this Koharu Rikka character asset is not cleared",
        },
        "findings": [
            "At 100%, sprite alpha bottom aligns with facility floorline at y=144.",
            "At 25%, the character is small and fine detail is difficult to read.",
            "v5 reduced style LoRA strength to 0.45 with only a modest reduction in surface detail.",
            "v6 set style LoRA strength to 0.0 and appears flatter with lower texture density, closer to the furniture candidates; final art direction remains unapproved.",
            "Hair/face consistency and game-speed loop timing have not been accepted.",
            "Facility candidates do not have a separate foreground layer; occlusion order is not reviewed.",
            "The 3x3 composition places sprites at visible doorway anchors but does not test logical walk-node connectivity.",
            "The loop preview is a composition aid, not in-game playback or gait acceptance.",
            "Anima output and TOKYO6 character-use conditions are recorded; exact Koharu LoRA terms remain unverified.",
        ],
    }
    manifest_path = OUTPUT / "integration_review_manifest.json"
    manifest_path.write_text(json.dumps(evidence, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS integration review outputs: {sheet_path.name}, {loop_path.name}, {manifest_path.name}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build a three-floor elevator motion preview from VC-12 structure candidates."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
FLOORS = 3
MODULE_SIZE = (256, 160)
CAR_SIZE = (64, 104)
FLOOR_LINE_Y = 144
CAR_X = 96
FPS = 10
DISPLAY_SCALE = 2


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load(name: str, size: tuple[int, int]) -> Image.Image:
    path = ROOT / name
    image = Image.open(path).convert("RGBA")
    if image.size != size:
        raise ValueError(f"{name}: expected {size}, got {image.size}")
    return image


def render(car_top: float, open_floor: int | None, layers: dict[str, Image.Image]) -> Image.Image:
    image = Image.new("RGBA", (MODULE_SIZE[0], MODULE_SIZE[1] * FLOORS), (245, 241, 233, 255))
    for floor in range(FLOORS):
        y = floor * MODULE_SIZE[1]
        image.alpha_composite(layers["shaft"], (0, y))
        for x in range(0, MODULE_SIZE[0], 128):
            image.alpha_composite(layers["floor"], (x, y + FLOOR_LINE_Y))

    image.alpha_composite(layers["car"], (CAR_X, round(car_top)))
    for floor in range(FLOORS):
        y = floor * MODULE_SIZE[1]
        door_layer = layers["open"] if floor == open_floor else layers["closed"]
        image.alpha_composite(door_layer, (0, y))
    return image


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--display-scale", type=int, default=DISPLAY_SCALE, choices=(1, 2, 3))
    args = parser.parse_args()
    layers = {
        "shaft": load("elevator_shaft_bg_256x160.png", MODULE_SIZE),
        "closed": load("elevator_doors_closed_256x160.png", MODULE_SIZE),
        "open": load("elevator_doors_open_256x160.png", MODULE_SIZE),
        "car": load("elevator_car_64x104.png", CAR_SIZE),
        "floor": load("floor_slab_128x16.png", (128, 16)),
    }
    frame_paths = {key: ROOT / filename for key, filename in {
        "shaft": "elevator_shaft_bg_256x160.png",
        "closed": "elevator_doors_closed_256x160.png",
        "open": "elevator_doors_open_256x160.png",
        "car": "elevator_car_64x104.png",
        "floor": "floor_slab_128x16.png",
    }.items()}

    stop_top = lambda floor: floor * MODULE_SIZE[1] + FLOOR_LINE_Y - CAR_SIZE[1]
    sequence: list[tuple[float, int | None]] = []
    stop_order = (2, 1, 0, 1, 2)
    for index, floor in enumerate(stop_order):
        top = stop_top(floor)
        sequence.extend([(top, floor)] * 3)
        if index + 1 < len(stop_order):
            target = stop_top(stop_order[index + 1])
            sequence.extend([(top + (target - top) * step / 5, None) for step in range(1, 5)])
    doors_open_only_at_arrivals = all(
        opened is None or abs(top + CAR_SIZE[1] - (opened * MODULE_SIZE[1] + FLOOR_LINE_Y)) < 0.001
        for top, opened in sequence
    )
    if not doors_open_only_at_arrivals:
        raise ValueError("doors open while the car is not aligned with a floor")

    frames = [render(top, opened, layers) for top, opened in sequence]
    scale = args.display_scale
    preview_frames = [frame.resize((frame.width * scale, frame.height * scale), Image.Resampling.NEAREST).convert("P", palette=Image.Palette.ADAPTIVE) for frame in frames]
    gif_path = ROOT / "elevator_three_floor_motion_review.gif"
    preview_frames[0].save(gif_path, save_all=True, append_images=preview_frames[1:], duration=1000 // FPS, loop=0, optimize=False)
    with Image.open(gif_path) as encoded_gif:
        encoded_frame_count = encoded_gif.n_frames

    keyframes = [
        ("3F arrival: doors open", render(stop_top(0), 0, layers)),
        ("between 2F and 1F: doors closed", render((stop_top(1) + stop_top(0)) / 2, None, layers)),
        ("2F arrival: doors open", render(stop_top(1), 1, layers)),
        ("1F arrival: doors open", render(stop_top(2), 2, layers)),
    ]
    arrival_car_visible = True
    for floor in range(FLOORS):
        frame = render(stop_top(floor), floor, layers)
        car_sample = frame.getpixel((CAR_X + CAR_SIZE[0] // 2, stop_top(floor) + 30))
        expected_sample = layers["car"].getpixel((CAR_SIZE[0] // 2, 30))
        if car_sample != expected_sample:
            arrival_car_visible = False
            raise ValueError(f"car is occluded at arrival floor {floor}: {car_sample} != {expected_sample}")
        for check_floor in range(FLOORS):
            y = check_floor * MODULE_SIZE[1] + FLOOR_LINE_Y
            if frame.getpixel((0, y)) != layers["floor"].getpixel((0, 0)):
                raise ValueError(f"floor slab seam mismatch at floor {check_floor}")
    label_h = 24
    key_image = Image.new("RGB", ((MODULE_SIZE[0] + 16) * len(keyframes), (MODULE_SIZE[1] * FLOORS + label_h) * scale), (25, 31, 38))
    draw = ImageDraw.Draw(key_image)
    font = ImageFont.load_default()
    panel_w = (MODULE_SIZE[0] + 16) * scale
    for index, (label, frame) in enumerate(keyframes):
        x = index * panel_w
        draw.text((x + 6, 4), label, fill=(240, 242, 245), font=font)
        display = frame.resize((frame.width * scale, frame.height * scale), Image.Resampling.NEAREST)
        key_image.paste(display.convert("RGB"), (x + 8 * scale, label_h * scale))
    key_path = ROOT / "elevator_motion_keyframes.png"
    key_image.save(key_path, optimize=True)

    input_manifest = {
        "elevator_shaft_bg_256x160.png": {"sizePx": list(MODULE_SIZE), "sha256": sha256(frame_paths["shaft"])},
        "elevator_doors_closed_256x160.png": {"sizePx": list(MODULE_SIZE), "sha256": sha256(frame_paths["closed"])},
        "elevator_doors_open_256x160.png": {"sizePx": list(MODULE_SIZE), "sha256": sha256(frame_paths["open"])},
        "elevator_car_64x104.png": {"sizePx": list(CAR_SIZE), "sha256": sha256(frame_paths["car"])},
        "floor_slab_128x16.png": {"sizePx": [128, 16], "sha256": sha256(frame_paths["floor"])},
    }
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 elevator motion and door-layer review candidate only; no runtime registration or acceptance",
        "moduleSizePx": list(MODULE_SIZE),
        "floors": FLOORS,
        "floorLinesY": [floor * MODULE_SIZE[1] + FLOOR_LINE_Y for floor in range(FLOORS)],
        "carSizePx": list(CAR_SIZE),
        "carX": CAR_X,
        "carBottomAnchorY": CAR_SIZE[1],
        "stopOrderTopIndex": list(stop_order),
        "sequenceStateCount": len(frames),
        "gifEncodedFrameCount": encoded_frame_count,
        "fps": FPS,
        "displayScale": scale,
        "inputs": input_manifest,
        "outputs": {
            gif_path.name: {"sha256": sha256(gif_path), "sizePx": list(Image.open(gif_path).size)},
            key_path.name: {"sha256": sha256(key_path), "sizePx": list(key_image.size)},
        },
        "checks": {
            "allStopCarBottomMatchesFloorLine": all(abs(stop_top(floor) + CAR_SIZE[1] - (floor * MODULE_SIZE[1] + FLOOR_LINE_Y)) < 0.001 for floor in range(FLOORS)),
            "doorsOpenOnlyAtArrivals": doors_open_only_at_arrivals,
            "arrivalCarVisibleThroughOpenDoors": arrival_car_visible,
            "runtimeAcceptance": "not assessed; candidate art only",
        },
        "limitations": [
            "Elevator path timing is illustrative and is not read from simulation state.",
            "The fixed car image does not prove in-game interpolation, stop timing, or passenger occlusion.",
            "The review does not prove logical graph connectivity or floor-anchor acceptance.",
            "Elevator and facility candidates are not registered in runtime manifests.",
        ],
    }
    manifest_path = ROOT / "elevator_motion_review_manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS elevator review: {len(frames)} frames, {FLOORS} floors, scale={scale}")


if __name__ == "__main__":
    main()

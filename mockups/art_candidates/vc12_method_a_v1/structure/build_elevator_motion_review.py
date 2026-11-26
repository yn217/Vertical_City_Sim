#!/usr/bin/env python3
"""Build a three-floor elevator motion preview from VC-12 structure candidates."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
PROJECT_ROOT = ROOT.parents[3]
FLOORS = 3
MODULE_SIZE = (256, 160)
CAR_SIZE = (64, 104)
FLOOR_LINE_Y = 144
CAR_X = 96
FPS = 10
DISPLAY_SCALE = 2
SIM_STEP_MS = 500
PREVIEW_TIME_SCALE = 5
FLOOR_METERS = 4.0


def runtime_constant(name: str) -> int | float:
    source = (PROJECT_ROOT / "src" / "transport" / "transport_system.gd").read_text(encoding="utf-8")
    match = re.search(rf"const\s+{re.escape(name)}:\s*(?:int|float)\s*=\s*([0-9_.]+)", source)
    if not match:
        raise ValueError(f"could not read runtime constant {name}")
    value = match.group(1).replace("_", "")
    return float(value) if "." in value else int(value)


def elevator_kinematics() -> tuple[float, float]:
    data = json.loads((PROJECT_ROOT / "data" / "transport" / "elevator_standard.json").read_text(encoding="utf-8"))
    return float(data["speedMps"]), float(data["accelerationMps2"])


def travel_ms(floor_delta: int, speed: float, acceleration: float) -> int:
    distance = abs(floor_delta) * FLOOR_METERS
    if distance <= 0.0:
        return 0
    if distance <= speed * speed / acceleration:
        seconds = 2.0 * (distance / acceleration) ** 0.5
    else:
        seconds = 2.0 * speed / acceleration + (distance - speed * speed / acceleration) / speed
    return round(seconds * 1000.0)


def runtime_position(from_index: int, to_index: int, elapsed_ms: int, speed: float, acceleration: float) -> float:
    distance = abs(to_index - from_index) * FLOOR_METERS
    total = travel_ms(to_index - from_index, speed, acceleration) / 1000.0
    time = min(max(elapsed_ms / 1000.0, 0.0), total)
    if distance <= speed * speed / acceleration:
        half = total / 2.0
        moved = 0.5 * acceleration * time * time if time <= half else distance - 0.5 * acceleration * (total - time) ** 2
    else:
        acceleration_time = speed / acceleration
        if time <= acceleration_time:
            moved = 0.5 * acceleration * time * time
        elif time <= total - acceleration_time:
            moved = 0.5 * acceleration * acceleration_time * acceleration_time + speed * (time - acceleration_time)
        else:
            moved = distance - 0.5 * acceleration * (total - time) ** 2
    direction = (to_index > from_index) - (to_index < from_index)
    return from_index + direction * moved / FLOOR_METERS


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
    speed, acceleration = elevator_kinematics()
    runtime_floor_meters = float(runtime_constant("FLOOR_METERS"))
    if abs(runtime_floor_meters - FLOOR_METERS) > 0.000001:
        raise ValueError(f"preview floor distance {FLOOR_METERS}m differs from runtime {runtime_floor_meters}m")
    door_open_ms = int(runtime_constant("DOOR_OPEN_MS"))
    door_close_ms = int(runtime_constant("DOOR_CLOSE_MS"))
    min_dwell_ms = int(runtime_constant("MIN_DWELL_MS"))
    sequence: list[tuple[float, int | None, str]] = []
    stop_order = (2, 1, 0, 1, 2)
    travel_times_ms = []

    def append_hold(floor_top_index: int, duration_ms: int, opened: bool, phase: str) -> None:
        frame_count = max(1, (duration_ms + SIM_STEP_MS - 1) // SIM_STEP_MS)
        for _ in range(frame_count):
            sequence.append((stop_top(floor_top_index), floor_top_index if opened else None, phase))

    def append_motion(from_top_index: int, to_top_index: int) -> None:
        from_runtime_index = FLOORS - 1 - from_top_index
        to_runtime_index = FLOORS - 1 - to_top_index
        duration_ms = travel_ms(to_runtime_index - from_runtime_index, speed, acceleration)
        travel_times_ms.append(duration_ms)
        for elapsed_ms in range(0, duration_ms, SIM_STEP_MS):
            car_runtime_index = runtime_position(
                from_runtime_index, to_runtime_index, elapsed_ms, speed, acceleration
            )
            car_top_index = FLOORS - 1 - car_runtime_index
            car_top = car_top_index * MODULE_SIZE[1] + FLOOR_LINE_Y - CAR_SIZE[1]
            sequence.append((car_top, None, "Moving"))

    for index, floor in enumerate(stop_order):
        append_hold(floor, door_open_ms, False, "Opening")
        append_hold(floor, min_dwell_ms, True, "Boarding")
        append_hold(floor, door_close_ms, False, "Closing")
        if index + 1 < len(stop_order):
            append_motion(floor, stop_order[index + 1])
    doors_open_only_at_arrivals = all(
        opened is None or abs(top + CAR_SIZE[1] - (opened * MODULE_SIZE[1] + FLOOR_LINE_Y)) < 0.001
        for top, opened, _phase in sequence
    )
    if not doors_open_only_at_arrivals:
        raise ValueError("doors open while the car is not aligned with a floor")

    frames = [render(top, opened, layers) for top, opened, _phase in sequence]
    scale = args.display_scale
    preview_frames = [frame.resize((frame.width * scale, frame.height * scale), Image.Resampling.NEAREST).convert("P", palette=Image.Palette.ADAPTIVE) for frame in frames]
    gif_path = ROOT / "elevator_three_floor_motion_review.gif"
    preview_frames[0].save(gif_path, save_all=True, append_images=preview_frames[1:], duration=1000 // FPS, loop=0, optimize=False)
    with Image.open(gif_path) as encoded_gif:
        encoded_frame_count = encoded_gif.n_frames

    middle_trip_ms = travel_times_ms[0]
    middle_car_index = runtime_position(
        FLOORS - 1 - stop_order[0],
        FLOORS - 1 - stop_order[1],
        middle_trip_ms // 2,
        speed,
        acceleration,
    )
    middle_car_top = (FLOORS - 1 - middle_car_index) * MODULE_SIZE[1] + FLOOR_LINE_Y - CAR_SIZE[1]
    keyframes = [
        ("3F arrival: doors open", render(stop_top(0), 0, layers)),
        ("1F→2F runtime midpoint: doors closed", render(middle_car_top, None, layers)),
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

    runtime_source = PROJECT_ROOT / "src" / "transport" / "transport_system.gd"
    runtime_transport_data = PROJECT_ROOT / "data" / "transport" / "elevator_standard.json"
    input_manifest = {
        "elevator_shaft_bg_256x160.png": {"sizePx": list(MODULE_SIZE), "sha256": sha256(frame_paths["shaft"])},
        "elevator_doors_closed_256x160.png": {"sizePx": list(MODULE_SIZE), "sha256": sha256(frame_paths["closed"])},
        "elevator_doors_open_256x160.png": {"sizePx": list(MODULE_SIZE), "sha256": sha256(frame_paths["open"])},
        "elevator_car_64x104.png": {"sizePx": list(CAR_SIZE), "sha256": sha256(frame_paths["car"])},
        "floor_slab_128x16.png": {"sizePx": [128, 16], "sha256": sha256(frame_paths["floor"])},
        "runtimeTransportSystem": {"path": "src/transport/transport_system.gd", "sha256": sha256(runtime_source)},
        "runtimeElevatorDefinition": {"path": "data/transport/elevator_standard.json", "sha256": sha256(runtime_transport_data)},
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
        "runtimeParameters": {
            "speedMps": speed,
            "accelerationMps2": acceleration,
            "floorMeters": FLOOR_METERS,
            "doorOpenMs": door_open_ms,
            "minDwellMs": min_dwell_ms,
            "doorCloseMs": door_close_ms,
            "perPersonMs": int(runtime_constant("PER_PERSON_MS")),
            "travelTimesMsPerOneFloor": travel_times_ms,
        },
        "sequenceStateCount": len(frames),
        "gifEncodedFrameCount": encoded_frame_count,
        "fps": FPS,
        "displayScale": scale,
        "simulationMillisecondsPerGifFrame": SIM_STEP_MS,
        "previewSpeedupFactor": PREVIEW_TIME_SCALE,
        "simulatedDurationMs": len(frames) * SIM_STEP_MS,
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
            "Motion position uses the same acceleration/deceleration equations as TransportSystem.car_position, but the preview is not driven by a live simulation trace.",
            "Door assets are binary open/closed states; the 2 s opening and closing intervals are represented as held states, not animated door leaves.",
            "Passenger occlusion and drawing inside the actual Godot viewport are not verified.",
            "The review does not prove logical graph connectivity or floor-anchor acceptance.",
            "Elevator and facility candidates are not registered in runtime manifests.",
        ],
    }
    manifest_path = ROOT / "elevator_motion_review_manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS elevator review: {len(frames)} frames, {FLOORS} floors, scale={scale}")


if __name__ == "__main__":
    main()

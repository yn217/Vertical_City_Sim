#!/usr/bin/env python3
"""Create non-runtime night-tone candidates and paired review sheet."""

from __future__ import annotations

import hashlib
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageChops


ROOT = Path(__file__).resolve().parent
ROOM_IDS = ("lobby", "office", "apartment", "convenience", "cafe")
NIGHT_TINT = (30, 51, 82)
TINT_WEIGHT = 0.24
BRIGHTNESS = 0.88
PREVIEW_SCALE = 1.5


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pixel_mismatch_count(expected: Image.Image, actual: Image.Image) -> int:
    if expected.size != actual.size:
        raise ValueError(f"image dimensions differ: expected {expected.size}, got {actual.size}")
    difference = ImageChops.difference(expected.convert("RGB"), actual.convert("RGB"))
    channels = difference.split()
    any_channel_differs = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
    nonzero = any_channel_differs.histogram()
    for channel in channels:
        channel.close()
    any_channel_differs.close()
    difference.close()
    return expected.width * expected.height - nonzero[0]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--window-lights",
        action="store_true",
        help="create a separate v2 candidate with alternating warm window panes",
    )
    args = parser.parse_args()
    variant = "v2_lit" if args.window_lights else "v1_global_tint"
    night_tint = (24, 43, 76) if args.window_lights else NIGHT_TINT
    tint_weight = 0.40 if args.window_lights else TINT_WEIGHT
    brightness = 0.90 if args.window_lights else BRIGHTNESS
    output_manifest = ROOT / ("day_night_review_v2_lit_manifest.json" if args.window_lights else "day_night_review_manifest.json")
    contact_sheet = ROOT / ("day_night_review_v2_lit.png" if args.window_lights else "day_night_review.png")
    entries = []
    sheet = Image.new("RGB", (2350, 5 * 396 + 48), "#f3f0e9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((16, 12), "VC-12 day/night tone review | candidate transforms, not game capture", fill="#263238", font=font)

    for index, room_id in enumerate(ROOM_IDS):
        day_path = ROOT / f"{room_id}_method_a.png"
        night_path = ROOT / (f"{room_id}_night_candidate_v2_lit.png" if args.window_lights else f"{room_id}_night_candidate.png")
        with Image.open(day_path) as day:
            day_rgb = day.convert("RGB")
            tinted = Image.blend(day_rgb, Image.new("RGB", day_rgb.size, night_tint), tint_weight)
            night = ImageEnhance.Brightness(tinted).enhance(brightness)
            lit_cells = []
            if args.window_lights:
                night_draw = ImageDraw.Draw(night)
                for cell in range((day.width + 127) // 128):
                    if cell % 2 != 0:
                        continue
                    lit_cells.append(cell)
                    x = cell * 128
                    # The wall/window module is fixed in build_previews.py.
                    # Only pane fills are recolored; frames and mullions stay put.
                    for left, right in ((x + 12, x + 62), (x + 66, x + 116)):
                        night_draw.rectangle((left, 20, right, 40), fill="#e9bb68")
                        night_draw.rectangle((left, 43, right, 64), fill="#e9bb68")
            night.save(night_path, optimize=True)
            with Image.open(night_path) as saved:
                if saved.size != day.size:
                    raise ValueError(f"{room_id}: saved night image dimensions {saved.size} differ from day image {day.size}")
                mismatch_pixels = pixel_mismatch_count(night, saved)
                if mismatch_pixels != 0:
                    raise ValueError(f"{room_id}: saved night image differs from the generated pixel transform at {mismatch_pixels} pixels")

            y = 40 + index * 396
            draw.text((16, y), f"{room_id} | day / night candidate", fill="#263238", font=font)
            day_preview = day_rgb.resize(
                (round(day_rgb.width * PREVIEW_SCALE), round(day_rgb.height * PREVIEW_SCALE)),
                Image.Resampling.LANCZOS,
            )
            night_preview = night.resize(
                (round(night.width * PREVIEW_SCALE), round(night.height * PREVIEW_SCALE)),
                Image.Resampling.LANCZOS,
            )
            sheet.paste(day_preview, (16, y + 18))
            sheet.paste(night_preview, (1180, y + 18))
            entries.append(
                {
                    "facilityId": room_id,
                    "sizePx": list(day.size),
                    "dayPath": day_path.name,
                    "nightPath": night_path.name,
                    "daySha256": sha256(day_path),
                    "nightSha256": sha256(night_path),
                    "savedOutputMismatchPixels": mismatch_pixels,
                    "geometryPreservationMethod": "pixelwise tint/brightness transform plus fixed-coordinate window-pane recolor; no crop, resize, warp, or geometry regeneration",
                    "warmLitWindowCells": lit_cells,
                }
            )
            day_preview.close()
            night_preview.close()
            day_rgb.close()
            night.close()

    sheet.save(contact_sheet, optimize=True)
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 ART-07 day/night tone prototype only; not runtime assets",
        "variant": variant,
        "method": "cool-tint daytime composite and lower brightness without shape regeneration; recolor alternating window pane interiors only" if args.window_lights else "blend daytime composite toward a cool navy tint, then lower brightness; no shape regeneration",
        "parameters": {"nightTintRgb": list(night_tint), "tintWeight": tint_weight, "brightness": brightness, "windowPaneFillRgb": [233, 187, 104] if args.window_lights else None},
        "windowLighting": "alternating window cells, preserving pane frames and mullions" if args.window_lights else "none",
        "contactSheet": {"path": contact_sheet.name, "sizePx": list(sheet.size), "sha256": sha256(contact_sheet)},
        "acceptance": "not accepted; lighting quality, state switching, palette review, and runtime registration remain open",
        "facilities": entries,
    }
    output_manifest.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    sheet.close()
    print(f"generated {len(entries)} {variant} candidates -> {contact_sheet.name}")


if __name__ == "__main__":
    main()

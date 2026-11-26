#!/usr/bin/env python3
"""Create non-runtime night-tone candidates and paired review sheet."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageEnhance


ROOT = Path(__file__).resolve().parent
ROOM_IDS = ("lobby", "office", "apartment", "convenience", "cafe")
NIGHT_TINT = (30, 51, 82)
TINT_WEIGHT = 0.24
BRIGHTNESS = 0.88
PREVIEW_SCALE = 1.5
OUTPUT_MANIFEST = ROOT / "day_night_review_manifest.json"
CONTACT_SHEET = ROOT / "day_night_review.png"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    entries = []
    sheet = Image.new("RGB", (2350, 5 * 396 + 48), "#f3f0e9")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((16, 12), "VC-12 day/night tone review | candidate transforms, not game capture", fill="#263238", font=font)

    for index, room_id in enumerate(ROOM_IDS):
        day_path = ROOT / f"{room_id}_method_a.png"
        night_path = ROOT / f"{room_id}_night_candidate.png"
        with Image.open(day_path) as day:
            day_rgb = day.convert("RGB")
            tinted = Image.blend(day_rgb, Image.new("RGB", day_rgb.size, NIGHT_TINT), TINT_WEIGHT)
            night = ImageEnhance.Brightness(tinted).enhance(BRIGHTNESS)
            night.save(night_path, optimize=True)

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
                    "samePixelGeometryByColorTransform": True,
                }
            )
            day_preview.close()
            night_preview.close()
            day_rgb.close()
            night.close()

    sheet.save(CONTACT_SHEET, optimize=True)
    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 ART-07 day/night tone prototype only; not runtime assets",
        "method": "blend daytime composite toward a cool navy tint, then lower brightness; no shape regeneration",
        "parameters": {"nightTintRgb": list(NIGHT_TINT), "tintWeight": TINT_WEIGHT, "brightness": BRIGHTNESS},
        "contactSheet": {"path": CONTACT_SHEET.name, "sizePx": list(sheet.size), "sha256": sha256(CONTACT_SHEET)},
        "acceptance": "not accepted; lighting quality, state switching, palette review, and runtime registration remain open",
        "facilities": entries,
    }
    OUTPUT_MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    sheet.close()
    print(f"generated {len(entries)} night candidates -> {CONTACT_SHEET.name}")


if __name__ == "__main__":
    main()

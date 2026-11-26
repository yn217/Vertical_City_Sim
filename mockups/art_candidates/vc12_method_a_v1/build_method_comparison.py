#!/usr/bin/env python3
"""Build a side-by-side, aspect-preserving review sheet for VC-12 art methods."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps


HERE = Path(__file__).resolve().parent
FULL_ROOM = HERE.parent / "vc12_chatgpt_v1"
OUT = HERE / "method_comparison"
FACILITIES = {
    "lobby": ("lobby.png", "lobby_method_a.png", 512),
    "office": ("office.png", "office_method_a.png", 768),
    "apartment": ("apartment.png", "apartment_method_a.png", 640),
    "convenience": ("convenience.png", "convenience_method_a.png", 512),
    "cafe": ("cafe.png", "cafe_method_a.png", 640),
}
CANONICAL_SCALE = 1.5
PANEL_HEIGHT = 240
LABEL_HEIGHT = 38
GUTTER = 24
ROW_GAP = 18
BG = (244, 242, 236)
PANEL_BG = (255, 255, 255)
TEXT = (38, 45, 49)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def load_font(size: int) -> ImageFont.ImageFont:
    candidates = [
        Path("C:/Windows/Fonts/segoeui.ttf"),
        Path("C:/Windows/Fonts/arial.ttf"),
    ]
    for candidate in candidates:
        if candidate.exists():
            return ImageFont.truetype(str(candidate), size)
    return ImageFont.load_default()


def render_panel(source: Path, panel: Image.Image) -> dict[str, object]:
    with Image.open(source) as image:
        image.load()
        original_size = image.size
        rendered = ImageOps.contain(
            image.convert("RGB"), panel.size, method=Image.Resampling.LANCZOS
        )
    x = (panel.width - rendered.width) // 2
    y = (panel.height - rendered.height) // 2
    panel.paste(rendered, (x, y))
    return {
        "path": source.relative_to(HERE.parent.parent.parent).as_posix(),
        "sha256": sha256(source),
        "sourceSize": {"width": original_size[0], "height": original_size[1]},
        "renderedSize": {"width": rendered.width, "height": rendered.height},
        "fit": "contain; no crop or aspect-ratio distortion",
    }


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    font = load_font(20)
    max_panel_width = max(round(width * CANONICAL_SCALE) for _, _, width in FACILITIES.values())
    sheet_width = max_panel_width * 2 + GUTTER
    row_height = LABEL_HEIGHT + PANEL_HEIGHT
    sheet_height = row_height * len(FACILITIES) + ROW_GAP * (len(FACILITIES) - 1)
    sheet = Image.new("RGB", (sheet_width, sheet_height), BG)
    draw = ImageDraw.Draw(sheet)
    records: list[dict[str, object]] = []

    for index, (facility_id, (full_room_filename, method_a_filename, spec_width)) in enumerate(FACILITIES.items()):
        y = index * (row_height + ROW_GAP)
        panel_size = (round(spec_width * CANONICAL_SCALE), PANEL_HEIGHT)
        row_width = panel_size[0] * 2 + GUTTER
        row_x = (sheet_width - row_width) // 2
        row: dict[str, object] = {
            "facilityId": facility_id,
            "specSize": {"width": spec_width, "height": 160},
            "panelSize": {"width": panel_size[0], "height": panel_size[1]},
        }
        for column, (filename, label) in enumerate(
            zip((full_room_filename, method_a_filename), ("Full-room generation", "Fixed frame + furniture (A)"))
        ):
            x = row_x + column * (panel_size[0] + GUTTER)
            draw.text((x + 4, y + 7), f"{facility_id} — {label}", fill=TEXT, font=font)
            panel = Image.new("RGB", panel_size, PANEL_BG)
            if column == 0:
                source = FULL_ROOM / full_room_filename
            else:
                source = HERE / method_a_filename
            info = render_panel(source, panel)
            sheet.paste(panel, (x, y + LABEL_HEIGHT))
            row["fullRoom" if column == 0 else "methodA"] = info
        records.append(row)

    output = OUT / "method_comparison.png"
    sheet.save(output, format="PNG", optimize=True)
    manifest = {
        "schemaVersion": 1,
        "status": "candidate_review_only",
        "methods": [
            "ChatGPT ImageGen full-room candidate",
            "ChatGPT ImageGen furniture candidate composed with fixed SVG structure",
        ],
        "methodAPixelsPerSpecPixel": CANONICAL_SCALE,
        "canonicalDisplayFloorHeight": PANEL_HEIGHT,
        "layout": "Two columns, one row per facility. Each one-floor source is displayed at the same height; sources fit inside facility-specific panels without cropping or distortion.",
        "output": {
            "path": output.relative_to(HERE.parent.parent.parent).as_posix(),
            "size": {"width": sheet.width, "height": sheet.height},
            "sha256": sha256(output),
        },
        "facilities": records,
        "limitations": [
            "This is a visual comparison sheet, not art-style or rights approval.",
            "The two source sets have different generation histories and are not controlled prompt experiments.",
            "Candidate images remain outside runtime asset directories.",
        ],
    }
    manifest_path = OUT / "method_comparison_manifest.json"
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"wrote {output} ({sheet.width}x{sheet.height}, sha256={sha256(output)})")
    print(f"wrote {manifest_path}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build non-runtime SVG/PNG previews for the VC-12 fixed-shell + furniture method."""

from __future__ import annotations

import base64
import hashlib
import json
from pathlib import Path

import cairosvg
from PIL import Image


ROOT = Path(__file__).resolve().parent
TARGETS = {
    "lobby": (512, 160),
    "office": (768, 160),
    "apartment": (640, 160),
    "convenience": (512, 160),
    "cafe": (640, 160),
}

# Source crop boxes use pixel coordinates in each original furniture sheet.
# Output boxes are art placement guides in target-room coordinates.
LAYOUTS = {
    "lobby": [
        ((25, 175, 540, 285), (105, 78, 165, 66)),
        ((575, 210, 520, 250), (282, 91, 150, 53)),
        ((145, 555, 280, 390), (435, 83, 60, 61)),
    ],
    "office": [
        ((70, 105, 600, 350), (112, 77, 230, 67)),
        ((1180, 185, 280, 280), (365, 87, 74, 57)),
        ((570, 575, 570, 365), (494, 92, 185, 52)),
    ],
    "apartment": [
        ((35, 120, 500, 265), (108, 81, 143, 63)),
        ((985, 120, 510, 270), (260, 81, 145, 63)),
        ((60, 485, 550, 475), (420, 78, 105, 66)),
        ((650, 605, 490, 355), (520, 82, 100, 62)),
    ],
    "convenience": [
        ((55, 80, 560, 400), (105, 76, 112, 68)),
        ((570, 615, 555, 350), (230, 88, 125, 56)),
        ((1125, 100, 370, 385), (370, 76, 92, 68)),
    ],
    "cafe": [
        ((45, 65, 810, 410), (105, 76, 195, 68)),
        ((900, 125, 395, 350), (320, 84, 84, 60)),
        ((540, 550, 645, 280), (420, 82, 165, 62)),
        ((1500, 480, 250, 330), (580, 96, 48, 48)),
    ],
}


def render_room(room_id: str, width: int, height: int, sheet_override: Path | None = None) -> tuple[str, dict]:
    sheet = sheet_override if sheet_override is not None else ROOT / f"{room_id}_furniture_sheet.png"
    sheet_image = Image.open(sheet)
    source_width, source_height = sheet_image.size
    uri = sheet.name

    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        f'<defs><image id="furniture-sheet" width="{source_width}" height="{source_height}" href="{uri}"/></defs>',
        '<rect width="100%" height="100%" fill="#f5f1e9"/>',
        '<rect x="0" y="0" width="100%" height="8" fill="#d1c7b9"/>',
        '<rect x="0" y="8" width="100%" height="4" fill="#ede7dd"/>',
    ]

    # One invariant wall/window module per 128 px cell; the public entrance is
    # deliberately left clear around the x=64 px doorway anchor.
    for x in range(0, width, 128):
        out.extend(
            [
                f'<rect x="{x + 10}" y="18" width="108" height="48" rx="2" fill="#c8e0e4" stroke="#68777b" stroke-width="2"/>',
                f'<path d="M{x + 64} 19v46 M{x + 11} 42h106" stroke="#edf4f1" stroke-width="2"/>',
                f'<rect x="{x}" y="8" width="5" height="136" fill="#c3b8a8"/>',
            ]
        )
    out.append(f'<rect x="{width - 5}" y="8" width="5" height="136" fill="#c3b8a8"/>')

    for index, (source, target) in enumerate(LAYOUTS[room_id]):
        sx, sy, sw, sh = source
        x, y, w, h = target
        scale = min(w / sw, h / sh)
        rendered_width, rendered_height = sw * scale, sh * scale
        tx = x + (w - rendered_width) / 2 - sx * scale
        ty = y + h - rendered_height - sy * scale
        out.append(
            f'<defs><clipPath id="crop-{index}" clipPathUnits="userSpaceOnUse">'
            f'<rect x="{sx}" y="{sy}" width="{sw}" height="{sh}"/>'
            "</clipPath></defs>"
        )
        out.append(
            f'<g transform="translate({tx:.4f} {ty:.4f}) scale({scale:.6f})" clip-path="url(#crop-{index})">'
            '<use href="#furniture-sheet"/></g>'
        )

    # Public entrance at x=64 is drawn after back furniture and kept clear.
    out.extend(
        [
            '<rect x="45" y="108" width="38" height="36" fill="#d9e7e5" stroke="#596b70" stroke-width="2"/>',
            '<path d="M64 109v35 M45 125h38" stroke="#829396" stroke-width="1"/>',
            '<rect x="0" y="144" width="100%" height="16" fill="#87979b"/>',
            '<rect x="0" y="144" width="100%" height="2" fill="#43545b"/>',
        ]
    )
    for x in range(128, width, 128):
        out.append(f'<path d="M{x} 146v14" stroke="#697a7e" stroke-width="1"/>')
    out.append("</svg>")

    crop_data = []
    for source, target in LAYOUTS[room_id]:
        sx, sy, sw, sh = source
        x, y, w, h = target
        crop_data.append(
            {
                "sourceCropPx": {"x": sx, "y": sy, "width": sw, "height": sh},
                "targetBoxPx": {"x": x, "y": y, "width": w, "height": h},
                "scaling": "uniform-meet-bottom-aligned",
            }
        )
    return "\n".join(out), {
        "id": room_id,
        "targetSizePx": [width, height],
        "sourceSheet": sheet.name,
        "sourceSizePx": [source_width, source_height],
        "sourceMode": sheet_image.mode,
        "sourceSha256": hashlib.sha256(sheet.read_bytes()).hexdigest(),
        "sourceBytes": sheet.stat().st_size,
        "sourceAlphaExtrema": list(sheet_image.getchannel("A").getextrema()),
        "layout": crop_data,
        "floorLineY": 144,
        "floorSlabPx": {"y": 144, "height": 16},
        "entranceAnchor": {"x": 64, "y": 144},
        "status": "prototype_visual_review_pending",
    }


def main() -> None:
    rooms = []
    for room_id, (width, height) in TARGETS.items():
        svg, room_meta = render_room(room_id, width, height)
        svg_path = ROOT / f"{room_id}_method_a.svg"
        png_path = ROOT / f"{room_id}_method_a.png"
        svg_path.write_text(svg + "\n", encoding="utf-8")
        source_name = f"{room_id}_furniture_sheet.png"
        render_uri = "data:image/png;base64," + base64.b64encode((ROOT / source_name).read_bytes()).decode("ascii")
        render_svg = svg.replace(f'href="{source_name}"', f'href="{render_uri}"')
        cairosvg.svg2png(
            bytestring=render_svg.encode("utf-8"),
            write_to=str(png_path),
            output_width=width,
            output_height=height,
        )
        room_meta["previewPngSha256"] = hashlib.sha256(png_path.read_bytes()).hexdigest()
        with Image.open(png_path) as rendered:
            room_meta["renderedSizePx"] = list(rendered.size)
            room_meta["renderedMode"] = rendered.mode
        rooms.append(room_meta)

    (ROOT / "method_a_manifest.json").write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "purpose": "VC-12 method A layout prototypes only; not runtime assets",
                "generationTool": "OpenAI ChatGPT ImageGen, built-in feature",
                "renderer": "SVG fixed shell + SVG-cropped source furniture sheets",
                "facilityArtDirection": "front-facing flat 2D; no facility LoRA",
                "sourcePromptStatus": "The exact prompts for the four pre-existing furniture sheets were not retained with the files. Their source paths and hashes are recorded in README.md. The cafe sheet prompt is recorded there.",
                "licenseStatus": "OpenAI Terms of Use assign Output to the user as between user and OpenAI, to the extent permitted by law; third-party similarity, input rights, and project distribution review remain unresolved",
                "acceptance": "not accepted; style review, source review, 3x3 seam inspection, layering, night/closed variants, and runtime manifest gate remain open",
                "rooms": rooms,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()

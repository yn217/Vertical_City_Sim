#!/usr/bin/env python3
"""Create exact-coordinate, non-runtime VC-12 structural layer candidates."""

from __future__ import annotations

import base64
import hashlib
import json
from pathlib import Path

import cairosvg
from PIL import Image


ROOT = Path(__file__).resolve().parent
OUT = ROOT / "structure"
CHARACTER = ROOT.parent.parent.parent / "assets/characters/koharu_rikka/full_front.png"


def render(name: str, svg: str, size: tuple[int, int], inline_character: bool = False) -> dict:
    svg_path = OUT / f"{name}.svg"
    png_path = OUT / f"{name}.png"
    svg_path.write_text(svg.rstrip() + "\n", encoding="utf-8")
    render_svg = svg
    if inline_character:
        encoded = base64.b64encode(CHARACTER.read_bytes()).decode("ascii")
        render_svg = render_svg.replace(
            'href="../../../../assets/characters/koharu_rikka/full_front.png"',
            f'href="data:image/png;base64,{encoded}"',
        )
    cairosvg.svg2png(bytestring=render_svg.encode("utf-8"), write_to=str(png_path), output_width=size[0], output_height=size[1])
    with Image.open(png_path) as result:
        if result.size != size:
            raise ValueError(f"{name}: expected {size}, got {result.size}")
        mode = result.mode
    return {
        "id": name,
        "svg": svg_path.name,
        "png": png_path.name,
        "sizePx": list(size),
        "sha256": hashlib.sha256(png_path.read_bytes()).hexdigest(),
        "mode": mode,
    }


def svg_doc(width: int, height: int, body: str, extra: str = "") -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{width}" height="{height}" viewBox="0 0 {width} {height}">{extra}{body}</svg>'


def floor_slab() -> str:
    return svg_doc(128, 16, '''
<rect x="0" y="0" width="128" height="16" fill="#87979b"/>
<path d="M0 1H128" stroke="#43545b" stroke-width="2"/>
<path d="M0 4H128" stroke="#aab7b8" stroke-width="1"/>
<path d="M0 15H128" stroke="#66777b" stroke-width="1"/>
''')


def stairs() -> str:
    parts = [
        '<path d="M29 297L95 151L107 156L42 303Z" fill="#a9b8b8" stroke="#48595d" stroke-width="2"/>',
        '<path d="M22 294L91 145" stroke="#d7dfdc" stroke-width="3"/>',
        '<path d="M38 303L107 154" stroke="#48595d" stroke-width="3"/>',
        '<path d="M19 288L88 139" stroke="#56676b" stroke-width="2"/>',
        '<path d="M16 281V270 M86 132V145" stroke="#56676b" stroke-width="2"/>',
        '<path d="M80 137H127 M0 296H45" stroke="#48595d" stroke-width="2"/>',
    ]
    for index in range(16):
        x = 27.0 + index * 4.15
        y = 293.0 - index * 9.0
        parts.append(f'<path d="M{x:.2f} {y:.2f}h8v4" fill="none" stroke="#e6e9e4" stroke-width="2"/>')
        parts.append(f'<path d="M{x:.2f} {y+1:.2f}h8" stroke="#596a6d" stroke-width="1"/>')
    parts.extend(
        [
            '<rect x="0" y="136" width="128" height="8" fill="#f5f1e9"/>',
            '<rect x="0" y="144" width="128" height="16" fill="#87979b"/>',
            '<path d="M0 145H128" stroke="#43545b" stroke-width="2"/>',
            '<rect x="0" y="296" width="128" height="8" fill="#f5f1e9"/>',
            '<rect x="0" y="304" width="128" height="16" fill="#87979b"/>',
            '<path d="M0 305H128" stroke="#43545b" stroke-width="2"/>',
        ]
    )
    return svg_doc(128, 320, "\n".join(parts))


def elevator_bg() -> str:
    return svg_doc(256, 160, '''
<rect x="72" y="0" width="112" height="144" fill="#56666b"/>
<rect x="80" y="0" width="96" height="144" fill="#c8d4d2" stroke="#45575d" stroke-width="2"/>
<rect x="86" y="0" width="5" height="144" fill="#718187"/>
<rect x="165" y="0" width="5" height="144" fill="#718187"/>
<path d="M93 10V137 M163 10V137" stroke="#dae2de" stroke-width="2"/>
<path d="M96 20H160" stroke="#b4c0bf" stroke-width="2"/>
''')


def elevator_doors(opened: bool) -> str:
    if opened:
        panels = '''
<rect x="84" y="39" width="13" height="105" fill="#aab6b4" stroke="#4c5b60" stroke-width="2"/>
<rect x="159" y="39" width="13" height="105" fill="#aab6b4" stroke="#4c5b60" stroke-width="2"/>
<path d="M88 42V140 M163 42V140" stroke="#dce3de" stroke-width="2"/>
'''
    else:
        panels = '''
<rect x="96" y="39" width="32" height="105" fill="#aab6b4" stroke="#4c5b60" stroke-width="2"/>
<rect x="128" y="39" width="32" height="105" fill="#9aa8a8" stroke="#4c5b60" stroke-width="2"/>
<path d="M100 42V140 M156 42V140" stroke="#dce3de" stroke-width="2"/>
<path d="M128 41V143" stroke="#657579" stroke-width="1"/>
'''
    call_panel = '<rect x="178" y="113" width="8" height="20" rx="1" fill="#526166"/><circle cx="182" cy="119" r="1.5" fill="#d7c88c"/>'
    return svg_doc(256, 160, '<rect x="80" y="28" width="96" height="116" fill="none" stroke="#526268" stroke-width="3"/>' + panels + call_panel)


def elevator_car() -> str:
    return svg_doc(64, 104, '''
<path d="M4 2H60V101H4Z" fill="#d6e0dc" stroke="#4b5b60" stroke-width="3"/>
<rect x="9" y="8" width="46" height="76" fill="#bac9c7" stroke="#6b7b7d" stroke-width="2"/>
<path d="M12 14H52V70H12Z" fill="#dbe7e1"/>
<path d="M12 76H52" stroke="#758589" stroke-width="2"/>
<rect x="50" y="37" width="2" height="10" rx="1" fill="#697a7d"/>
<path d="M4 99H60" stroke="#39494e" stroke-width="3"/>
''')


def integration_review() -> str:
    parts = ['<rect width="384" height="480" fill="#f5f1e9"/>']
    # Three 128 px cells by three 160 px floors, with one continuous public floor line per level.
    for floor_y in (0, 160, 320):
        for cell_x in (0, 128, 256):
            parts.append(f'<rect x="{cell_x+10}" y="{floor_y+18}" width="108" height="48" rx="2" fill="#c8e0e4" stroke="#68777b" stroke-width="2"/>')
            parts.append(f'<path d="M{cell_x+64} {floor_y+19}v46 M{cell_x+11} {floor_y+42}h106" stroke="#edf4f1" stroke-width="2"/>')
        parts.append(f'<rect x="0" y="{floor_y+144}" width="384" height="16" fill="#87979b"/>')
        parts.append(f'<path d="M0 {floor_y+145}H384" stroke="#43545b" stroke-width="2"/>')
        parts.extend(f'<path d="M{x} {floor_y+146}v14" stroke="#697a7e" stroke-width="1"/>' for x in (128, 256))

    # Stair module follows the declared lower/upper foot nodes: (32,304) -> (96,144).
    parts.append('<image x="0" y="0" width="128" height="320" href="stairs_two_floor.png"/>')
    # Three shaft background modules, with closed doors above and an open landing at the lower floor.
    for y in (0, 160, 320):
        parts.append(f'<image x="128" y="{y}" width="256" height="160" href="elevator_shaft_bg.png"/>')
    parts.append('<image x="128" y="0" width="256" height="160" href="elevator_doors_closed.png"/>')
    parts.append('<image x="128" y="160" width="256" height="160" href="elevator_doors_closed.png"/>')
    parts.append('<image x="128" y="320" width="256" height="160" href="elevator_doors_open.png"/>')
    parts.append('<image x="224" y="360" width="64" height="104" href="elevator_car.png"/>')
    # Existing full-body Anima/character-LoRA cutout is a front-facing standing reference.
    parts.append('<image x="16" y="368" width="96" height="96" preserveAspectRatio="xMidYMax meet" href="../../../../assets/characters/koharu_rikka/full_front.png"/>')
    parts.append('<text x="6" y="12" font-family="sans-serif" font-size="8" fill="#43545b">STAIR</text>')
    parts.append('<text x="258" y="12" font-family="sans-serif" font-size="8" fill="#43545b">ELEVATOR</text>')
    return svg_doc(384, 480, "\n".join(parts))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    items = []
    items.append(render("floor_slab_128x16", floor_slab(), (128, 16)))
    items.append(render("stairs_two_floor_128x320", stairs(), (128, 320)))
    items.append(render("elevator_shaft_bg_256x160", elevator_bg(), (256, 160)))
    items.append(render("elevator_doors_closed_256x160", elevator_doors(False), (256, 160)))
    items.append(render("elevator_doors_open_256x160", elevator_doors(True), (256, 160)))
    items.append(render("elevator_car_64x104", elevator_car(), (64, 104)))

    review = integration_review()
    # Keep the SVG portable with a repository-relative character reference; inline that PNG only for CairoSVG rendering.
    review_name = OUT / "three_floor_integration_review.svg"
    review_name.write_text(review.rstrip() + "\n", encoding="utf-8")
    embedded = base64.b64encode(CHARACTER.read_bytes()).decode("ascii")
    render_svg = review.replace(
        'href="../../../../assets/characters/koharu_rikka/full_front.png"',
        f'href="data:image/png;base64,{embedded}"',
    )
    for source_name in ("stairs_two_floor.png", "elevator_shaft_bg.png", "elevator_doors_closed.png", "elevator_doors_open.png", "elevator_car.png"):
        source_path = OUT / source_name.replace(".png", "_128x320.png") if source_name == "stairs_two_floor.png" else None
        if source_name == "stairs_two_floor.png":
            source_path = OUT / "stairs_two_floor_128x320.png"
        elif source_name == "elevator_shaft_bg.png":
            source_path = OUT / "elevator_shaft_bg_256x160.png"
        elif source_name == "elevator_doors_closed.png":
            source_path = OUT / "elevator_doors_closed_256x160.png"
        elif source_name == "elevator_doors_open.png":
            source_path = OUT / "elevator_doors_open_256x160.png"
        elif source_name == "elevator_car.png":
            source_path = OUT / "elevator_car_64x104.png"
        encoded = base64.b64encode(source_path.read_bytes()).decode("ascii")
        render_svg = render_svg.replace(f'href="{source_name}"', f'href="data:image/png;base64,{encoded}"')
    review_png = OUT / "three_floor_integration_review.png"
    cairosvg.svg2png(bytestring=render_svg.encode("utf-8"), write_to=str(review_png), output_width=384, output_height=480)
    with Image.open(review_png) as rendered:
        if rendered.size != (384, 480):
            raise ValueError(f"integration review size mismatch: {rendered.size}")
    items.append(
        {
            "id": "three_floor_integration_review",
            "svg": review_name.name,
            "png": review_png.name,
            "sizePx": [384, 480],
            "sha256": hashlib.sha256(review_png.read_bytes()).hexdigest(),
            "mode": "RGB",
        }
    )

    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 structural and character placement candidates only; no runtime registration",
        "construction": "Code-authored SVG geometry; dimensions follow facility_assets_v04.json",
        "floor": {"tileSizePx": [128, 16], "floorLineY": 144, "slabHeightPx": 16},
        "stairs": {
            "sizePx": [128, 320],
            "anchors": [{"id": "upper", "x": 96, "y": 144}, {"id": "lower", "x": 32, "y": 304}],
            "routeDirection": "lower to upper",
        },
        "elevator": {
            "moduleSizePx": [256, 160],
            "entranceAnchor": {"x": 128, "y": 144},
            "carSizePx": [64, 104],
            "carAnchor": {"x": 32, "y": 104},
            "layers": ["shaft_bg", "doors_closed", "doors_open", "car"],
        },
        "characterReference": {
            "file": "../../../../assets/characters/koharu_rikka/full_front.png",
            "sha256": hashlib.sha256(CHARACTER.read_bytes()).hexdigest(),
            "sourceLicenseStatus": "prototype_only; character and LoRA distribution/commercial clearance unresolved",
            "displayRole": "standing coordinator reference for foot-anchor placement only; not an office-worker walk cycle",
            "anchor": {"x": 48, "y": 88},
        },
        "acceptance": "not accepted; no moving elevator animation, 3x3 seam review, scaling review, or style approval",
        "layers": items,
    }
    (OUT / "structure_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()

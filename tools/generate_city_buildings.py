"""Painted neighbour buildings for the street around the player's tower (background layers).

Writes assets/world/city/<id>.png: transparent front-elevation buildings, ground line at the bottom, in the
same anime background style as the interiors, plus manifest.json. The game keeps each sprite's aspect ratio
(no anisotropic stretch) and darkens/lights it by time of day.

Usage: python -I tools/generate_city_buildings.py [--only id ...] [--seed-offset N]
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image  # noqa: E402

import generate_koharu_assets as base  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = REPO_ROOT / "assets" / "world" / "city"
COMMON = (
    "anima_style, masterpiece, best quality, no humans, scenery, single building, "
    "architectural front elevation drawing, perfectly straight-on, symmetrical facade, only the front face visible, no side walls, "
    "no corner, orthographic, flat 2D facade, the whole building from roof to ground fully visible, "
    "standing on the bottom edge, detailed anime background art, soft daylight, clean lineart, cel shading, "
    "plain white background, no ground, no sky, no text, no letters, no signage, no logo"
)
NEGATIVE = (
    "worst quality, low quality, blurry, person, people, text, letters, logo, watermark, signature, perspective, "
    "vanishing point, isometric, aerial view, three-quarter view, corner view, side wall visible, angled, multiple buildings, street, road, cars, trees in front, cropped building, "
    "frame, border, photorealistic, 3d render"
)
# id -> (width, height, subject)
BUILDINGS = {
    "tower_glass": (512, 1024, "tall modern glass office tower with blue curtain wall and steel mullions"),
    "tower_apartment": (512, 1024, "tall residential apartment tower with balconies, plants on balconies and beige concrete"),
    "tower_hotel": (512, 1024, "elegant tall hotel building with warm stone facade, arched top and rows of windows"),
    "low_shops": (768, 512, "three-storey shop building with shop fronts, awnings and offices above"),
    "low_brick": (640, 640, "flat front facade of a five-storey red brick apartment building like a cardboard cutout, rectangular outline, grid of white-framed windows, flat roof line"),
    "low_office": (640, 640, "six-storey small white office building with rows of large glass windows on every floor"),
}
SEED_BASE = 85101


def graph_for(settings: dict, key: str, seed: int) -> dict:
    width, height, subject = BUILDINGS[key]
    scene = {**settings, "characterLoraStrength": 0.0}
    graph = base.build_graph(f"vertical_city/world/city_{key}", ", ".join([COMMON, subject]), seed, width, height, scene)
    graph["6"]["inputs"]["text"] = NEGATIVE
    return graph


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", choices=list(BUILDINGS))
    parser.add_argument("--seed-offset", type=int, default=0)
    args = parser.parse_args()
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    keys = args.only or list(BUILDINGS)
    queued = []
    for key in keys:
        seed = SEED_BASE + list(BUILDINGS).index(key) * 10 + args.seed_offset
        queued.append((key, seed, base.post(args.host, graph_for(settings, key, seed))))
    manifest_path = OUT_DIR / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {
        "id": "world_city_buildings_v001",
        "use": "neighbour buildings beside the player's tower (parallax background layers); aspect ratio preserved",
        "source": "ComfyUI, Anima Base v1.0 + anima-style LoRA, character LoRA strength 0, BiRefNet background removal (tools/generate_city_buildings.py)",
        "license": "Non-commercial project; model/LoRA terms per assets/characters/koharu_rikka/manifest.json rightsReview",
        "buildings": {},
    }
    for key, seed, prompt_id in queued:
        outputs = base.wait(args.host, prompt_id).get("outputs", {})
        alpha_images = outputs.get("16", {}).get("images", [])
        if len(alpha_images) != 1:
            print(f"Unexpected ComfyUI outputs for {key}", file=sys.stderr)
            return 1
        path = OUT_DIR / f"{key}.png"
        base.copy_alpha_output(args.host, alpha_images[0], path)
        # Crop to the building (keeps its own aspect); the game anchors the bottom edge on the ground line.
        with Image.open(path) as image:
            rgba = image.convert("RGBA")
        bounds = rgba.getchannel("A").getbbox()
        if bounds is None:
            print(f"Empty cutout for {key}", file=sys.stderr)
            return 1
        rgba.crop(bounds).save(path)
        with Image.open(path) as image:
            size = image.size
        manifest["buildings"][key] = {"file": f"{key}.png", "pixelWidth": size[0], "pixelHeight": size[1], "seed": seed, "promptId": prompt_id, "subject": BUILDINGS[key][2], "approval": "generated_2026_11_28_owner_preapproved"}
        print(key, size, flush=True)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

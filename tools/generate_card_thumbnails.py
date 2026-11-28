"""Generate build-card thumbnails (assets/ui/cards/<id>.png, 384x256) through the local ComfyUI API.

UI illustrations for the build bar only, not facility sprites (those stay under ART-01 and must
follow FACILITY_ASSET_LAYOUT_SPEC). Anima Base + anima-style LoRA, character LoRA bypassed.
Prototype candidates pending art-style approval.

Usage: python -I tools/generate_card_thumbnails.py [--only id ...]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image  # noqa: E402

import generate_koharu_assets as base  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = REPO_ROOT / "assets" / "ui" / "cards"
COMMON = ("anima_style, masterpiece, best quality, no humans, scenery, detailed anime background art, "
          "soft warm lighting, clean lineart, cel shading, centered composition, no text, no letters, no logo, no signage")
NEGATIVE = ("worst quality, low quality, blurry, 1girl, person, people, character, text, letters, logo, watermark, "
            "signature, frame, border, user interface, photorealistic, 3d render")
SUBJECTS = {
    "floor": "empty clean modern building floor slab under construction, polished light gray floor tiles, steel beams, bright daylight, wide view",
    "elevator_standard": "modern elevator hall with closed stainless steel elevator doors, indicator lights, polished floor",
    "stairs": "modern indoor staircase with glass railing in a bright office building, steps going up",
    "office": "interior of a modern office floor, rows of desks with monitors, office chairs, potted plants, large windows with city view",
    "cafe": "interior of a cozy cafe, wooden tables and chairs, counter with coffee machine, warm pendant lights",
    "restaurant": "interior of a stylish restaurant dining room, tables with white cloths, warm lighting, bar counter",
    "apartment": "interior of a modern apartment living room, sofa, floor lamp, kitchen counter, window with evening city view",
    "convenience": "interior of a bright convenience store, shelves of snacks and drinks, refrigerators, checkout counter",
    "retail": "interior of a fashionable clothing shop, racks of clothes, display mannequins without faces, bright lighting",
    "lobby": "grand modern building entrance lobby, reception desk, glass doors, marble floor, plants",
    "restroom": "clean modern public restroom corridor with sinks and mirrors, tiled walls",
    "cleaning": "building maintenance storage room with cleaning carts, mops, buckets, shelves",
    "security": "building security office with monitors showing camera feeds, desk, control panel",
    "power": "building electrical room with switchgear cabinets, transformers, cable trays, indicator lights",
    "water": "building water pump room with blue pipes, pumps and storage tanks",
    "ramen": "interior of a small japanese ramen shop, wooden counter with stools, steaming bowls of ramen, red paper lanterns",
    "izakaya": "interior of a lively japanese izakaya, wooden counter, red lanterns, sake bottles, warm evening light",
    "bakery": "interior of a bakery, glass cases full of fresh bread and croissants, wooden shelves, warm light",
    "sweets_shop": "interior of a pastel sweets shop, cake display case with strawberry shortcakes, macarons, pink decor",
    "bookstore": "interior of a cozy bookstore, tall wooden bookshelves, stacked books on display tables, reading lamp",
    "apparel": "interior of a modern apparel store, clothing racks with coats and shirts, folded sweaters, bright spotlights",
    "drugstore": "interior of a bright drugstore, white shelves of medicine and cosmetics, pharmacy counter",
    "florist": "interior of a flower shop, buckets of colorful fresh flowers, potted plants, wooden counter",
    "office_b": "interior of an upscale modern office, wooden desks, ergonomic chairs, glass meeting room, plants, skyline windows",
    "office_a": "interior of a premium high-grade office, sleek white desks, designer chairs, glass conference room, marble accents, floor-to-ceiling skyline windows",
    "office_s": "luxurious corporate headquarters boardroom, long table with leather chairs, dark wood and gold accents, panoramic skyline windows",
    "hotel_lobby": "elegant hotel lobby with front desk, chandelier, lounge sofas, marble floor, flower arrangement",
    "hotel_room": "compact business hotel single room, single bed, small desk with lamp, window with curtains",
    "hotel_twin": "stylish city hotel twin room, two beds with white duvets, armchair, warm lamps, night view window",
    "hotel_suite": "luxury hotel suite living room and king bed, chandelier, gold accents, panoramic city night view",
    "solar": "rows of blue solar panels on a sunny building rooftop, clear blue sky, city skyline in the distance",
    "roof_garden": "green rooftop garden on a skyscraper with lawn, flower beds, benches and a pergola, blue sky, city skyline",
    "parking": "clean underground parking garage with parked colorful cars, painted space lines, concrete pillars, bright lights",
    "subway_gate": "underground subway station concourse with automatic ticket gates, tiled walls, bright lights, stairs to the platform",
}


def graph(settings: dict, key: str, seed: int) -> dict:
    scene = {**settings, "characterLoraStrength": 0.0}
    g = base.build_graph(f"vertical_city/ui/cards/{key}", f"{COMMON}, {SUBJECTS[key]}", seed, 960, 640, scene)
    g["6"]["inputs"]["text"] = NEGATIVE
    for node in ("12", "13", "14", "15", "16"):
        g.pop(node)
    return g


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", choices=list(SUBJECTS))
    args = parser.parse_args()
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
    keys = args.only or list(SUBJECTS)
    queued = []
    for index, key in enumerate(keys):
        seed = 75500 + list(SUBJECTS).index(key)
        queued.append((key, seed, base.post(args.host, graph(settings, key, seed))))
    log = {}
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for key, seed, prompt_id in queued:
        images = base.wait(args.host, prompt_id).get("outputs", {}).get("11", {}).get("images", [])
        if len(images) != 1:
            print(f"Unexpected outputs for {key}", file=sys.stderr)
            return 1
        path = OUT_DIR / f"{key}.png"
        base.copy_alpha_output(args.host, images[0], path)
        with Image.open(path) as source:
            source.convert("RGB").resize((384, 256), Image.Resampling.LANCZOS).save(path, format="PNG", optimize=True)
        log[key] = {"seed": seed, "promptId": prompt_id, "prompt": SUBJECTS[key]}
        print(key, flush=True)
    manifest = OUT_DIR / "manifest.json"
    previous = json.loads(manifest.read_text(encoding="utf-8")).get("cards", {}) if manifest.is_file() else {}
    previous.update(log)
    manifest.write_text(json.dumps({
        "id": "build_card_thumbnails_v001",
        "status": "prototype_candidate_pending_art_style_approval",
        "pixelWidth": 384, "pixelHeight": 256,
        "use": "build bar card illustrations only; not facility sprites (ART-01)",
        "source": "ComfyUI, Anima Base v1.0 + anima-style LoRA 0.8, character LoRA strength 0 (tools/generate_card_thumbnails.py)",
        "license": "Prototype use only; model/LoRA terms per assets/characters/koharu_rikka/manifest.json rightsReview",
        "cards": previous,
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

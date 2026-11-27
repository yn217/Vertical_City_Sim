"""Generate STOPGAP facility interior strips through the local ComfyUI API.

assets/world/stopgap_interiors/<id>.png at the FACILITY_ASSET_LAYOUT_SPEC canvas (128 px/cell x 160 px,
floor line y=144, 16 px floor at the bottom). Front-flat 2D cross-section, no people (people are drawn live).

IMPORTANT: the owner-approved method for facility art is ChatGPT image generation without a facility LoRA
(docs/SPEC_REVIEW_V05.md 2026-11-27). These images use ComfyUI (Anima Base + anima-style LoRA) instead, at the
owner's explicit request on 2026-11-27, and the owner approved them for in-game use the same day (manifest records
this). Regenerating changes the images, so new outputs need fresh approval.

Usage: python -I tools/generate_stopgap_interiors.py [--only office cafe ...] [--seed-offset N]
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
OUT_DIR = REPO_ROOT / "assets" / "world" / "stopgap_interiors"
COMMON = (
    "anima_style, masterpiece, best quality, no humans, scenery, interior cross-section, "
    "straight-on front orthographic view of one room seen through a cut-away wall, flat 2D side view like a dollhouse, "
    "back wall parallel to the image, floor running straight across the bottom edge, ceiling across the top edge, "
    "the room fills the entire image edge to edge with no margin, furniture standing on the floor line, warm indoor lighting, clean lineart, cel shading, detailed anime background art, "
    "no text, no letters, no logo, no signage"
)
NEGATIVE = (
    "worst quality, low quality, blurry, 1girl, person, people, character, crowd, text, letters, logo, watermark, signature, "
    "white border, margin, framed picture, box frame, inset image, multiple separate rooms with gaps, empty background, perspective, vanishing point, isometric, fisheye, angled view, outdoor, sky only, frame, border, user interface, photorealistic, 3d render"
)
SUBJECTS = {
    "office": (6, "modern office, computer desks with monitors, task chairs, filing cabinets, a meeting table, potted plants, windows with city view on the back wall"),
    "cafe": (5, "cozy cafe, espresso counter with coffee machine, pastry display case, small two-person wooden tables and chairs, pendant lamps, chalkboard menu"),
    "restaurant": (8, "stylish restaurant dining room, booth seating, dining tables with white tablecloths, service counter, kitchen pass window, warm lights"),
    "apartment": (5, "modern apartment, sofa, dining table, small kitchenette, bed, wardrobe, floor lamp, window with evening view"),
    "convenience": (4, "inside one bright generic convenience store with plain light blue and white color scheme, no brand stripes, refrigerated drink display along the back wall, snack shelving, checkout counter with register on the right"),
    "retail": (6, "fashion boutique, clothing racks, display shelves, product island table, checkout counter, bright spotlights"),
    "lobby": (4, "grand building lobby, reception desk, bench seating, indoor planters, marble floor, glass entrance doors"),
    "restroom": (2, "clean public restroom, row of washbasins with mirrors, opaque cubicle doors, tiled walls"),
    "cleaning": (2, "building cleaning storage room, mop rack, cleaning cart, utility sink, shelves with supplies"),
    "security": (3, "building security office, wall of CCTV monitors, duty desk with chair, lockers"),
    "power": (4, "industrial electrical machine room, gray metal switchgear cabinets with glowing indicator lights and meters, large transformer, yellow warning stripes, cable trays on the ceiling, concrete walls"),
    "water": (3, "industrial pump room, large blue cylindrical water tank, pumps, thick pipes and red valves, concrete walls and floor"),
}
SEED_BASE = 82301


def graph_for(settings: dict, facility_id: str, seed: int) -> dict:
    cells, subject = SUBJECTS[facility_id]
    ratio = cells * 128 / 160
    height = 384
    width = int(round(height * ratio / 16.0)) * 16
    if width > 2048:
        width = 2048
        height = int(round(width / ratio / 16.0)) * 16
    width = max(width, 512)
    scene = {**settings, "characterLoraStrength": 0.0}
    graph = base.build_graph(f"vertical_city/world/stopgap_interior_{facility_id}", ", ".join([COMMON, subject]), seed, width, height, scene)
    graph["6"]["inputs"]["text"] = NEGATIVE
    for node in ("12", "13", "14", "15", "16"):
        graph.pop(node, None)
    return graph


def trim_margins(image: Image.Image) -> Image.Image:
    """Crop a uniform frame/margin the model sometimes paints around the room (border colour = outer ring median)."""
    import numpy as np

    rgb = np.asarray(image.convert("RGB")).astype(np.int32)
    ring = np.concatenate([rgb[:2].reshape(-1, 3), rgb[-2:].reshape(-1, 3), rgb[:, :2].reshape(-1, 3), rgb[:, -2:].reshape(-1, 3)])
    border = np.median(ring, axis=0)
    differs = np.abs(rgb - border).sum(axis=2) > 60
    rows = np.where(differs.mean(axis=1) > 0.55)[0]
    cols = np.where(differs.mean(axis=0) > 0.55)[0]
    if rows.size == 0 or cols.size == 0:
        return image
    top, bottom, left, right = int(rows[0]), int(rows[-1]) + 1, int(cols[0]), int(cols[-1]) + 1
    if (bottom - top) < image.height * 0.5 or (right - left) < image.width * 0.5:
        return image
    return image.crop((left, top, right, bottom))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", choices=list(SUBJECTS))
    parser.add_argument("--seed-offset", type=int, default=0)
    parser.add_argument("--retrim", action="store_true", help="only trim margins of the existing PNGs")
    args = parser.parse_args()
    if args.retrim:
        for facility_id in args.only or list(SUBJECTS):
            path = OUT_DIR / f"{facility_id}.png"
            if path.exists():
                with Image.open(path) as image:
                    trimmed = trim_margins(image.convert("RGB")).resize(image.size, Image.LANCZOS)
                trimmed.save(path, optimize=True)
        return 0
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT_DIR / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {"files": []}
    files = {entry["id"]: entry for entry in manifest.get("files", [])}
    wanted = args.only or list(SUBJECTS)
    queued = []
    for index, facility_id in enumerate(wanted):
        seed = SEED_BASE + list(SUBJECTS).index(facility_id) * 10 + args.seed_offset
        queued.append((facility_id, seed, base.post(args.host, graph_for(settings, facility_id, seed))))
    for facility_id, seed, prompt_id in queued:
        images = base.wait(args.host, prompt_id).get("outputs", {}).get("11", {}).get("images", [])
        if not images:
            print(f"{facility_id}: no image", file=sys.stderr)
            return 1
        out = OUT_DIR / f"{facility_id}.png"
        base.copy_alpha_output(args.host, images[0], out)
        cells = SUBJECTS[facility_id][0]
        with Image.open(out) as image:
            trim_margins(image.convert("RGB")).resize((cells * 128, 160), Image.LANCZOS).save(out, optimize=True)
        files[facility_id] = {"id": facility_id, "file": out.name, "pixelWidth": cells * 128, "pixelHeight": 160, "seed": seed,
                              "subject": SUBJECTS[facility_id][1]}
        print(f"{facility_id}: {out}")
    manifest = {
        "id": "stopgap_interiors_v001",
        "status": "owner_approved_interior_art_2026_11_27",
        "method": "ComfyUI Anima Base v1.0 + anima-style LoRA 0.8 (character LoRA strength 0); differs from the owner-approved facility art method (ChatGPT image generation, no facility LoRA).",
        "approval": "Generated with ComfyUI at the owner's request on 2026-11-27 and approved by the owner for in-game interior use on 2026-11-27. Not produced with the ChatGPT facility-art method; layout (floor line, entrances, furniture zones) is not validated against FACILITY_ASSET_LAYOUT_SPEC.",
        "layout": "FACILITY_ASSET_LAYOUT_SPEC canvas 128 px/cell x 160 px; image stretched to it (floor line, entrances and furniture zones are NOT validated).",
        "files": sorted(files.values(), key=lambda entry: entry["id"]),
    }
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + chr(10), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

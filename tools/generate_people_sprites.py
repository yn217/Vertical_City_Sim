"""Illustrated people sprites for the world view (close zoom), in the same anime style as the interiors.

Writes assets/world/people/<id>.png: transparent full-body figures facing right, bottom-anchored on a
256x512 canvas (feet at the bottom centre), plus manifest.json. The game mirrors them for facing left and
falls back to procedural figures at lower zoom. No character LoRA (generic townspeople), anima-style LoRA.

Usage: python -I tools/generate_people_sprites.py [--only id ...] [--seed-offset N]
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
OUT_DIR = REPO_ROOT / "assets" / "world" / "people"
COMMON = (
    "anima_style, masterpiece, best quality, solo, one person only, full body from head to shoes, "
    "side view facing right, profile, slim natural proportions about six heads tall, clean lineart, soft cel shading, "
    "anime game character sprite, plain white background, no shadow on the ground, no text"
)
NEGATIVE = (
    "worst quality, low quality, blurry, multiple people, two people, crowd, cropped, cut off feet, cut off head, "
    "close-up, portrait, chibi, super deformed, big head, text, letters, logo, watermark, signature, frame, border, "
    "background scenery, floor pattern, photorealistic, 3d render"
)
SPRITES = {
    "office_man_stand": "young businessman in a dark navy suit with white shirt and tie, black hair, holding a slim briefcase, standing",
    "office_woman_stand": "young businesswoman in a grey blazer, white blouse and knee-length skirt, brown bob hair, holding a folder, standing",
    "office_man_sit": "businessman in a dark suit sitting on an office chair, typing on a laptop on his knees, seated pose",
    "office_woman_sit": "businesswoman in a beige cardigan and skirt sitting on an office chair, writing in a notebook, seated pose",
    "casual_man_stand": "young man in a casual hoodie, jeans and sneakers, short brown hair, standing relaxed",
    "casual_woman_stand": "young woman in a light spring dress and cardigan, long black hair, standing relaxed",
    "shopper_woman": "woman in a casual coat carrying colourful paper shopping bags, ponytail, walking",
    "tourist_backpack": "tourist in a t-shirt, shorts and sun hat with a backpack, holding a camera, walking",
    "hotel_guest": "traveller in a trench coat pulling a rolling suitcase, walking",
    "elder_man": "kind elderly man with grey hair in a sweater vest and slacks, holding a walking stick, standing",
    "diner_man_sit": "man in a casual shirt sitting on a simple wooden chair, holding a coffee cup with both hands, seated pose",
    "diner_woman_sit": "woman in a blouse and long skirt sitting on a simple wooden chair, holding chopsticks and a small bowl, seated pose",
    # Variants so rows of the same kind of person do not look like clones.
    "office_man2_sit": "middle-aged businessman with glasses in a light grey suit sitting on an office chair, reading documents, seated pose",
    "office_woman2_sit": "businesswoman with a long ponytail in a navy pantsuit sitting on an office chair, talking on a phone, seated pose",
    "office_man2_stand": "young office worker in shirt sleeves and loose tie, no jacket, carrying a coffee cup and a tablet, standing",
    "office_woman2_stand": "office woman with short black hair in a white blouse and dark trousers, holding a smartphone, standing",
    "casual_man2_stand": "young man in a denim jacket, white t-shirt, chinos and cap, standing with hands in pockets",
    "casual_woman2_stand": "young woman in an oversized hoodie and pleated skirt with a tote bag, twin buns hair, standing",
}
SEED_BASE = 84101


def graph_for(settings: dict, key: str, seed: int) -> dict:
    scene = {**settings, "characterLoraStrength": 0.0}
    graph = base.build_graph(f"vertical_city/world/people_{key}", ", ".join([COMMON, SPRITES[key]]), seed, 512, 896, scene)
    graph["6"]["inputs"]["text"] = NEGATIVE
    return graph


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", choices=list(SPRITES))
    parser.add_argument("--seed-offset", type=int, default=0)
    args = parser.parse_args()
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    keys = args.only or list(SPRITES)
    queued = []
    for key in keys:
        seed = SEED_BASE + list(SPRITES).index(key) * 10 + args.seed_offset
        queued.append((key, seed, base.post(args.host, graph_for(settings, key, seed))))
    manifest_path = OUT_DIR / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {
        "id": "world_people_v001",
        "use": "world view people at close zoom (mirrored for facing left); procedural figures remain the fallback",
        "source": "ComfyUI, Anima Base v1.0 + anima-style LoRA, character LoRA strength 0, BiRefNet background removal (tools/generate_people_sprites.py)",
        "license": "Non-commercial project; model/LoRA terms per assets/characters/koharu_rikka/manifest.json rightsReview",
        "canvas": {"width": 256, "height": 512, "anchor": "bottom-center feet"},
        "sprites": {},
    }
    for key, seed, prompt_id in queued:
        outputs = base.wait(args.host, prompt_id).get("outputs", {})
        alpha_images = outputs.get("16", {}).get("images", [])
        if len(alpha_images) != 1:
            print(f"Unexpected ComfyUI outputs for {key}", file=sys.stderr)
            return 1
        path = OUT_DIR / f"{key}.png"
        base.copy_alpha_output(args.host, alpha_images[0], path)
        base.fit_cutout(path, target_height_ratio=0.96, anchor="bottom")
        # Uniform scale only (no anisotropic stretch): fit inside 256x512, feet on the bottom centre.
        with Image.open(path) as image:
            source = image.convert("RGBA")
        scale = min(256 / source.width, 512 / source.height)
        fitted = source.resize((round(source.width * scale), round(source.height * scale)), Image.LANCZOS)
        canvas = Image.new("RGBA", (256, 512), (0, 0, 0, 0))
        canvas.alpha_composite(fitted, ((256 - fitted.width) // 2, 512 - fitted.height))
        canvas.save(path)
        manifest["sprites"][key] = {"file": f"{key}.png", "seed": seed, "promptId": prompt_id, "prompt": SPRITES[key], "approval": "generated_2026_11_28_owner_preapproved"}
        print(key, path.relative_to(REPO_ROOT).as_posix(), flush=True)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

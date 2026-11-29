"""Second walking frame for each standing people sprite (2-frame walk cycle), made by img2img from the
standing sprite so outfit, hair and colours stay the same.

Reads assets/world/people/<id>.png and writes <id>_walk.png on the same 256x512 canvas: the new figure is
scaled to the same height as the standing figure (uniform scale) with the feet on the same bottom-centre
point, so switching frames does not change size or position.

Usage: python -I tools/generate_people_walk_frames.py [--only id ...] [--denoise 0.55] [--seed-offset N]
"""
from __future__ import annotations

import argparse
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image  # noqa: E402

import generate_koharu_assets as base  # noqa: E402
import generate_people_sprites as sprites  # noqa: E402
from generate_world_backdrop import upload_image  # noqa: E402

PEOPLE_DIR = sprites.OUT_DIR
STANDING = ["office_man_stand", "office_woman_stand", "office_man2_stand", "office_woman2_stand", "casual_man_stand",
            "casual_woman_stand", "casual_man2_stand", "casual_woman2_stand", "shopper_woman", "tourist_backpack",
            "hotel_guest", "elder_man"]
SEED_BASE = 86101


def graph_for(settings: dict, key: str, source_name: str, seed: int, denoise: float, pose: str) -> dict:
    scene = {**settings, "characterLoraStrength": 0.0, "denoise": denoise}
    prompt = ", ".join([sprites.COMMON, sprites.SPRITES[key], pose])
    graph = base.build_graph(f"vertical_city/world/people_{key}_walk", prompt, seed, 512, 1024, scene)
    graph["6"]["inputs"]["text"] = sprites.NEGATIVE + ", standing still, both feet together"
    graph["19"] = {"class_type": "LoadImage", "inputs": {"image": source_name}}
    graph["20"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["19", 0], "vae": ["9", 0]}}
    graph["8"]["inputs"]["latent_image"] = ["20", 0]
    return graph


def figure_bounds(image: Image.Image) -> tuple[int, int, int, int]:
    box = image.getchannel("A").getbbox()
    if box is None:
        raise ValueError("empty sprite")
    return box


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", choices=STANDING)
    parser.add_argument("--denoise", type=float, default=0.55)
    parser.add_argument("--seed-offset", type=int, default=0)
    parser.add_argument("--suffix", default="walk", help="output frame name: <id>_<suffix>.png (walk / walk2)")
    parser.add_argument("--pose", default="walking, mid stride, one leg stepping forward, arms swinging naturally")
    args = parser.parse_args()
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
    keys = args.only or STANDING
    temp_dir = Path(tempfile.mkdtemp(prefix="vcs_walk_"))
    queued = []
    for key in keys:
        source = Image.open(PEOPLE_DIR / f"{key}.png").convert("RGBA")
        white = Image.new("RGBA", source.size, (255, 255, 255, 255))
        white.alpha_composite(source)
        upload_path = temp_dir / f"walk_src_{key}.png"
        white.convert("RGB").resize((512, 1024), Image.LANCZOS).save(upload_path)
        name = upload_image(args.host, upload_path)
        seed = SEED_BASE + STANDING.index(key) * 10 + args.seed_offset
        queued.append((key, seed, base.post(args.host, graph_for(settings, key, name, seed, args.denoise, args.pose))))
    manifest_path = PEOPLE_DIR / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    for key, seed, prompt_id in queued:
        outputs = base.wait(args.host, prompt_id).get("outputs", {})
        alpha_images = outputs.get("16", {}).get("images", [])
        if len(alpha_images) != 1:
            print(f"Unexpected ComfyUI outputs for {key}", file=sys.stderr)
            return 1
        raw_path = temp_dir / f"{key}_{args.suffix}_raw.png"
        base.copy_alpha_output(args.host, alpha_images[0], raw_path)
        standing = Image.open(PEOPLE_DIR / f"{key}.png").convert("RGBA")
        sx0, sy0, sx1, sy1 = figure_bounds(standing)
        raw = Image.open(raw_path).convert("RGBA")
        figure = raw.crop(figure_bounds(raw))
        # Uniform scale to the standing figure's height; feet on the same bottom-centre point.
        scale = (sy1 - sy0) / figure.height
        figure = figure.resize((max(1, round(figure.width * scale)), sy1 - sy0), Image.LANCZOS)
        canvas = Image.new("RGBA", standing.size, (0, 0, 0, 0))
        center_x = (sx0 + sx1) // 2
        canvas.alpha_composite(figure, (max(0, min(standing.width - figure.width, center_x - figure.width // 2)), sy1 - figure.height))
        canvas.save(PEOPLE_DIR / f"{key}_{args.suffix}.png")
        manifest["sprites"][f"{key}_{args.suffix}"] = {"file": f"{key}_{args.suffix}.png", "seed": seed, "promptId": prompt_id, "source": f"{key}.png (img2img denoise {args.denoise}, pose: {args.pose})", "approval": "generated_2026_11_28_owner_preapproved" if args.suffix == "walk" else "pending_owner_review"}
        print(key, "walk frame", flush=True)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

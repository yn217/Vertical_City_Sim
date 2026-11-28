"""Generate title-screen candidates through the local ComfyUI API.

- assets/ui/title/background.png: 1920x1080 tower-at-dusk scenery, no character, no text
  (Anima Base + anima-style LoRA only; the character LoRA is bypassed with strength 0).
- assets/characters/koharu_rikka/title_present.png: 1024x1536 transparent knee-up presenting pose
  (same model stack as tools/generate_koharu_assets.py).
Prototype candidates: art style and character design still need approval.

Usage: python -I tools/generate_title_assets.py [--only background|present ...] [--seed-offset N]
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
BACKGROUND = REPO_ROOT / "assets" / "ui" / "title" / "background.png"
BACKGROUND_DAY = REPO_ROOT / "assets" / "ui" / "title" / "background_day.png"
PRESENT = REPO_ROOT / "assets" / "characters" / "koharu_rikka" / "title_present.png"

BACKGROUND_PROMPT = (
    "anima_style, masterpiece, best quality, no humans, scenery, wide shot, "
    "a gigantic futuristic skyscraper tower with layered sky gardens and glowing glass floors on the right side, "
    "modern city skyline at dusk, golden sunset light, purple and blue sky with soft clouds, river reflecting city lights, "
    "elevated train track curving around the tower, the left half of the image is calm open sky and distant buildings, "
    "detailed anime background art, cinematic lighting, no text, no letters, no logo, no signage"
)
# Daytime variant for the console-light UI (white x sky blue): bright, airy, same composition rules.
BACKGROUND_DAY_PROMPT = (
    "anima_style, masterpiece, best quality, no humans, scenery, wide shot, "
    "a tall modern glass skyscraper tower with green sky gardens and terraces on the right side, "
    "bright clear daytime, vivid blue sky with soft white cumulus clouds, fresh green street trees and a sunny plaza, "
    "clean modern city skyline in light pastel tones stretching across the whole width, one continuous seamless panorama, "
    "the tower stands right of center and wide open sky with distant low buildings fills the left, consistent lighting everywhere, "
    "detailed anime background art, soft natural daylight, airy and cheerful, no text, no letters, no logo, no signage"
)
BACKGROUND_NEGATIVE = (
    "worst quality, low quality, blurry, 1girl, person, people, character, text, letters, logo, watermark, signature, "
    "frame, border, user interface, photorealistic, 3d render"
)
PRESENT_PROMPT_EXTRA = (
    "cowboy shot, knee-up, body turned slightly to viewer right, presenting with open right hand raised to the side at shoulder height, "
    "palm up welcoming gesture, holding a slim black tablet against chest with left arm, bright open-mouth smile, "
    "navy knee-length pencil skirt, dark tights, entire head and both hair buns inside frame, clear space above the hair"
)


def background_graph(settings: dict, seed: int, prompt: str = BACKGROUND_PROMPT, prefix: str = "vertical_city/ui/title_background") -> dict:
    scene = {**settings, "characterLoraStrength": 0.0}
    graph = base.build_graph(prefix, prompt, seed, 1344, 768, scene)
    graph["6"]["inputs"]["text"] = BACKGROUND_NEGATIVE
    for node in ("12", "13", "14", "15", "16"):
        graph.pop(node)
    graph["17"] = {"class_type": "LatentUpscale", "inputs": {"samples": ["8", 0], "upscale_method": "bislerp", "width": 1920, "height": 1088, "crop": "disabled"}}
    graph["18"] = {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["17", 0], "seed": seed, "steps": settings["steps"], "cfg": settings["cfg"], "sampler_name": settings["sampler"], "scheduler": settings["scheduler"], "denoise": 0.45}}
    graph["10"]["inputs"]["samples"] = ["18", 0]
    return graph


def present_graph(settings: dict, seed: int) -> dict:
    positive = ", ".join([base.CHARACTER, base.OUTFIT, PRESENT_PROMPT_EXTRA, "plain white background, clean lineart, soft cel shading, visual novel character sprite"])
    graph = base.build_graph("vertical_city/characters/koharu_rikka_title_present", positive, seed, 1024, 1536, settings)
    graph["6"]["inputs"]["text"] = base.NEGATIVE + ", pleated skirt, plaid skirt, gray skirt, miniskirt"
    return graph


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", choices=["background", "background_day", "present"])
    parser.add_argument("--seed-offset", type=int, default=0)
    args = parser.parse_args()
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
    wanted = set(args.only or ["background", "present"])
    jobs = []
    if "background" in wanted:
        jobs.append(("background", 75401 + args.seed_offset, background_graph(settings, 75401 + args.seed_offset), "11", BACKGROUND))
    if "background_day" in wanted:
        seed = 75421 + args.seed_offset
        jobs.append(("background_day", seed, background_graph(settings, seed, BACKGROUND_DAY_PROMPT, "vertical_city/ui/title_background_day"), "11", BACKGROUND_DAY))
    if "present" in wanted:
        jobs.append(("present", 75411 + args.seed_offset, present_graph(settings, 75411 + args.seed_offset), "16", PRESENT))
    queued = [(job, base.post(args.host, job[2])) for job in jobs]
    log = {}
    for (kind, seed, _graph, node, path), prompt_id in queued:
        images = base.wait(args.host, prompt_id).get("outputs", {}).get(node, {}).get("images", [])
        if len(images) != 1:
            print(f"Unexpected ComfyUI outputs for {kind}", file=sys.stderr)
            return 1
        base.copy_alpha_output(args.host, images[0], path)
        if kind.startswith("background"):
            with Image.open(path) as source:
                image = source.convert("RGB")
            top = (image.height - 1080) // 2
            image.crop((0, top, 1920, top + 1080)).save(path, format="PNG", optimize=True)
        else:
            base.fit_cutout(path, target_height_ratio=0.94, anchor="bottom")
        log[kind] = {"seed": seed, "promptId": prompt_id, "output": images[0], "asset": path.relative_to(REPO_ROOT).as_posix()}
        print(kind, path.relative_to(REPO_ROOT).as_posix(), flush=True)
    print(json.dumps(log, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())

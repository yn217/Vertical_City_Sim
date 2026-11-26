"""Generate non-canonical VC-12 facility art candidates through local ComfyUI.

The outputs are review material only. They are intentionally written outside
assets/facilities so the game cannot load them before art and license approval.
Usage: python tools/generate_facility_candidates.py [--ids lobby,office,...]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
import time
from urllib.parse import urlencode
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "data" / "spec" / "facility_assets_v04.json"
OUTPUT_DIR = ROOT / "assets" / "facility_candidates" / "vc12_review"
WORKFLOW_PATH = ROOT / "assets" / "characters" / "koharu_rikka" / "reference_workflow.json"
DEFAULT_IDS = ("lobby", "office", "apartment", "convenience", "cafe", "stairs", "elevator_standard")
STYLE_LORA = "anima-style-epoch35-lr5e5.safetensors"


def post_json(host: str, path: str, payload: dict) -> dict:
    request = urllib.request.Request(
        f"{host.rstrip('/')}{path}",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.loads(response.read())


def wait_for_prompt(host: str, prompt_id: str, timeout: int = 900) -> dict:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        with urllib.request.urlopen(f"{host.rstrip('/')}/history/{prompt_id}", timeout=30) as response:
            history = json.loads(response.read()).get(prompt_id, {})
        if history.get("outputs"):
            return history
        if history.get("status", {}).get("status_str") == "error":
            raise RuntimeError(f"ComfyUI failed prompt {prompt_id}: {history['status']}")
        time.sleep(2)
    raise TimeoutError(f"ComfyUI prompt timed out: {prompt_id}")


def scaled_prompt(asset: dict, width: int, height: int, flat_2d: bool) -> tuple[str, str]:
    scale = 2
    positive = str(asset["prompt"])
    positive = positive.replace(
        f"Canvas target {asset['pixelWidth']}x{asset['pixelHeight']} pixels after processing.",
        f"Canvas target {width}x{height} pixels.",
    )
    positive = positive.replace("first 96 px clear", f"first {96 * scale} px clear")
    positive = positive.replace("floor baseline at 144 px", f"floor baseline at {144 * scale} px")
    positive += " Standalone finished 2D game-art panel only, fill the entire canvas with the room, no presentation board."
    negative = str(asset["negativePrompt"]) + ", measurement numbers, dimensions, arrows, callouts, labels, floor numbers, scale ruler, drafting marks, blueprint, presentation sheet, frame border, title, caption"
    if flat_2d:
        positive += " Flat hand-painted 2D side-scrolling game background, strict straight-on side elevation, camera parallel to the wall, only front-facing surfaces visible, furniture drawn as flat front-view silhouettes, all horizontal floor edges remain exactly horizontal."
        negative += ", 3d render, CGI, miniature diorama, isometric, oblique camera, visible side walls, perspective floor plane, vanishing point, floor receding into depth, photo"
    if asset["id"] == "stairs":
        positive += " Exactly two floor levels only: an upper landing at y=144 and a lower landing at y=304 in the final 128x320 panel. One continuous straight staircase connects the lower and upper landings with visible treads and a handrail."
        negative += ", elevator, lift doors, repeated room bays, extra story, third floor, three floors, stack of rooms, more than two levels, windows on stacked floors"
    return positive, negative


def build_graph(asset: dict, seed: int, style_strength: float, flat_2d: bool) -> tuple[dict, str, str, int, int]:
    # Render at 2x and downsample with a high quality filter after generation.
    width = int(asset["pixelWidth"]) * 2
    height = int(asset["pixelHeight"]) * 2
    positive, negative = scaled_prompt(asset, width, height, flat_2d)
    identifier = str(asset["id"])
    graph = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "Anima-Base-v1.0.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_06b_base.safetensors", "type": "qwen_image"}},
        "3": {"class_type": "LoraLoaderModelOnly", "inputs": {"model": ["1", 0], "lora_name": STYLE_LORA, "strength_model": style_strength}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": positive}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": negative}},
        "6": {"class_type": "EmptySD3LatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "7": {"class_type": "KSampler", "inputs": {"model": ["3", 0], "positive": ["4", 0], "negative": ["5", 0], "latent_image": ["6", 0], "seed": seed, "steps": 24, "cfg": 4.5, "sampler_name": "euler", "scheduler": "simple", "denoise": 1.0}},
        "8": {"class_type": "VAELoader", "inputs": {"vae_name": "qwen_image_vae.safetensors"}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["7", 0], "vae": ["8", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": f"vertical_city/vc12_review/{identifier}_candidate"}},
    }
    return graph, positive, negative, width, height


def download_image(host: str, image: dict, destination: Path) -> None:
    query = urlencode({"filename": image["filename"], "subfolder": image.get("subfolder", ""), "type": image.get("type", "output")})
    with urllib.request.urlopen(f"{host.rstrip('/')}/view?{query}", timeout=60) as response:
        payload = response.read()
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(payload)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--ids", default=",".join(DEFAULT_IDS))
    parser.add_argument("--seed", type=int, default=781200)
    parser.add_argument("--style-strength", type=float, default=0.8)
    parser.add_argument("--flat-2d", action="store_true", help="reinforce flat front-elevation game art in candidate prompts")
    parser.add_argument("--output-dir", type=Path, default=OUTPUT_DIR)
    args = parser.parse_args()

    try:
        spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
        reference = json.loads(WORKFLOW_PATH.read_text(encoding="utf-8"))
        ref_settings = reference["workflow"]
        model_node = next(node for node in ref_settings.values() if node["class_type"] == "UNETLoader")
        clip_node = next(node for node in ref_settings.values() if node["class_type"] == "CLIPLoader")
        vae_node = next(node for node in ref_settings.values() if node["class_type"] == "VAELoader")
        sampler_node = next(node for node in ref_settings.values() if node["class_type"] == "KSampler")
        if (
            model_node["inputs"].get("unet_name") != "Anima-Base-v1.0.safetensors"
            or clip_node["inputs"].get("clip_name") != "qwen_3_06b_base.safetensors"
            or vae_node["inputs"].get("vae_name") != "qwen_image_vae.safetensors"
            or sampler_node["inputs"].get("steps") != 24
        ):
            raise ValueError("reference workflow no longer matches the expected generation baseline")
        assets = {asset["id"]: asset for asset in spec["assets"]}
        selected = [value.strip() for value in args.ids.split(",") if value.strip()]
        missing = [identifier for identifier in selected if identifier not in assets]
        if missing:
            raise ValueError(f"unknown facility asset IDs: {missing}")

        queued: list[tuple[dict, str]] = []
        for index, identifier in enumerate(selected):
            asset = assets[identifier]
            graph, positive, negative, width, height = build_graph(asset, args.seed + index, args.style_strength, args.flat_2d)
            result = post_json(args.host, "/prompt", {"prompt": graph, "client_id": "vertical_city_vc12_review"})
            queued.append((asset, str(result["prompt_id"]), args.seed + index, positive, negative, width, height))
            print(f"queued {identifier}: {result['prompt_id']}", flush=True)

        records = []
        for asset, prompt_id, seed, positive, negative, width, height in queued:
            history = wait_for_prompt(args.host, prompt_id)
            images = history.get("outputs", {}).get("10", {}).get("images", [])
            if len(images) != 1:
                raise RuntimeError(f"expected one image for {asset['id']}, got {len(images)}")
            target = args.output_dir / f"{asset['id']}_s{seed}_candidate_raw.png"
            download_image(args.host, images[0], target)
            records.append({
                "id": asset["id"],
                "status": "review_candidate_not_approved",
                "source": f"ComfyUI local; Anima-Base-v1.0 + {STYLE_LORA} (strength {args.style_strength:g})",
                "promptId": prompt_id,
                "seed": seed,
                "rawFile": target.name,
                "renderSize": [width, height],
                "targetSize": [asset["pixelWidth"], asset["pixelHeight"]],
                "entrances": asset["entrances"],
                "licenseStatus": "unverified; do not distribute or mark as canonical",
                "positivePrompt": positive,
                "negativePrompt": negative,
            })
            print(f"saved {target}", flush=True)

        args.output_dir.mkdir(parents=True, exist_ok=True)
        manifest = {
            "schemaVersion": 1,
            "purpose": "VC-12 art-direction review only; not runtime assets",
            "referenceWorkflow": WORKFLOW_PATH.relative_to(ROOT).as_posix(),
            "settings": {"baseModel": "Anima-Base-v1.0.safetensors", "textEncoder": "qwen_3_06b_base.safetensors", "styleLora": STYLE_LORA, "styleLoraStrength": args.style_strength, "vae": "qwen_image_vae.safetensors", "steps": 24, "cfg": 4.5, "sampler": "euler", "scheduler": "simple", "renderScale": 2, "flat2dPrompt": args.flat_2d},
            "assets": records,
            "approval": "pending",
        }
        manifest_path = args.output_dir / f"candidate_manifest_s{args.seed}.json"
        manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        return 0
    except (OSError, json.JSONDecodeError, KeyError, ValueError, StopIteration, TimeoutError, RuntimeError) as error:
        print(f"Generation failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

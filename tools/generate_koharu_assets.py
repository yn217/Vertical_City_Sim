"""Generate koharu_rikka management-assistant portraits through the local ComfyUI API.

Model and sampler settings are loaded from the ComfyUI graph extracted from the
reference image into assets/characters/koharu_rikka/reference_workflow.json.
The character prompts replace the school outfit with a city-operations uniform.

Usage: python -I tools/generate_koharu_assets.py [--host http://127.0.0.1:8189]
"""
import argparse
import json
from pathlib import Path
import sys
import time
from urllib.parse import urlencode
import urllib.request
from PIL import Image

OUTFIT = (
    "wearing a tailored deep navy city-operations blazer with subtle teal piping, "
    "ivory high-neck blouse, small plain gold circular building insignia pin, "
    "narrow muted teal neck ribbon, professional friendly urban management assistant outfit, "
    "clearly not a school uniform, no cardigan"
)
CHARACTER = (
    "koharu_rikka, anima_style, masterpiece, best quality, 1girl, solo, "
    "original fictional young city building coordinator, silver gray medium hair with straight bangs, "
    "two small hair buns high on head, pink heart hairpin on viewer right, pink eyes"
)
PORTRAIT_FRAME = (
    "chest-up portrait, medium framing, entire head and both hair buns fully inside frame, "
    "visible air above hair, leave at least ten percent blank margin above top of hair, "
    "face and shoulders centered, facing viewer, same head size, same face center, same shoulder position"
)
STYLE = "plain white background, clean lineart, soft cel shading, visual novel reaction sprite"
NEGATIVE = (
    "worst quality, low quality, blurry, photorealistic, 3d render, bad anatomy, extra fingers, "
    "missing fingers, extra limbs, duplicate girl, multiple girls, wrong hair color, school uniform, "
    "sailor collar, school blazer, cardigan, overalls, dungarees, denim, bib, apron, washed out colors, "
    "overexposure, brand logos, text, letters, watermark, signature, detailed background, cropped head, "
    "cropped hair, hair cut off by frame, inconsistent camera angle"
)

# key: (seed, expression tokens) -- seeds and expressions follow the reference set.
EXPRESSIONS = {
    "reaction_sss": (75100, "overjoyed, radiant open smile, sparkling eyes, bright lifted brows, delighted reaction"),
    "reaction_s": (75101, "very happy, broad warm smile, lively eyes, cheerful reaction"),
    "reaction_a": (75102, "satisfied gentle smile, relaxed eyes, pleased reaction"),
    "reaction_b": (75103, "calm neutral expression, small polite smile, composed eyes"),
    "reaction_c": (75104, "slightly disappointed, softened brows, tentative small smile, concerned eyes"),
    "reaction_f": (75105, "sad but gentle, downcast eyes, subdued mouth, apologetic expression, not angry"),
}
FULL_BODY = (
    75111,
    "full body standing, centered figure occupying about eighty-eight percent of the canvas height, "
    "entire hairstyle and both hair buns fully inside the frame, at least ten percent clear space above the hair, "
    "entire shoes and soles visible, feet aligned to a fixed bottom-center baseline touching the bottom edge, "
    "no cropping at head or shoes, "
    "facing viewer, standing straight, holding a slim tablet at waist, navy knee-length pencil skirt, "
    "dark tights, simple black low heel shoes, friendly composed smile",
)
VERSION = "v002"
REPO_ROOT = Path(__file__).resolve().parents[1]
ASSET_DIR = REPO_ROOT / "assets" / "characters" / "koharu_rikka"
REFERENCE_WORKFLOW_PATH = ASSET_DIR / "reference_workflow.json"


def load_reference_settings(path: Path) -> tuple[dict, str]:
    with path.open("r", encoding="utf-8") as file:
        metadata = json.load(file)
    workflow = metadata.get("workflow")
    if not isinstance(workflow, dict):
        raise ValueError("reference workflow must contain a workflow object")

    def one_node(class_type: str) -> dict:
        matches = [node for node in workflow.values() if node.get("class_type") == class_type]
        if len(matches) != 1:
            raise ValueError(f"expected one {class_type} node, found {len(matches)}")
        return matches[0].get("inputs", {})

    unet = one_node("UNETLoader")
    clip = one_node("CLIPLoader")
    vae = one_node("VAELoader")
    sampler = one_node("KSampler")
    latent = one_node("EmptySD3LatentImage")
    lora_nodes = [node.get("inputs", {}) for node in workflow.values() if node.get("class_type") == "LoraLoaderModelOnly"]
    character = next((node for node in lora_nodes if "koharu" in str(node.get("lora_name", "")).lower()), None)
    style = next((node for node in lora_nodes if node is not character), None)
    if character is None or style is None:
        raise ValueError("reference workflow must contain character and style LoRA nodes")

    settings = {
        "baseModel": str(unet["unet_name"]),
        "characterLora": str(character["lora_name"]),
        "characterLoraStrength": float(character["strength_model"]),
        "styleLora": str(style["lora_name"]),
        "styleLoraStrength": float(style["strength_model"]),
        "textEncoder": str(clip["clip_name"]),
        "textEncoderType": str(clip["type"]),
        "vae": str(vae["vae_name"]),
        "steps": int(sampler["steps"]),
        "cfg": float(sampler["cfg"]),
        "sampler": str(sampler["sampler_name"]),
        "scheduler": str(sampler["scheduler"]),
        "denoise": float(sampler.get("denoise", 1.0)),
        "referenceWidth": int(latent["width"]),
        "referenceHeight": int(latent["height"]),
    }
    reference_positive = next(
        str(node.get("inputs", {}).get("text", ""))
        for node in workflow.values()
        if node.get("class_type") == "CLIPTextEncode" and "koharu_rikka" in str(node.get("inputs", {}).get("text", ""))
    )
    return settings, reference_positive


def build_graph(prefix: str, positive: str, seed: int, width: int, height: int, settings: dict) -> dict:
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": settings["baseModel"], "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": settings["textEncoder"], "type": settings["textEncoderType"]}},
        "3": {"class_type": "LoraLoaderModelOnly", "inputs": {"model": ["1", 0], "lora_name": settings["characterLora"], "strength_model": settings["characterLoraStrength"]}},
        "4": {"class_type": "LoraLoaderModelOnly", "inputs": {"model": ["3", 0], "lora_name": settings["styleLora"], "strength_model": settings["styleLoraStrength"]}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": positive}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": NEGATIVE}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["7", 0], "seed": seed, "steps": settings["steps"], "cfg": settings["cfg"], "sampler_name": settings["sampler"], "scheduler": settings["scheduler"], "denoise": settings["denoise"]}},
        "9": {"class_type": "VAELoader", "inputs": {"vae_name": settings["vae"]}},
        "10": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["9", 0]}},
        "11": {"class_type": "SaveImage", "inputs": {"images": ["10", 0], "filename_prefix": prefix + "_raw"}},
        "12": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": "birefnet.safetensors"}},
        "13": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["12", 0], "image": ["10", 0]}},
        "14": {"class_type": "InvertMask", "inputs": {"mask": ["13", 0]}},
        "15": {"class_type": "JoinImageWithAlpha", "inputs": {"image": ["10", 0], "alpha": ["14", 0]}},
        "16": {"class_type": "SaveImage", "inputs": {"images": ["15", 0], "filename_prefix": prefix}},
    }


def post(host: str, graph: dict) -> str:
    body = json.dumps({"prompt": graph}).encode("utf-8")
    request = urllib.request.Request(host.rstrip("/") + "/prompt", data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request) as response:
        return json.loads(response.read())["prompt_id"]


def wait(host: str, prompt_id: str) -> dict:
    while True:
        with urllib.request.urlopen(f"{host.rstrip('/')}/history/{prompt_id}") as response:
            history = json.loads(response.read())
        if prompt_id in history:
            return history[prompt_id]
        time.sleep(2)


def copy_alpha_output(host: str, image: dict, output_path: Path) -> None:
    query = urlencode({
        "filename": image["filename"],
        "subfolder": image.get("subfolder", ""),
        "type": image.get("type", "output"),
    })
    with urllib.request.urlopen(f"{host.rstrip('/')}/view?{query}") as response:
        output = response.read()
    output_path.parent.mkdir(parents=True, exist_ok=True)
    temporary_path = output_path.with_suffix(output_path.suffix + ".tmp")
    temporary_path.write_bytes(output)
    temporary_path.replace(output_path)


def fit_cutout(output_path: Path, target_height_ratio: float, anchor: str) -> None:
    """Fit a transparent cutout while preserving proportions and its named vertical anchor."""
    with Image.open(output_path) as source:
        image = source.convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError(f"full-body cutout has no visible pixels: {output_path}")
    subject = image.crop(bounds)
    target_height = round(image.height * target_height_ratio)
    max_width = round(image.width * 0.92)
    scale = min(target_height / subject.height, max_width / subject.width)
    size = (max(1, round(subject.width * scale)), max(1, round(subject.height * scale)))
    subject = subject.resize(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", image.size, (0, 0, 0, 0))
    y = image.height - subject.height if anchor == "bottom" else (image.height - subject.height) // 2
    canvas.alpha_composite(subject, ((image.width - subject.width) // 2, y))
    canvas.save(output_path, format="PNG", optimize=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--reference-workflow", type=Path, default=REFERENCE_WORKFLOW_PATH)
    parser.add_argument("--asset-dir", type=Path, default=ASSET_DIR)
    parser.add_argument("--only", choices=[*EXPRESSIONS.keys(), "full_front"], nargs="+", help="generate only selected variants")
    args = parser.parse_args()
    try:
        settings, reference_positive = load_reference_settings(args.reference_workflow)
    except (OSError, json.JSONDecodeError, KeyError, StopIteration, ValueError) as error:
        print(f"Cannot load reference ComfyUI workflow: {error}", file=sys.stderr)
        return 2
    selected = set(args.only) if args.only else {*EXPRESSIONS.keys(), "full_front"}
    jobs = []
    positive_prompts = {}
    for key, (seed, expression) in EXPRESSIONS.items():
        if key not in selected:
            continue
        positive = ", ".join([CHARACTER, PORTRAIT_FRAME, OUTFIT, STYLE, expression])
        positive_prompts[key] = positive
        jobs.append((key, build_graph(f"vertical_city/characters/koharu_rikka_coordinator_{key}_{VERSION}", positive, seed, 1024, 1024, settings)))
    if "full_front" in selected:
        seed, pose = FULL_BODY
        positive = ", ".join([CHARACTER, OUTFIT, pose, "plain white background, clean lineart, soft cel shading, character standing sprite"])
        positive_prompts["full_front"] = positive
        jobs.append(("full_front", build_graph(f"vertical_city/characters/koharu_rikka_coordinator_full_front_{VERSION}", positive, seed, 1024, 1536, settings)))
    queued = [(key, post(args.host, graph)) for key, graph in jobs]
    results = {}
    for key, prompt_id in queued:
        history = wait(args.host, prompt_id)
        outputs = history.get("outputs", {})
        raw_images = outputs.get("11", {}).get("images", [])
        alpha_images = outputs.get("16", {}).get("images", [])
        if len(raw_images) != 1 or len(alpha_images) != 1:
            print(f"Unexpected ComfyUI outputs for {key}: raw={len(raw_images)}, alpha={len(alpha_images)}", file=sys.stderr)
            return 1
        output_path = args.asset_dir / f"{key}.png"
        copy_alpha_output(args.host, alpha_images[0], output_path)
        if key.startswith("reaction_"):
            fit_cutout(output_path, target_height_ratio=0.80, anchor="center")
        elif key == "full_front":
            fit_cutout(output_path, target_height_ratio=0.90, anchor="bottom")
        results[key] = {
            "promptId": prompt_id,
            "rawOutput": raw_images[0],
            "alphaOutput": alpha_images[0],
            "assetPath": output_path.as_posix(),
        }
        print(key, results[key], flush=True)

    manifest_path = args.asset_dir / "manifest.json"
    if manifest_path.is_file():
        with manifest_path.open("r", encoding="utf-8") as file:
            manifest = json.load(file)
        generation = manifest.setdefault("generation", {})
        generation.update(settings)
        generation["referenceWorkflow"] = args.reference_workflow.name
        generation["referencePositivePrompt"] = reference_positive
        generation["negativePrompt"] = NEGATIVE
        existing_prompts = generation.get("positivePrompts", {})
        if not isinstance(existing_prompts, dict):
            existing_prompts = {}
        existing_prompts.update(positive_prompts)
        generation["positivePrompts"] = existing_prompts
        generation["outfit"] = OUTFIT
        generation["alphaProcessing"] = "BiRefNet RemoveBackground -> InvertMask -> JoinImageWithAlpha; reaction portraits cropped to subject and proportionally fitted to 80% canvas height centered; full_front fitted to 90% canvas height with bottom-center foot anchor"
        previous_outputs = manifest.get("latestGeneratedOutputs", {})
        if not isinstance(previous_outputs, dict):
            previous_outputs = {}
        previous_outputs.update(results)
        manifest["latestGeneratedOutputs"] = previous_outputs
        temporary_path = manifest_path.with_suffix(".json.tmp")
        temporary_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        temporary_path.replace(manifest_path)
    print(json.dumps(results, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Generate world-view backdrop panoramas through the local ComfyUI API.

assets/ui/world/skyline_<variant>.png (1920x704): distant city skyline behind the player's tower, used as
screen-space scenery in the world view (decoration only; no game data, no facility art, no characters).
Variants: day, dusk, night, cross-faded by in-game daylight. Only dusk is generated; day and night are
colour-graded from it (--grade, numpy/PIL) so the horizon, bridge and skyline line up when cross-faded. Same model stack as the title background
(Anima Base + anima-style LoRA, character LoRA bypassed). Prototype candidates pending art-style approval.

Usage: python -I tools/generate_world_backdrop.py [--seed-offset N]   (generate dusk, then grade day/night)
       python -I tools/generate_world_backdrop.py --grade              (re-grade only; overwrites day)
       python -I tools/generate_world_backdrop.py --day-img2img 0.55   (after --grade: repaint day with clouds/detail)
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
OUT_DIR = REPO_ROOT / "assets" / "ui" / "world"
COMMON = (
    "anima_style, masterpiece, best quality, no humans, scenery, very wide panoramic shot, "
    "distant modern city skyline seen from far away across a wide river, long suspension bridge on the left, "
    "skyscrapers clustered near the horizon, the horizon line in the lower third, large open sky above, "
    "no building in the foreground, nothing in the center foreground, flat even composition, "
    "detailed anime background art, no text, no letters, no logo, no signage"
)
VARIANTS = {
    "day": "bright clear daytime, blue sky with soft white clouds, sunlight, light haze over the city",
    "dusk": "dusk after sunset, purple and deep blue sky, warm orange glow along the horizon, city lights starting to turn on, river reflecting lights",
    "night": "night, dark navy starry sky, city full of glowing windows and lights, river reflecting colorful lights, illuminated bridge",
}
NEGATIVE = (
    "worst quality, low quality, blurry, 1girl, person, people, character, text, letters, logo, watermark, signature, "
    "frame, border, user interface, photorealistic, 3d render, close-up building, giant tower in foreground, interior"
)
SEEDS = {"day": 81201, "dusk": 81211, "night": 81221}


def graph_for(settings: dict, variant: str, seed: int) -> dict:
    scene = {**settings, "characterLoraStrength": 0.0}
    prompt = ", ".join([COMMON, VARIANTS[variant]])
    graph = base.build_graph(f"vertical_city/ui/world_skyline_{variant}", prompt, seed, 1536, 576, scene)
    graph["6"]["inputs"]["text"] = NEGATIVE
    for node in ("12", "13", "14", "15", "16"):
        graph.pop(node, None)
    graph["17"] = {"class_type": "LatentUpscale", "inputs": {"samples": ["8", 0], "upscale_method": "bislerp", "width": 1920, "height": 720, "crop": "disabled"}}
    graph["18"] = {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["17", 0], "seed": seed, "steps": settings["steps"], "cfg": settings["cfg"], "sampler_name": settings["sampler"], "scheduler": settings["scheduler"], "denoise": 0.45}}
    graph["10"]["inputs"]["samples"] = ["18", 0]
    return graph


def upload_image(host: str, path: Path) -> str:
    """POST a local PNG to ComfyUI /upload/image and return its server-side name."""
    import urllib.request
    import uuid

    boundary = uuid.uuid4().hex
    crlf = chr(13) + chr(10)
    head = (f"--{boundary}" + crlf + f'Content-Disposition: form-data; name="image"; filename="{path.name}"' + crlf
            + "Content-Type: image/png" + crlf + crlf)
    tail = (crlf + f"--{boundary}" + crlf + 'Content-Disposition: form-data; name="overwrite"' + crlf + crlf + "true" + crlf
            + f"--{boundary}--" + crlf)
    body = head.encode() + path.read_bytes() + tail.encode()
    request = urllib.request.Request(host.rstrip("/") + "/upload/image", data=body,
                                     headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    with urllib.request.urlopen(request) as response:
        return json.loads(response.read())["name"]


def day_img2img_graph(settings: dict, source_name: str, seed: int, denoise: float) -> dict:
    """Repaint the dusk panorama as daytime, keeping its horizon, bridge and skyline layout (img2img)."""
    scene = {**settings, "characterLoraStrength": 0.0, "denoise": denoise}
    prompt = ", ".join([COMMON, VARIANTS["day"], "vivid saturated blue sky, bright white clouds, sunlit glass skyscrapers, blue river"])
    graph = base.build_graph("vertical_city/ui/world_skyline_day_i2i", prompt, seed, 1920, 704, scene)
    graph["6"]["inputs"]["text"] = NEGATIVE + ", night, dusk, sunset, dark sky, city lights, haze, fog, washed out"
    for node in ("12", "13", "14", "15", "16"):
        graph.pop(node, None)
    graph["19"] = {"class_type": "LoadImage", "inputs": {"image": source_name}}
    graph["20"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["19", 0], "vae": ["9", 0]}}
    graph["8"]["inputs"]["latent_image"] = ["20", 0]
    return graph


def night_img2img_graph(settings: dict, source_name: str, seed: int, denoise: float) -> dict:
    """Repaint the colour-graded night panorama as a painted night city (lit windows, stars, reflections), keeping
    its horizon, bridge and skyline layout so day/dusk/night still cross-fade cleanly (img2img)."""
    scene = {**settings, "characterLoraStrength": 0.0, "denoise": denoise}
    prompt = ", ".join([COMMON, VARIANTS["night"], "countless warm and cool lit office windows, glowing street lights along the bridge, faint stars, deep navy sky"])
    graph = base.build_graph("vertical_city/ui/world_skyline_night_i2i", prompt, seed, 1920, 704, scene)
    graph["6"]["inputs"]["text"] = NEGATIVE + ", daylight, blue sky, sunset, orange sky, white clouds"
    for node in ("12", "13", "14", "15", "16"):
        graph.pop(node, None)
    graph["19"] = {"class_type": "LoadImage", "inputs": {"image": source_name}}
    graph["20"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["19", 0], "vae": ["9", 0]}}
    graph["8"]["inputs"]["latent_image"] = ["20", 0]
    return graph


def grade_from_dusk() -> None:
    """Colour-grade skyline_day/skyline_night from skyline_dusk so horizon, bridge and skyline line up exactly."""
    import numpy as np
    from PIL import ImageFilter

    src = np.asarray(Image.open(OUT_DIR / "skyline_dusk.png").convert("RGB")).astype(np.float32) / 255.0
    height = src.shape[0]
    lum = (0.299 * src[..., 0] + 0.587 * src[..., 1] + 0.114 * src[..., 2])[..., None]
    y = np.linspace(0, 1, height)[:, None, None]
    sky = np.array([0.36, 0.62, 0.92]) * (1 - y) + np.array([0.80, 0.90, 0.98]) * y
    day = np.clip((0.62 * sky + 0.38 * (lum * 1.3 + 0.2)) * np.array([0.95, 1.0, 1.04]), 0, 1)
    day = np.clip(day + (lum - np.mean(lum)) * 0.8 * np.array([0.6, 0.65, 0.7]), 0, 1)
    blur = np.asarray(Image.fromarray((lum[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))).astype(np.float32)[..., None] / 255.0
    lights = np.clip((lum - blur - 0.05) * 6.0, 0, 1)
    night = np.clip(src * np.array([0.30, 0.33, 0.55]) + lights * np.array([1.0, 0.85, 0.55]) * 0.9, 0, 1)
    for name, array in (("day", day), ("night", night)):
        Image.fromarray((array * 255).astype(np.uint8)).save(OUT_DIR / f"skyline_{name}.png", optimize=True)


def write_manifest(generated: dict, day_i2i: dict | None = None) -> None:
    """generated: {variant: seed} for freshly generated variants; day/night are always recorded as graded."""
    manifest_path = OUT_DIR / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {}
    old = {entry["file"]: entry for entry in manifest.get("files", [])}
    dusk_seed = generated.get("dusk", old.get("skyline_dusk.png", {}).get("seed", SEEDS["dusk"]))
    common = {"pixelWidth": 1920, "pixelHeight": 704, "use": "world view backdrop, bottom edge aligned to the ground line"}
    files = [
        ({"file": "skyline_day.png", "variant": "day", **common, "derivedFrom": "skyline_dusk.png colour-graded (--grade), then img2img repaint (--day-img2img)", **day_i2i}
         if day_i2i else
         {"file": "skyline_day.png", "variant": "day", **common, "derivedFrom": "skyline_dusk.png colour-graded (generate_world_backdrop.py --grade)"}),
        {"file": "skyline_dusk.png", "variant": "dusk", **common, "seed": dusk_seed},
        {"file": "skyline_night.png", "variant": "night", **common, "derivedFrom": "skyline_dusk.png colour-graded (generate_world_backdrop.py --grade)"},
    ]
    manifest = {
        "id": "world_backdrop_v001",
        "status": "prototype_candidate_pending_art_style_approval",
        "files": files,
        "source": "skyline_dusk.png generated locally with ComfyUI (tools/generate_world_backdrop.py): Anima Base v1.0 + anima-style LoRA 0.8, character LoRA bypassed (strength 0). Day/night are numpy/PIL colour grades of the dusk image.",
        "license": "Prototype use only until the art style and model licence review are approved.",
        "notes": "Screen-space scenery behind the world view, not facility art. Mockup images were used only as mood reference, not traced or copied.",
    }
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + chr(10), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--seed-offset", type=int, default=0)
    parser.add_argument("--grade", action="store_true", help="only colour-grade day/night from the existing skyline_dusk.png")
    parser.add_argument("--day-img2img", type=float, metavar="DENOISE", help="repaint skyline_day.png with img2img (e.g. 0.6) from the colour-graded day image (run --grade first)")
    parser.add_argument("--night-img2img", type=float, metavar="DENOISE", help="repaint skyline_night.png with img2img (e.g. 0.45) from the colour-graded night image")
    args = parser.parse_args()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if args.night_img2img:
        settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
        seed = SEEDS["night"] + args.seed_offset
        name = upload_image(args.host, OUT_DIR / "skyline_night.png")
        prompt_id = base.post(args.host, night_img2img_graph(settings, name, seed, args.night_img2img))
        images = base.wait(args.host, prompt_id).get("outputs", {}).get("11", {}).get("images", [])
        if not images:
            print("night: no image", file=sys.stderr)
            return 1
        out = OUT_DIR / "skyline_night.png"
        base.copy_alpha_output(args.host, images[0], out)
        with Image.open(out) as image:
            image.convert("RGB").save(out, optimize=True)
        manifest_path = OUT_DIR / "manifest.json"
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        for entry in manifest.get("files", []):
            if entry.get("file") == "skyline_night.png":
                entry["derivedFrom"] = "skyline_dusk.png colour-graded (--grade), then img2img repaint (--night-img2img)"
                entry["seed"] = seed
                entry["denoise"] = args.night_img2img
        manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + chr(10), encoding="utf-8")
        print("ok")
        return 0
    if args.day_img2img:
        settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
        seed = SEEDS["day"] + args.seed_offset
        name = upload_image(args.host, OUT_DIR / "skyline_day.png")
        prompt_id = base.post(args.host, day_img2img_graph(settings, name, seed, args.day_img2img))
        images = base.wait(args.host, prompt_id).get("outputs", {}).get("11", {}).get("images", [])
        if not images:
            print("day: no image", file=sys.stderr)
            return 1
        out = OUT_DIR / "skyline_day.png"
        base.copy_alpha_output(args.host, images[0], out)
        from PIL import ImageEnhance
        with Image.open(out) as image:
            day = image.convert("RGB").resize((1920, 704), Image.LANCZOS)
        day = ImageEnhance.Contrast(ImageEnhance.Color(day).enhance(1.3)).enhance(1.08)
        day.save(out, optimize=True)
        write_manifest({}, day_i2i={"seed": seed, "denoise": args.day_img2img})
        print("ok")
        return 0
    if not args.grade:
        settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH)
        seed = SEEDS["dusk"] + args.seed_offset
        prompt_id = base.post(args.host, graph_for(settings, "dusk", seed))
        images = base.wait(args.host, prompt_id).get("outputs", {}).get("11", {}).get("images", [])
        if not images:
            print("dusk: no image", file=sys.stderr)
            return 1
        out = OUT_DIR / "skyline_dusk.png"
        base.copy_alpha_output(args.host, images[0], out)
        with Image.open(out) as image:
            image.convert("RGB").resize((1920, 704), Image.LANCZOS).save(out, optimize=True)
        write_manifest({"dusk": seed})
    grade_from_dusk()
    write_manifest({})
    print("ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

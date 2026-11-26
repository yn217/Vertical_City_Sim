#!/usr/bin/env python3
"""Generate one review-only seated Koharu sprite through the local ComfyUI API."""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import sys
import time
import uuid
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
TOOLS_PATH = REPO / "tools/generate_koharu_assets.py"
REFERENCE_WORKFLOW = REPO / "assets/characters/koharu_rikka/reference_workflow.json"
HOST = "http://127.0.0.1:8189"
GUIDE_SIZE = (512, 512)
SPRITE_SIZE = (96, 96)
FOOTLINE_Y = 88
LLLITE_NAME = "anima-lllite-pose-1.safetensors"
LLLITE_STRENGTH = 0.9

spec = importlib.util.spec_from_file_location("koharu_workflow", TOOLS_PATH)
if spec is None or spec.loader is None:
    raise RuntimeError(f"cannot load workflow helper: {TOOLS_PATH}")
workflow_helper = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = workflow_helper
spec.loader.exec_module(workflow_helper)

PROMPT = (
    "koharu_rikka, anima_style, masterpiece, best quality, 1girl, solo, adult city operations assistant, "
    "silver gray medium hair with straight bangs, two small hair buns high on head, "
    "pink heart hairpin on viewer right, pink eyes, tailored deep navy city-operations blazer with subtle teal piping, "
    "ivory high-neck blouse, narrow muted teal neck ribbon, small plain gold circular building insignia pin, "
    "navy knee-length pencil skirt, dark tights, simple black low heel shoes, "
    "full body miniature 2D side-view game sprite, strict side profile facing right, "
    "sitting upright on an invisible chair, hips supported at chair-seat height, thighs almost horizontal, "
    "knees bent forward, both shoes flat on the ground, hands relaxed together on lap, calm professional expression, "
    "consistent body proportions, clean lineart, soft cel shading, transparent background, "
    "entire head and both shoes visible, no chair, no desk, no floor, no ground shadow"
)
NEGATIVE = (
    "worst quality, low quality, blurry, photorealistic, 3d render, front view, three-quarter view, back view, "
    "school uniform, sailor collar, cardigan, trousers, pantsuit, overalls, long coat, high heels, "
    "multiple people, extra limbs, extra legs, merged legs, missing feet, standing, walking, running, crouching, "
    "deep squat, lunge, cropped head, cropped shoes, motion blur, chair, desk, floor, background, text, letters, "
    "logo, watermark, collage, panels"
)
POSE_COLORS = [
    (255, 0, 0), (255, 85, 0), (255, 170, 0), (255, 255, 0),
    (170, 255, 0), (85, 255, 0), (0, 255, 0), (0, 255, 85),
    (0, 255, 170), (0, 255, 255), (0, 170, 255), (0, 85, 255),
    (0, 0, 255), (85, 0, 255), (170, 0, 255), (255, 0, 255),
    (255, 0, 170), (255, 0, 85),
]
BODY_EDGES = [
    (1, 2), (1, 5), (2, 3), (3, 4), (5, 6), (6, 7),
    (1, 8), (8, 9), (9, 10), (1, 11), (11, 12), (12, 13),
    (1, 0), (0, 14), (14, 16), (0, 15), (15, 17),
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


POSES = {
    "compact_squat_v1": [
        (278, 76), (256, 128), (244, 140), (236, 174), (229, 205), (268, 140),
        (278, 174), (270, 205), (246, 247), (294, 292), (287, 407), (264, 247),
        (324, 292), (317, 407), (273, 73), (284, 74), (264, 80), (290, 81),
    ],
    "upright_chair_v2": [
        (278, 76), (256, 128), (244, 140), (236, 182), (253, 229), (268, 140),
        (278, 182), (282, 229), (246, 252), (292, 272), (292, 405), (264, 252),
        (322, 272), (322, 405), (273, 73), (284, 74), (264, 80), (290, 81),
    ],
}


def create_sit_guide(path: Path, pose_variant: str) -> list[tuple[int, int]]:
    # OpenPose-18 order; upright_chair_v2 keeps thighs level and shins vertical.
    points = POSES[pose_variant]
    return create_sit_guide_points(path, points)


def create_sit_guide_points(path: Path, points: list[tuple[int, int]]) -> list[tuple[int, int]]:
    image = Image.new("RGB", GUIDE_SIZE, (0, 0, 0))
    draw = ImageDraw.Draw(image)
    for edge_index, (a, b) in enumerate(BODY_EDGES):
        draw.line([points[a], points[b]], fill=POSE_COLORS[edge_index], width=11)
    for point_index, point in enumerate(points):
        color = POSE_COLORS[point_index % len(POSE_COLORS)]
        radius = 7 if point_index < 14 else 4
        draw.ellipse((point[0]-radius, point[1]-radius, point[0]+radius, point[1]+radius), fill=color)
    image.save(path, format="PNG")
    return points


def upload_image(host: str, path: Path) -> str:
    boundary = "----Codex" + uuid.uuid4().hex
    payload = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{path.name}\"\r\n"
        "Content-Type: image/png\r\n\r\n"
    ).encode("utf-8") + path.read_bytes() + f"\r\n--{boundary}--\r\n".encode("utf-8")
    request = Request(host + "/upload/image", data=payload, headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    with urlopen(request, timeout=30) as response:
        result = json.loads(response.read())
    return f"{result['subfolder']}/{result['name']}" if result.get("subfolder") else result["name"]


def wait_for_job(host: str, prompt_id: str, timeout_seconds: int = 900) -> dict:
    deadline = time.monotonic() + timeout_seconds
    while time.monotonic() < deadline:
        with urlopen(f"{host}/history/{prompt_id}", timeout=10) as response:
            history = json.loads(response.read())
        if prompt_id in history:
            return history[prompt_id]
        time.sleep(2)
    raise TimeoutError(f"ComfyUI job timed out: {prompt_id}")


def fit_sprite(source_path: Path, output_path: Path) -> dict:
    with Image.open(source_path) as source:
        image = source.convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("generated cutout has empty alpha")
    subject = image.crop(bounds)
    # Seated body is intentionally shorter than the 72 px standing sprite.
    scale = min(58 / subject.height, 70 / subject.width)
    size = (max(1, round(subject.width * scale)), max(1, round(subject.height * scale)))
    subject = subject.resize(size, Image.Resampling.LANCZOS)
    sprite = Image.new("RGBA", SPRITE_SIZE, (0, 0, 0, 0))
    sprite.alpha_composite(subject, ((96-size[0])//2, FOOTLINE_Y-size[1]))
    sprite.save(output_path, format="PNG", optimize=True)
    with Image.open(output_path) as result:
        alpha_bounds = result.getchannel("A").getbbox()
    assert result.size == SPRITE_SIZE and alpha_bounds and alpha_bounds[3] == FOOTLINE_Y
    center_x = (alpha_bounds[0] + alpha_bounds[2]) / 2
    if abs(center_x - 48) > 0.5:
        raise ValueError(f"seated sprite center anchor drifted: {center_x}")
    return {"sourceAlphaBounds": list(bounds), "fittedAlphaBounds": list(alpha_bounds), "fittedSubjectSizePx": list(size)}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default=HOST)
    parser.add_argument("--output-name", default="character_sit_candidate_v2")
    parser.add_argument("--pose", choices=POSES, default="upright_chair_v2")
    parser.add_argument("--seed", type=int, default=75113)
    args = parser.parse_args()
    output = HERE / args.output_name
    if output.exists() and any(output.iterdir()):
        raise FileExistsError(f"refusing to overwrite review output: {output}")
    output.mkdir(parents=True, exist_ok=True)
    guide_path = output / "sit_pose_guide.png"
    points = create_sit_guide(guide_path, args.pose)
    host = args.host.rstrip("/")
    guide_name = upload_image(host, guide_path)
    settings, reference_positive = workflow_helper.load_reference_settings(REFERENCE_WORKFLOW)
    settings["styleLoraStrength"] = 0.8  # preserve the recorded source-image settings
    graph = workflow_helper.build_graph(
        f"vertical_city/candidates/koharu_rikka_{args.pose}", PROMPT, args.seed, 512, 512, settings
    )
    graph["6"]["inputs"]["text"] = NEGATIVE
    graph["17"] = {"class_type": "LoadImage", "inputs": {"image": guide_name}}
    graph["18"] = {
        "class_type": "AnimaLLLiteApply_sdscripts",
        "inputs": {
            "model": ["4", 0], "lllite_name": LLLITE_NAME, "image": ["17", 0],
            "strength": LLLITE_STRENGTH, "start_percent": 0.0, "end_percent": 0.9,
            "preserve_wrapper": True,
        },
    }
    graph["8"]["inputs"]["model"] = ["18", 0]
    request = Request(host + "/prompt", data=json.dumps({"prompt": graph}).encode(), headers={"Content-Type": "application/json"})
    with urlopen(request, timeout=30) as response:
        prompt_id = json.loads(response.read())["prompt_id"]
    print(f"Queued seated candidate prompt={prompt_id}", flush=True)
    history = wait_for_job(host, prompt_id)
    raw_images = history.get("outputs", {}).get("11", {}).get("images", [])
    alpha_images = history.get("outputs", {}).get("16", {}).get("images", [])
    if len(raw_images) != 1 or len(alpha_images) != 1:
        raise RuntimeError(f"unexpected output count raw={len(raw_images)} alpha={len(alpha_images)}")
    raw_path = output / "koharu_seated_raw.png"
    alpha_path = output / "koharu_seated_alpha.png"
    sprite_path = output / "koharu_sit_right_00.png"
    workflow_helper.copy_alpha_output(host, raw_images[0], raw_path)
    workflow_helper.copy_alpha_output(host, alpha_images[0], alpha_path)
    fit_checks = fit_sprite(alpha_path, sprite_path)
    manifest = {
        "schemaVersion": 1,
        "id": f"koharu_rikka_office_f_sit_candidate_{args.pose}",
        "purpose": "single seated pose candidate for review; not runtime registered or approved",
        "generationTool": "ComfyUI local API",
        "sourceWorkflow": "assets/characters/koharu_rikka/reference_workflow.json",
        "sourceWorkflowSha256": sha256(REFERENCE_WORKFLOW),
        "settings": settings,
        "poseControl": {"node": "AnimaLLLiteApply_sdscripts", "model": LLLITE_NAME, "strength": LLLITE_STRENGTH},
        "poseGuide": {"variant": args.pose, "file": guide_path.name, "sizePx": list(GUIDE_SIZE), "sha256": sha256(guide_path), "openPose18PointsPx": points},
        "prompt": PROMPT,
        "negativePrompt": NEGATIVE,
        "seed": args.seed,
        "comfyPromptId": prompt_id,
        "rawOutput": {"file": raw_path.name, "sizePx": list(Image.open(raw_path).size), "sha256": sha256(raw_path)},
        "alphaOutput": {"file": alpha_path.name, "sizePx": list(Image.open(alpha_path).size), "sha256": sha256(alpha_path)},
        "sprite": {"file": sprite_path.name, "sizePx": list(SPRITE_SIZE), "sha256": sha256(sprite_path), "anchor": {"x": 48, "y": FOOTLINE_Y}, "fitChecks": fit_checks},
        "rights": "prototype candidate only; exact Koharu LoRA terms and commercial permission remain unverified; do not distribute as a cleared asset",
        "limitations": ["One frame only; does not establish a 4-frame sit/rest loop.", "No chair or foreground chair-mask is included.", "Manual anatomy, costume, furniture fit, blend, and runtime review is still required."],
    }
    (output / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"sprite": str(sprite_path), "fitChecks": fit_checks, "sha256": sha256(sprite_path)}, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Generate isolated Anima-LLLite pose-guided walk candidates in ComfyUI."""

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

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
REFERENCE_WORKFLOW = REPO / "assets/characters/koharu_rikka/reference_workflow.json"
TOOLS_PATH = REPO / "tools/generate_koharu_assets.py"
spec = importlib.util.spec_from_file_location("koharu_workflow", TOOLS_PATH)
if spec is None or spec.loader is None:
    raise RuntimeError(f"cannot load workflow helper: {TOOLS_PATH}")
workflow_helper = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = workflow_helper
spec.loader.exec_module(workflow_helper)

HOST = "http://127.0.0.1:8189"
FRAME_SIZE = (96, 96)
FOOTLINE_Y = 88
CANVAS = (512, 512)
SEED_BASE = 79213
LLLITE_NAME = "anima-lllite-pose-1.safetensors"
LLLITE_STRENGTH = 0.9
OUTFIT = (
    "koharu_rikka, anima_style, masterpiece, best quality, 1girl, solo, adult city operations assistant, "
    "silver gray medium hair with straight bangs, two small hair buns high on head, "
    "pink heart hairpin on viewer right, pink eyes, tailored deep navy city-operations blazer "
    "with subtle teal piping, ivory high-neck blouse, narrow muted teal neck ribbon, "
    "small plain gold circular building insignia pin, navy knee-length pencil skirt, dark tights, "
    "simple black low heel shoes, "
    "full body miniature 2D side-view game sprite, strict side profile facing right, "
    "upright vertical torso, short natural walking stride, relaxed knees, restrained arm swing, "
    "consistent body proportions, clean lineart, soft cel shading, transparent background, "
    "entire head and both shoes visible, no ground shadow"
)
NEGATIVE = (
    "worst quality, low quality, blurry, photorealistic, 3d render, front view, three-quarter view, "
    "back view, school uniform, sailor collar, cardigan, trousers, pantsuit, overalls, "
    "long coat, high heels, multiple people, "
    "extra limbs, extra legs, merged legs, missing feet, cropped head, cropped shoes, motion blur, "
    "ground shadow, floor, background, text, letters, logo, watermark, collage, panels, running, "
    "crouching, deep squat, lunge, exaggerated stride, leaning far forward"
)
SIMPLIFIED_STYLE = (
    "simple clean 2D game sprite, simplified graphic shapes, medium bold consistent outer contour, "
    "flat restrained cel shading, limited muted color palette, low surface detail, minimal facial detail, "
    "matte finish, no glossy highlights, miniature side-view simulation game character"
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


def frame_points(index: int) -> list[tuple[int, int]]:
    """OpenPose-18 order, explicitly changing limbs while keeping torso upright."""
    cycle = [
        {"rk": (286, 299), "ra": (322, 402), "lk": (220, 318), "la": (198, 389), "re": (235, 184), "rw": (226, 228), "le": (278, 185), "lw": (289, 225)},
        {"rk": (276, 316), "ra": (300, 405), "lk": (226, 322), "la": (214, 387), "re": (240, 187), "rw": (235, 231), "le": (273, 183), "lw": (280, 222)},
        {"rk": (257, 318), "ra": (255, 407), "lk": (282, 293), "la": (314, 381), "re": (247, 185), "rw": (250, 228), "le": (267, 185), "lw": (267, 228)},
        {"rk": (231, 314), "ra": (211, 388), "lk": (288, 314), "la": (315, 407), "re": (275, 184), "rw": (283, 223), "le": (240, 185), "lw": (234, 228)},
    ]
    phase = cycle[index % 4]
    if index >= 4:
        # Swap anatomical left/right for the return half of the cycle.
        phase = {"rk": phase["lk"], "ra": phase["la"], "lk": phase["rk"], "la": phase["ra"], "re": phase["le"], "rw": phase["lw"], "le": phase["re"], "lw": phase["rw"]}
    # OpenPose-18: nose, neck, R/L shoulders, elbows, wrists, hips, knees, ankles, eyes, ears.
    return [
        (278, 78), (256, 128), (245, 142), (232, 180), (phase["re"][0], phase["re"][1]),
        (268, 142), (280, 181), (phase["le"][0], phase["le"][1]),
        (246, 253), phase["rk"], phase["ra"], (266, 253), phase["lk"], phase["la"],
        (273, 75), (281, 75), (264, 82), (286, 82),
    ]


def create_guide(path: Path, index: int) -> None:
    image = Image.new("RGB", CANVAS, (0, 0, 0))
    draw = ImageDraw.Draw(image)
    points = frame_points(index)
    for edge_index, (a, b) in enumerate(BODY_EDGES):
        draw.line([points[a], points[b]], fill=POSE_COLORS[edge_index], width=11)
    for point_index, point in enumerate(points):
        color = POSE_COLORS[point_index % len(POSE_COLORS)]
        radius = 7 if point_index < 14 else 4
        draw.ellipse((point[0]-radius, point[1]-radius, point[0]+radius, point[1]+radius), fill=color)
    # Small toe cues reinforce the fixed ground line without introducing a floor plane.
    draw.line([points[10], (points[10][0]+22, 408)], fill=POSE_COLORS[10], width=8)
    draw.line([points[13], (points[13][0]+22, 408)], fill=POSE_COLORS[12], width=8)
    image.save(path, format="PNG")


def upload_image(host: str, path: Path) -> str:
    boundary = "----Codex" + uuid.uuid4().hex
    payload = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{path.name}\"\r\n"
        "Content-Type: image/png\r\n\r\n"
    ).encode("utf-8") + path.read_bytes() + f"\r\n--{boundary}--\r\n".encode("utf-8")
    request = Request(host.rstrip("/") + "/upload/image", data=payload, headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    with urlopen(request, timeout=30) as response:
        result = json.loads(response.read())
    if result.get("subfolder"):
        return f"{result['subfolder']}/{result['name']}"
    return result["name"]


def wait_for_job(host: str, prompt_id: str, timeout_seconds: int = 900) -> dict:
    deadline = time.monotonic() + timeout_seconds
    while time.monotonic() < deadline:
        with urlopen(f"{host.rstrip('/')}/history/{prompt_id}", timeout=10) as response:
            history = json.loads(response.read())
        if prompt_id in history:
            return history[prompt_id]
        time.sleep(2)
    raise TimeoutError(f"ComfyUI job timed out: {prompt_id}")


def fit_sprite(source_path: Path, target_path: Path) -> dict:
    with Image.open(source_path) as source:
        image = source.convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError(f"empty alpha output: {source_path}")
    subject = image.crop(bounds)
    scale = min(72 / subject.height, 68 / subject.width)
    size = (max(1, round(subject.width * scale)), max(1, round(subject.height * scale)))
    subject = subject.resize(size, Image.Resampling.LANCZOS)
    sprite = Image.new("RGBA", FRAME_SIZE, (0, 0, 0, 0))
    sprite.alpha_composite(subject, ((96-size[0])//2, FOOTLINE_Y-size[1]))
    sprite.save(target_path, format="PNG", optimize=True)
    with Image.open(target_path) as result:
        alpha_bounds = result.getchannel("A").getbbox()
        assert result.size == FRAME_SIZE and alpha_bounds is not None
        assert alpha_bounds[3] == FOOTLINE_Y and abs((alpha_bounds[0]+alpha_bounds[2])/2-48) <= 0.5
    return {"sourceAlphaBounds": list(bounds), "fittedAlphaBounds": list(alpha_bounds), "fittedSubjectSizePx": list(size)}


def make_graph(prefix: str, guide_name: str, positive: str, seed: int, settings: dict) -> dict:
    graph = workflow_helper.build_graph(prefix, positive, seed, 512, 512, settings)
    graph["6"]["inputs"]["text"] = NEGATIVE
    graph["17"] = {"class_type": "LoadImage", "inputs": {"image": guide_name}}
    graph["18"] = {
        "class_type": "AnimaLLLiteApply_sdscripts",
        "inputs": {
            "model": ["4", 0],
            "lllite_name": LLLITE_NAME,
            "image": ["17", 0],
            "strength": LLLITE_STRENGTH,
            "start_percent": 0.0,
            "end_percent": 0.9,
            "preserve_wrapper": True,
        },
    }
    graph["8"]["inputs"]["model"] = ["18", 0]
    return graph


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default=HOST)
    parser.add_argument("--output-name", default="character_walk_candidate_v4")
    parser.add_argument("--limit", type=int, default=0, help="generate only the first N frames as a probe")
    parser.add_argument("--simplified-style", action="store_true", help="append a reduced-detail 2D sprite style prompt")
    parser.add_argument("--style-lora-strength", type=float, help="override the style LoRA strength for this isolated candidate")
    args = parser.parse_args()
    output = ROOT / args.output_name
    if output.exists() and any(output.iterdir()):
        raise FileExistsError(f"refusing to overwrite candidate output: {output}")
    output.mkdir(parents=True, exist_ok=True)
    guides_dir = output / "pose_guides"
    guides_dir.mkdir()
    settings, reference_positive = workflow_helper.load_reference_settings(REFERENCE_WORKFLOW)
    if not settings.get("characterLora") or not settings.get("styleLora"):
        raise ValueError("expected character and style LoRA settings in reference workflow")
    if args.style_lora_strength is not None:
        if not 0.0 <= args.style_lora_strength <= 2.0:
            raise ValueError("style LoRA strength must be between 0.0 and 2.0")
        settings["styleLoraStrength"] = args.style_lora_strength
    frame_count = 8 if args.limit <= 0 else min(args.limit, 8)
    frames = []
    for index in range(frame_count):
        guide_path = guides_dir / f"walk_pose_{index:02d}.png"
        create_guide(guide_path, index)
        guide_name = upload_image(args.host, guide_path)
        phase = f"consistent short natural side-profile walking keyframe {index+1} of 8, upright torso, relaxed arms, restrained leg movement"
        style = f", {SIMPLIFIED_STYLE}" if args.simplified_style else ""
        positive = f"{OUTFIT}{style}, {phase}"
        prompt_id = workflow_helper.post(
            args.host,
            make_graph(f"vertical_city/candidates/koharu_rikka_walk_pose_v4_{index:02d}", guide_name, positive, SEED_BASE + index * 73, settings),
        )
        history = wait_for_job(args.host, prompt_id)
        alpha_images = history.get("outputs", {}).get("16", {}).get("images", [])
        if len(alpha_images) != 1:
            raise RuntimeError(f"frame {index}: expected one alpha output, found {len(alpha_images)}")
        alpha_path = output / f"walk_right_{index:02d}_alpha.png"
        workflow_helper.copy_alpha_output(args.host, alpha_images[0], alpha_path)
        sprite_path = output / f"walk_right_{index:02d}.png"
        fit_checks = fit_sprite(alpha_path, sprite_path)
        frames.append({
            "id": f"walk_right_{index:02d}",
            "file": sprite_path.name,
            "alphaSource": alpha_path.name,
            "sha256": hashlib.sha256(sprite_path.read_bytes()).hexdigest(),
            "seed": SEED_BASE + index * 73,
            "prompt": positive,
            "guide": guide_path.relative_to(output).as_posix(),
            "guideSha256": hashlib.sha256(guide_path.read_bytes()).hexdigest(),
            "comfyPromptId": prompt_id,
            "fitChecks": fit_checks,
        })
        print(f"PASS frame {index:02d} size={fit_checks['fittedSubjectSizePx']} prompt={prompt_id}", flush=True)

    sheet = Image.new("RGBA", (FRAME_SIZE[0] * frame_count, FRAME_SIZE[1]), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        with Image.open(output / frame["file"]) as image:
            sheet.alpha_composite(image.convert("RGBA"), (index*FRAME_SIZE[0], 0))
    sheet_path = output / f"walk_right_sheet_{frame_count}f.png"
    sheet.save(sheet_path, format="PNG", optimize=True)
    manifest = {
        "schemaVersion": 1,
        "id": f"koharu_rikka_office_f_walk_pose_controlled_{args.output_name}",
        "purpose": "pose-controlled character animation candidate only; no runtime registration or approval",
        "generationTool": "ComfyUI local API",
        "sourceWorkflow": "assets/characters/koharu_rikka/reference_workflow.json",
        "sourceWorkflowSha256": hashlib.sha256(REFERENCE_WORKFLOW.read_bytes()).hexdigest(),
        "settings": settings,
        "poseControl": {"node": "AnimaLLLiteApply_sdscripts", "model": LLLITE_NAME, "strength": LLLITE_STRENGTH, "startPercent": 0.0, "endPercent": 0.9, "guideFormat": "DWPose-style colored 18-point body skeleton"},
        "referencePositivePrompt": reference_positive,
        "promptPrefix": OUTFIT,
        "styleInstructions": SIMPLIFIED_STYLE if args.simplified_style else None,
        "negativePrompt": NEGATIVE,
        "frameSizePx": list(FRAME_SIZE),
        "frames": frame_count,
        "fps": 10,
        "loop": True,
        "direction": "right",
        "anchor": {"x": 48, "y": FOOTLINE_Y},
        "spriteSheet": {"file": sheet_path.name, "sizePx": list(sheet.size), "sha256": hashlib.sha256(sheet_path.read_bytes()).hexdigest()},
        "frameManifest": frames,
        "rights": "candidate_only; Anima model weights are non-commercial, Anima model card permits commercial use of outputs; Koharu Rikka commercial use requires separate TOKYO6 permission; exact character-LoRA terms are unverified; model weights are not included",
        "reviewStatus": "probe_pending_manual_visual_review",
    }
    (output / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS sheet {sheet_path.name} {sheet.size}", flush=True)


if __name__ == "__main__":
    main()

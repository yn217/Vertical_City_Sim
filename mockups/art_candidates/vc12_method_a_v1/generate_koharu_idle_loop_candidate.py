#!/usr/bin/env python3
"""Generate a review-only four-frame Koharu idle loop through the local ComfyUI API."""

from __future__ import annotations

import hashlib
import json
import argparse
import sys
import time
import uuid
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
WORKFLOW_PATH = REPO / "assets/characters/koharu_rikka/reference_workflow.json"
OUTPUT_DEFAULT = HERE / "character_idle_loop_candidate_v1"
OUTPUT = OUTPUT_DEFAULT
HOST = "http://127.0.0.1:8189"
GUIDE_SIZE = (512, 512)
SPRITE_SIZE = (96, 96)
FOOTLINE_Y = 88
FRAME_COUNT = 4
FPS = 4
SEED_START = 80411
LLLITE_NAME = "anima-lllite-pose-1.safetensors"
LLLITE_STRENGTH = 0.9

sys.path.insert(0, str(REPO / "tools"))
import generate_koharu_assets as workflow_helper  # noqa: E402

PROMPT = (
    "koharu_rikka, anima_style, masterpiece, best quality, 1girl, solo, adult city operations assistant, "
    "silver gray medium hair with straight bangs, two small hair buns high on head, pink heart hairpin on viewer right, "
    "pink eyes, tailored deep navy city-operations blazer with subtle teal piping, ivory high-neck blouse, "
    "narrow muted teal neck ribbon, small plain gold circular building insignia pin, navy knee-length pencil skirt, "
    "dark tights, simple black low heel shoes, full body miniature 2D side-view game sprite, strict side profile facing right, "
    "upright relaxed standing idle pose, both feet planted flat and parallel, knees relaxed, shoulders at rest, "
    "arms resting naturally by sides, calm polite expression, same body proportions, clean lineart, soft cel shading, "
    "transparent background, entire head and both shoes visible, no floor, no chair, no ground shadow"
)
NEGATIVE = (
    "worst quality, low quality, blurry, photorealistic, 3d render, front view, three-quarter view, back view, "
    "school uniform, sailor collar, cardigan, trousers, pantsuit, overalls, long coat, high heels, multiple people, "
    "extra limbs, merged legs, missing feet, walking, running, sitting, crouching, deep squat, lunge, exaggerated pose, "
    "cropped head, cropped shoes, motion blur, floor, chair, background, text, letters, logo, watermark, collage, panels"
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
BASE_POSE = [
    (278, 76), (256, 128), (244, 140), (236, 174), (246, 225), (268, 140),
    (278, 174), (286, 225), (246, 252), (246, 326), (246, 405), (264, 252),
    (264, 326), (264, 405), (273, 73), (284, 74), (264, 80), (290, 81),
]
PHASE_SHIFTS = [
    {},
    {1: (0, -1), 0: (0, -1), 2: (0, -1), 3: (-1, -1), 4: (-2, -1), 5: (0, -1), 6: (1, -1), 7: (2, -1)},
    {1: (0, 1), 0: (0, 1), 2: (0, 1), 3: (1, 1), 4: (2, 1), 5: (0, 1), 6: (-1, 1), 7: (-2, 1)},
    {1: (0, 0), 0: (0, 0), 2: (0, 0), 3: (0, 0), 4: (-1, 0), 5: (0, 0), 6: (0, 0), 7: (1, 0)},
]
PHASE_NAMES = ["neutral", "breathe_in", "breathe_out", "return"]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def make_guide(path: Path, shifts: dict[int, tuple[int, int]]) -> list[tuple[int, int]]:
    points = list(BASE_POSE)
    for index, (dx, dy) in shifts.items():
        x, y = points[index]
        points[index] = (x + dx, y + dy)
    image = Image.new("RGB", GUIDE_SIZE, (0, 0, 0))
    draw = ImageDraw.Draw(image)
    for edge_index, (start, end) in enumerate(BODY_EDGES):
        draw.line([points[start], points[end]], fill=POSE_COLORS[edge_index], width=11)
    for index, point in enumerate(points):
        radius = 7 if index < 14 else 4
        draw.ellipse((point[0] - radius, point[1] - radius, point[0] + radius, point[1] + radius), fill=POSE_COLORS[index])
    image.save(path, format="PNG")
    return points


def upload_image(path: Path) -> str:
    boundary = "----Codex" + uuid.uuid4().hex
    payload = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{path.name}\"\r\n"
        "Content-Type: image/png\r\n\r\n"
    ).encode() + path.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    request = Request(HOST + "/upload/image", data=payload, headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    with urlopen(request, timeout=30) as response:
        result = json.loads(response.read())
    return f"{result['subfolder']}/{result['name']}" if result.get("subfolder") else result["name"]


def wait_for_job(prompt_id: str) -> dict:
    deadline = time.monotonic() + 900
    while time.monotonic() < deadline:
        with urlopen(f"{HOST}/history/{prompt_id}", timeout=10) as response:
            history = json.loads(response.read())
        if prompt_id in history:
            result = history[prompt_id]
            if result.get("status", {}).get("status_str") == "error":
                raise RuntimeError(f"ComfyUI generation failed: {result.get('status')}")
            return result
        time.sleep(2)
    raise TimeoutError(f"ComfyUI job timed out: {prompt_id}")


def copy_output(image: dict, path: Path) -> None:
    from urllib.parse import urlencode

    query = urlencode({"filename": image["filename"], "subfolder": image.get("subfolder", ""), "type": image.get("type", "output")})
    with urlopen(f"{HOST}/view?{query}", timeout=30) as response:
        path.write_bytes(response.read())


def fit_sprite(source_path: Path, output_path: Path) -> dict:
    with Image.open(source_path) as source:
        image = source.convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise ValueError("generated cutout has empty alpha")
    subject = image.crop(bounds)
    scale = min(72 / subject.height, 70 / subject.width)
    size = (max(1, round(subject.width * scale)), max(1, round(subject.height * scale)))
    subject = subject.resize(size, Image.Resampling.LANCZOS)
    sprite = Image.new("RGBA", SPRITE_SIZE, (0, 0, 0, 0))
    sprite.alpha_composite(subject, ((96 - size[0]) // 2, FOOTLINE_Y - size[1]))
    sprite.save(output_path, format="PNG", optimize=True)
    with Image.open(output_path) as result:
        alpha_bounds = result.getchannel("A").getbbox()
    center_x = (alpha_bounds[0] + alpha_bounds[2]) / 2
    if result.size != SPRITE_SIZE or alpha_bounds[3] != FOOTLINE_Y or abs(center_x - 48) > 0.5:
        raise ValueError(f"sprite anchor mismatch: size={result.size} bbox={alpha_bounds} center={center_x}")
    return {"sourceAlphaBounds": list(bounds), "fittedAlphaBounds": list(alpha_bounds), "fittedSubjectSizePx": list(size)}


def generate_frame(index: int, settings: dict, seed: int, same_prompt: bool) -> dict:
    phase = PHASE_NAMES[index]
    guide_path = OUTPUT / f"idle_pose_{index:02d}.png"
    points = make_guide(guide_path, PHASE_SHIFTS[index])
    uploaded = upload_image(guide_path)
    prompt = PROMPT if same_prompt else f"{PROMPT}, subtle standing idle breathing cycle, frame {index + 1} of 4, {phase}, both ankles and shoe positions stay fixed"
    graph = workflow_helper.build_graph(f"vertical_city/candidates/koharu_rikka_idle_loop_{OUTPUT.name}_{index:02d}", prompt, seed, 512, 512, settings)
    graph["6"]["inputs"]["text"] = NEGATIVE
    graph["17"] = {"class_type": "LoadImage", "inputs": {"image": uploaded}}
    graph["18"] = {"class_type": "AnimaLLLiteApply_sdscripts", "inputs": {"model": ["4", 0], "lllite_name": LLLITE_NAME, "image": ["17", 0], "strength": LLLITE_STRENGTH, "start_percent": 0.0, "end_percent": 0.9, "preserve_wrapper": True}}
    graph["8"]["inputs"]["model"] = ["18", 0]
    request = Request(HOST + "/prompt", data=json.dumps({"prompt": graph}).encode(), headers={"Content-Type": "application/json"})
    with urlopen(request, timeout=30) as response:
        prompt_id = json.loads(response.read())["prompt_id"]
    result = wait_for_job(prompt_id)
    raw = result.get("outputs", {}).get("11", {}).get("images", [])
    alpha = result.get("outputs", {}).get("16", {}).get("images", [])
    if len(raw) != 1 or len(alpha) != 1:
        raise RuntimeError(f"frame {index}: unexpected outputs raw={len(raw)} alpha={len(alpha)}")
    raw_path = OUTPUT / f"idle_{index:02d}_raw.png"
    alpha_path = OUTPUT / f"idle_{index:02d}_alpha.png"
    sprite_path = OUTPUT / f"idle_right_{index:02d}.png"
    copy_output(raw[0], raw_path)
    copy_output(alpha[0], alpha_path)
    fit = fit_sprite(alpha_path, sprite_path)
    print(f"PASS idle frame {index:02d} seed={seed} bbox={fit['fittedAlphaBounds']} prompt={prompt_id}", flush=True)
    return {
        "index": index,
        "phase": phase,
        "seed": seed,
        "prompt": prompt,
        "comfyPromptId": prompt_id,
        "guide": {"file": guide_path.name, "sha256": sha256(guide_path), "openPose18PointsPx": points},
        "raw": {"file": raw_path.name, "sha256": sha256(raw_path), "sizePx": [512, 512]},
        "alpha": {"file": alpha_path.name, "sha256": sha256(alpha_path), "sizePx": [512, 512]},
        "sprite": {"file": sprite_path.name, "sha256": sha256(sprite_path), "sizePx": list(SPRITE_SIZE), "fitChecks": fit},
    }


def main() -> None:
    global OUTPUT
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=OUTPUT_DEFAULT)
    parser.add_argument("--same-seed", action="store_true", help="hold seed and prompt constant; vary only the pose guide")
    args = parser.parse_args()
    OUTPUT = args.output if args.output.is_absolute() else (REPO / args.output).resolve()
    if OUTPUT.exists() and any(OUTPUT.iterdir()):
        raise FileExistsError(f"refusing to overwrite review output: {OUTPUT}")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    settings, _ = workflow_helper.load_reference_settings(WORKFLOW_PATH)
    settings["styleLoraStrength"] = 0.0
    frames = [generate_frame(index, settings, SEED_START if args.same_seed else SEED_START + index, args.same_seed) for index in range(FRAME_COUNT)]
    images = [Image.open(OUTPUT / f"idle_right_{index:02d}.png").convert("RGBA") for index in range(FRAME_COUNT)]
    sheet = Image.new("RGBA", (SPRITE_SIZE[0] * FRAME_COUNT, SPRITE_SIZE[1]), (0, 0, 0, 0))
    for index, image in enumerate(images):
        sheet.alpha_composite(image, (index * SPRITE_SIZE[0], 0))
    sheet_path = OUTPUT / "idle_right_sheet_4f.png"
    sheet.save(sheet_path, optimize=True)
    gif_path = OUTPUT / "idle_right_preview_4f.gif"
    images[0].save(gif_path, save_all=True, append_images=images[1:], duration=1000 // FPS, loop=0, disposal=2, optimize=False)
    for image in images:
        image.close()
    manifest = {
        "schemaVersion": 1,
        "id": "koharu_rikka_office_f_idle_loop_candidate_v1",
        "purpose": "four-frame standing idle loop candidate; review only, no runtime registration or approval",
        "generationTool": "ComfyUI local API with Anima LLLite pose control",
        "sourceWorkflow": "assets/characters/koharu_rikka/reference_workflow.json",
        "sourceWorkflowSha256": hashlib.sha256(WORKFLOW_PATH.read_bytes()).hexdigest(),
        "settings": settings,
        "characterLoraRights": "exact Koharu LoRA terms and TOKYO6 character distribution permission remain unverified",
        "poseControl": {"node": "AnimaLLLiteApply_sdscripts", "model": LLLITE_NAME, "strength": LLLITE_STRENGTH},
        "frameSizePx": list(SPRITE_SIZE),
        "frames": FRAME_COUNT,
        "fps": FPS,
        "loop": True,
        "direction": "right",
        "anchor": {"x": 48, "y": FOOTLINE_Y},
        "frameManifest": frames,
        "generationMode": "constant_seed_and_prompt_pose_guide_variation" if args.same_seed else "independent_seed_and_phase_prompt",
        "spriteSheet": {"file": sheet_path.name, "sizePx": list(sheet.size), "sha256": sha256(sheet_path)},
        "previewGif": {"file": gif_path.name, "durationMsPerFrame": 1000 // FPS, "sha256": sha256(gif_path)},
        "limitations": [
            "Frames are separate generations; identity, outfit, silhouette, and loop continuity require manual visual review.",
            "The pose guide keeps ankle points fixed but does not prove pixel-level foot registration in generated output.",
            "This candidate is not assigned to every Waiting actor and is not a runtime asset.",
        ],
        "status": "candidate_pending_visual_loop_review",
    }
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote candidate idle loop: {OUTPUT}", flush=True)


if __name__ == "__main__":
    main()

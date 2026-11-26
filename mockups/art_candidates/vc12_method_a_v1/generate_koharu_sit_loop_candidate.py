#!/usr/bin/env python3
"""Generate a review-only 4-frame Koharu sit/rest loop through ComfyUI."""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import shutil
import sys
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image

HERE = Path(__file__).resolve().parent
SINGLE_PATH = HERE / "generate_koharu_seated_candidate.py"
spec = importlib.util.spec_from_file_location("koharu_sit", SINGLE_PATH)
if spec is None or spec.loader is None:
    raise RuntimeError(f"cannot load seated candidate helper: {SINGLE_PATH}")
sit = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = sit
spec.loader.exec_module(sit)

REFERENCE_SPRITE = HERE / "character_sit_candidate_v2/koharu_sit_right_00.png"
REFERENCE_MANIFEST = HERE / "character_sit_candidate_v2/manifest.json"
OUTPUT_DEFAULT = HERE / "character_sit_loop_candidate_v1"
SEED_START = 75114
FPS = 4


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def shifted_pose(shifts: dict[int, tuple[int, int]]) -> list[tuple[int, int]]:
    points = list(sit.POSES["upright_chair_v2"])
    for index, (dx, dy) in shifts.items():
        x, y = points[index]
        points[index] = (x + dx, y + dy)
    return points


POSE_SEQUENCE = [
    ("breath_in", {1: (0, -2), 0: (0, -1), 2: (0, -1), 5: (0, -1), 4: (2, -1), 7: (1, -1)}),
    ("relax", {1: (0, 2), 0: (0, 1), 2: (0, 1), 5: (0, 1), 4: (-3, 3), 7: (-2, 3)}),
    ("return", {1: (0, 1), 0: (0, 0), 2: (0, 0), 5: (0, 0), 4: (1, 2), 7: (1, 2)}),
]


def generate_frame(host: str, output: Path, index: int, phase: str, points: list[tuple[int, int]], seed: int, settings: dict, same_prompt: bool) -> dict:
    guide_path = output / f"sit_pose_{index:02d}.png"
    sit.create_sit_guide_points(guide_path, points)
    guide_name = sit.upload_image(host, guide_path)
    prompt = sit.PROMPT if same_prompt else f"{sit.PROMPT}, subtle seated rest animation, frame {index + 1} of 4, {phase}, slight upper-body breathing motion, legs and feet stay planted"
    graph = sit.workflow_helper.build_graph(
        f"vertical_city/candidates/koharu_rikka_sit_loop_v1_{index:02d}", prompt, seed, 512, 512, settings
    )
    graph["6"]["inputs"]["text"] = sit.NEGATIVE
    graph["17"] = {"class_type": "LoadImage", "inputs": {"image": guide_name}}
    graph["18"] = {
        "class_type": "AnimaLLLiteApply_sdscripts",
        "inputs": {
            "model": ["4", 0], "lllite_name": sit.LLLITE_NAME, "image": ["17", 0],
            "strength": sit.LLLITE_STRENGTH, "start_percent": 0.0, "end_percent": 0.9,
            "preserve_wrapper": True,
        },
    }
    graph["8"]["inputs"]["model"] = ["18", 0]
    request = Request(host + "/prompt", data=json.dumps({"prompt": graph}).encode(), headers={"Content-Type": "application/json"})
    with urlopen(request, timeout=30) as response:
        prompt_id = json.loads(response.read())["prompt_id"]
    history = sit.wait_for_job(host, prompt_id)
    raw_images = history.get("outputs", {}).get("11", {}).get("images", [])
    alpha_images = history.get("outputs", {}).get("16", {}).get("images", [])
    if len(raw_images) != 1 or len(alpha_images) != 1:
        raise RuntimeError(f"frame {index}: unexpected output count raw={len(raw_images)} alpha={len(alpha_images)}")
    raw_path = output / f"sit_{index:02d}_raw.png"
    alpha_path = output / f"sit_{index:02d}_alpha.png"
    sprite_path = output / f"sit_right_{index:02d}.png"
    sit.workflow_helper.copy_alpha_output(host, raw_images[0], raw_path)
    sit.workflow_helper.copy_alpha_output(host, alpha_images[0], alpha_path)
    fit = sit.fit_sprite(alpha_path, sprite_path)
    print(f"PASS sit frame {index:02d} seed={seed} bbox={fit['fittedAlphaBounds']} prompt={prompt_id}", flush=True)
    return {
        "index": index,
        "phase": phase,
        "seed": seed,
        "prompt": prompt,
        "comfyPromptId": prompt_id,
        "guide": {"file": guide_path.name, "sha256": sha256(guide_path), "openPose18PointsPx": points},
        "raw": {"file": raw_path.name, "sha256": sha256(raw_path), "sizePx": [512, 512]},
        "alpha": {"file": alpha_path.name, "sha256": sha256(alpha_path), "sizePx": [512, 512]},
        "sprite": {"file": sprite_path.name, "sha256": sha256(sprite_path), "sizePx": [96, 96], "fitChecks": fit},
    }


def build_previews(output: Path) -> tuple[Path, Path]:
    frame_paths = [output / f"sit_right_{index:02d}.png" for index in range(4)]
    images = [Image.open(path).convert("RGBA") for path in frame_paths]
    sheet = Image.new("RGBA", (96 * 4, 96), (0, 0, 0, 0))
    for index, image in enumerate(images):
        sheet.alpha_composite(image, (index * 96, 0))
    sheet_path = output / "sit_right_sheet_4f.png"
    sheet.save(sheet_path, optimize=True)
    gif_path = output / "sit_right_preview_4f.gif"
    images[0].save(gif_path, save_all=True, append_images=images[1:], duration=1000 // FPS, loop=0, disposal=2, optimize=False)
    for image in images:
        image.close()
    return sheet_path, gif_path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default=sit.HOST)
    parser.add_argument("--output", type=Path, default=OUTPUT_DEFAULT)
    parser.add_argument("--same-seed", action="store_true", help="hold seed and prompt constant; vary only the pose guide")
    args = parser.parse_args()
    host = args.host.rstrip("/")
    output = args.output
    if output.exists() and any(output.iterdir()):
        raise FileExistsError(f"refusing to overwrite review output: {output}")
    if not REFERENCE_SPRITE.is_file() or not REFERENCE_MANIFEST.is_file():
        raise FileNotFoundError("upright seated v2 reference candidate is missing")
    output.mkdir(parents=True, exist_ok=True)
    shutil.copy2(REFERENCE_SPRITE, output / "sit_right_00.png")
    settings, _ = sit.workflow_helper.load_reference_settings(sit.REFERENCE_WORKFLOW)
    settings["styleLoraStrength"] = 0.8
    frame_records = [{
        "index": 0,
        "phase": "neutral seated pose from v2",
        "seed": 75113,
        "sourceCandidate": REFERENCE_SPRITE.relative_to(HERE).as_posix(),
        "sprite": {"file": "sit_right_00.png", "sha256": sha256(output / "sit_right_00.png"), "sizePx": [96, 96]},
    }]
    for index, (phase, shifts) in enumerate(POSE_SEQUENCE, start=1):
        seed = 75113 if args.same_seed else SEED_START + index - 1
        frame_records.append(generate_frame(host, output, index, phase, shifted_pose(shifts), seed, settings, args.same_seed))
    sheet_path, gif_path = build_previews(output)
    manifest = {
        "schemaVersion": 1,
        "id": f"koharu_rikka_office_f_sit_rest_loop_{output.name}",
        "purpose": "4-frame sit/rest loop candidate for visual review; not runtime registered or approved",
        "generationTool": "ComfyUI local API with Anima LLLite pose control",
        "sourceWorkflow": "assets/characters/koharu_rikka/reference_workflow.json",
        "sourceWorkflowSha256": sha256(sit.REFERENCE_WORKFLOW),
        "settings": settings,
        "characterLoraRights": "exact Koharu LoRA terms remain unverified; candidate is not cleared for distribution",
        "poseControl": {"node": "AnimaLLLiteApply_sdscripts", "model": sit.LLLITE_NAME, "strength": sit.LLLITE_STRENGTH},
        "frameSizePx": [96, 96],
        "frames": 4,
        "fps": FPS,
        "loop": True,
        "direction": "right",
        "anchor": {"x": 48, "y": 88},
        "frameManifest": frame_records,
        "spriteSheet": {"file": sheet_path.name, "sizePx": [384, 96], "sha256": sha256(sheet_path)},
        "previewGif": {"file": gif_path.name, "durationMsPerFrame": 1000 // FPS, "sha256": sha256(gif_path)},
        "limitations": [
            "Frames 1-3 are independently generated and may have identity/costume variation; manual review is required.",
            "The chair foreground mask and runtime Using-state integration are not implemented.",
            "Koharu Rikka and exact character-LoRA distribution rights remain uncleared.",
        ],
        "generationMode": "constant_seed_and_prompt_pose_guide_variation" if args.same_seed else "independent_seed_and_frame_prompt",
        "status": "candidate_pending_visual_loop_review",
    }
    (output / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"output": str(output), "sheet": sheet_path.name, "gif": gif_path.name, "manifest": "manifest.json"}, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    main()

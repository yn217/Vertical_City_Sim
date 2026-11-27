#!/usr/bin/env python3
"""Generate an isolated, non-runtime 8-frame Koharu walk-cycle candidate via ComfyUI."""

from __future__ import annotations

import hashlib
import json
import sys
import time
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import urlopen

from PIL import Image

TOOLS = Path(__file__).resolve().parents[3] / "tools"
sys.path.insert(0, str(TOOLS))
from generate_koharu_assets import build_graph, copy_alpha_output, load_reference_settings, post  # noqa: E402

ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / "character_walk_candidate_v3"
REFERENCE_WORKFLOW = Path(__file__).resolve().parents[3] / "assets/characters/koharu_rikka/reference_workflow.json"
HOST = "http://127.0.0.1:8189"
SEED = 78001
FRAME_SIZE = (96, 96)
FRAME_HEIGHT = 72
FOOTLINE_Y = 88
PROMPT_PREFIX = (
    "koharu_rikka, anima_style, masterpiece, best quality, 1girl, solo, adult office worker, "
    "silver gray medium hair with straight bangs, two small hair buns high on head, "
    "pink heart hairpin on viewer right, pink eyes, tailored charcoal gray pantsuit, "
    "ivory blouse, muted teal neck ribbon, small gray tote bag held close at left side, "
    "professional office employee, full body miniature 2D side-view game sprite, upright vertical torso, "
    "small natural walking step, relaxed nearly straight knees, restrained arm swing, not running or crouching, "
    "strict side profile facing right, one figure only, entire head and both shoes visible, "
    "consistent body proportions, neutral lighting, clean lineart, soft cel shading, "
    "transparent background, feet touch one fixed horizontal baseline, no ground shadow"
)
PHASES = [
    "walk keyframe 1, front leg on screen right reaches a short step forward with relaxed knee, rear leg on screen left stays close with a lightly raised heel, opposite arms swing gently",
    "walk keyframe 2, front shoe on screen right just touches ground ahead, body stays upright over the supporting leg, rear heel lifts slightly, compact opposite arm swing",
    "walk keyframe 3, feet pass close beneath the hips, front leg on screen right supports vertically, rear leg on screen left begins to swing forward, knees only slightly flexed",
    "walk keyframe 4, passing phase, rear shoe moves beside the supporting shoe, both legs close together, upright torso and relaxed small arm swing",
    "walk keyframe 5, front leg on screen left reaches a short step forward with relaxed knee, rear leg on screen right stays close with a lightly raised heel, opposite arms swing gently",
    "walk keyframe 6, front shoe on screen left just touches ground ahead, body stays upright over the supporting leg, rear heel lifts slightly, compact opposite arm swing",
    "walk keyframe 7, feet pass close beneath the hips, front leg on screen left supports vertically, rear leg on screen right begins to swing forward, knees only slightly flexed",
    "walk keyframe 8, passing phase, rear shoe moves beside the supporting shoe, both legs close together, upright torso and relaxed small arm swing",
]
NEGATIVE = (
    "worst quality, low quality, blurry, photorealistic, 3d, front view, three-quarter view, "
    "school uniform, sailor collar, cardigan, skirt, long coat, high heels, multiple people, "
    "extra limbs, extra legs, merged legs, missing feet, cropped head, cropped shoes, "
    "motion blur, ground shadow, floor, background, text, letters, logo, watermark, collage, panels"
    ", running, crouching, deep squat, lunging, exaggerated stride, leaning far forward"
)


def wait_for_job(prompt_id: str, timeout_seconds: int = 900) -> dict:
    deadline = time.monotonic() + timeout_seconds
    while time.monotonic() < deadline:
        with urlopen(f"{HOST}/history/{prompt_id}", timeout=10) as response:
            history = json.loads(response.read())
        if prompt_id in history:
            return history[prompt_id]
        time.sleep(2)
    raise TimeoutError(f"ComfyUI job timed out: {prompt_id}")


def fit_to_sprite(path: Path) -> dict:
    with Image.open(path) as source:
        image = source.convert("RGBA")
    alpha = image.getchannel("A")
    bounds = alpha.getbbox()
    if bounds is None:
        raise ValueError(f"transparent cutout has no visible pixels: {path}")
    subject = image.crop(bounds)
    scale = min(FRAME_HEIGHT / subject.height, 68 / subject.width)
    size = (max(1, round(subject.width * scale)), max(1, round(subject.height * scale)))
    subject = subject.resize(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", FRAME_SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(subject, ((FRAME_SIZE[0] - size[0]) // 2, FOOTLINE_Y - size[1]))
    canvas.save(path, format="PNG", optimize=True)
    with Image.open(path) as result:
        fitted_alpha = result.getchannel("A")
        fitted_bounds = fitted_alpha.getbbox()
        assert result.size == FRAME_SIZE and result.mode == "RGBA"
        assert fitted_alpha.getextrema()[0] == 0 and fitted_bounds is not None
        assert abs((fitted_bounds[0] + fitted_bounds[2]) / 2 - 48) <= 0.5
        assert fitted_bounds[3] == FOOTLINE_Y
    return {"sourceAlphaBounds": list(bounds), "fittedAlphaBounds": list(fitted_bounds), "fittedSubjectSizePx": list(size)}


def main() -> None:
    if OUTPUT.exists() and any(OUTPUT.iterdir()):
        raise FileExistsError(f"Refusing to overwrite candidate output: {OUTPUT}")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    settings, reference_positive = load_reference_settings(REFERENCE_WORKFLOW)
    frames = []
    prompts = []
    for index, phase in enumerate(PHASES):
        frame_id = f"walk_right_{index:02d}"
        prompt = f"{PROMPT_PREFIX}, {phase}"
        graph = build_graph(
            f"vertical_city/candidates/koharu_rikka_office_f_walk_{index:02d}",
            prompt,
            SEED + index * 1009,
            512,
            512,
            settings,
        )
        graph["6"]["inputs"]["text"] = NEGATIVE
        prompt_id = post(HOST, graph)
        history = wait_for_job(prompt_id)
        alpha_images = history.get("outputs", {}).get("16", {}).get("images", [])
        if len(alpha_images) != 1:
            raise RuntimeError(f"{frame_id}: expected one alpha output, found {len(alpha_images)}")
        output_path = OUTPUT / f"{frame_id}.png"
        copy_alpha_output(HOST, alpha_images[0], output_path)
        checks = fit_to_sprite(output_path)
        frames.append(
            {
                "id": frame_id,
                "file": output_path.name,
                "seed": SEED + index * 1009,
                "prompt": prompt,
                "sha256": hashlib.sha256(output_path.read_bytes()).hexdigest(),
                "promptId": prompt_id,
                "comfyAlphaOutput": alpha_images[0],
                "anchors": {"footlineY": FOOTLINE_Y, "centerX": 48},
                "alphaBoundsCheck": checks,
            }
        )
        prompts.append(prompt)
        print(f"PASS {frame_id} {checks['fittedSubjectSizePx']} prompt={prompt_id}", flush=True)

    sheet = Image.new("RGBA", (FRAME_SIZE[0] * len(frames), FRAME_SIZE[1]), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        with Image.open(OUTPUT / frame["file"]) as image:
            sheet.alpha_composite(image.convert("RGBA"), (index * FRAME_SIZE[0], 0))
    sheet_path = OUTPUT / "walk_right_sheet_8f.png"
    sheet.save(sheet_path, format="PNG", optimize=True)

    manifest = {
        "schemaVersion": 1,
        "id": "koharu_rikka_office_f_walk_candidate",
        "purpose": "prototype character walk candidate only; not a runtime or license-cleared asset",
        "sourceWorkflow": "assets/characters/koharu_rikka/reference_workflow.json",
        "sourceWorkflowSha256": hashlib.sha256(REFERENCE_WORKFLOW.read_bytes()).hexdigest(),
        "generationTool": "ComfyUI local API",
        "generationSettings": settings,
        "referencePositivePrompt": reference_positive,
        "promptPrefix": PROMPT_PREFIX,
        "negativePrompt": NEGATIVE,
        "seed": SEED,
        "frameSizePx": list(FRAME_SIZE),
        "frames": 8,
        "fps": 10,
        "loop": True,
        "direction": "right",
        "anchor": {"x": 48, "y": FOOTLINE_Y},
        "spriteSheet": {
            "file": sheet_path.name,
            "sizePx": list(sheet.size),
            "frameWidth": FRAME_SIZE[0],
            "frameHeight": FRAME_SIZE[1],
            "frames": 8,
            "sha256": hashlib.sha256(sheet_path.read_bytes()).hexdigest(),
        },
        "framesManifest": frames,
        "rights": "prototype_only; character and LoRA licensing/distribution clearance unresolved",
        "review": "generated frames share one prompt seed but need visual consistency, 0px footline, silhouette, orientation, and loop-cycle approval; no animation approval claimed",
    }
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS sheet {sheet_path.name} {sheet.width}x{sheet.height}", flush=True)


if __name__ == "__main__":
    main()

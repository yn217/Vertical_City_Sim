"""Generate koharu_rikka standing sprites (6 expressions) and event CGs through the local ComfyUI API.

Model, LoRA and sampler settings come from assets/characters/koharu_rikka/reference_workflow.json
(Anima Base + Koharu character LoRA + anima-style LoRA), shared with tools/generate_koharu_assets.py.

Standing sprites follow CHARACTER_ANIMATION_SPEC "管理アシスタント": 1024x1536 transparent PNG, six
expressions (normal/smile/joy/confused/warning/achievement), the same seed and pose prompt so head
and waist stay aligned, bottom-center foot anchor.
Event CGs follow ASSET_SPEC / EVENT_AUDIO_PRESENTATION_SPEC: 1920x1080, no UI or text. Sampled at
1344x768 then latent-upscaled to 1920x1088 with a 0.45 denoise second pass, center-cropped to 1080.

Usage: python -I tools/generate_koharu_standing_cg.py [--only standing|cg|<key> ...] [--host URL]
Outputs are prototype candidates: character design, outfit and art style still need approval.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image  # noqa: E402

import generate_koharu_assets as base  # noqa: E402

VERSION = "v003"
REPO_ROOT = Path(__file__).resolve().parents[1]
CHAR_DIR = REPO_ROOT / "assets" / "characters" / "koharu_rikka"
CG_DIR = REPO_ROOT / "assets" / "events" / "cg"

STANDING_SEED = 75201
STANDING_POSE = (
    "full body standing, centered figure occupying about eighty-eight percent of the canvas height, "
    "entire hairstyle and both hair buns fully inside the frame, clear space above the hair, "
    "entire shoes visible, feet together on a fixed bottom-center baseline, no cropping at head or shoes, "
    "body facing viewer with a slight three-quarter turn, standing straight, same pose, same head position, "
    "same waist position, navy knee-length pencil skirt, dark tights, simple black low heel shoes"
)
# key: (spec expression, prompt tokens incl. hand action)
STANDING = {
    "standing_normal": ("通常", "calm neutral expression, small polite smile, holding a slim tablet at waist with both hands"),
    "standing_smile": ("笑顔", "smile, blush, narrowed eyes, gentle happy eyes, holding a slim tablet at waist with both hands"),
    "standing_joy": ("喜び", ":d, open mouth, wide open-mouth smile, sparkling eyes, blush, one hand raised in a small happy fist, tablet held in other hand"),
    "standing_confused": ("困惑", "confused, sweatdrop, raised eyebrows, wavy mouth, troubled, head tilt, one finger touching cheek, tablet held in other hand"),
    "standing_warning": ("警告", "serious, frown, v-shaped eyebrows, sharp eyes, closed mouth, stern expression, index finger raised, tablet held in other hand"),
    "standing_achievement": ("達成", "^_^, closed eyes, grin, teeth, blush, very happy, proud, thumbs up, tablet held in other hand"),
}
# Second pose set (CHARACTER_ANIMATION_SPEC: 正面/軽い斜め): straight front view, same six expressions.
STANDING_FRONT_SEED = 75221
STANDING_FRONT_POSE = STANDING_POSE.replace(
    "body facing viewer with a slight three-quarter turn", "front view, body and face facing viewer directly, symmetrical upright stance")
STANDING_FRONT = {key.replace("standing_", "standing_front_"): value for key, value in STANDING.items()}
STANDING_STYLE = "plain white background, clean lineart, soft cel shading, visual novel character standing sprite"

CG_FRAMING = "wide shot, full body, scenery, from a distance"
CG_CHARACTER_LORA_STRENGTH = 0.65
CG_STYLE = (
    "character small in frame, standing off-center, "
    "entire head and both hair buns inside the frame, large empty space above the head, "
    "visual novel event CG, wide cinematic 16:9 composition, detailed anime background, clean lineart, "
    "soft cel shading, vivid but balanced colors, no text, no letters, no signage text"
)
CG_NEGATIVE_EXTRA = ", close-up, portrait, upper body, face focus, cropped head, head out of frame, text, letters, logo, signboard text, speech bubble, user interface, frame border, multiple copies of the same girl"
# key: (event id from EVENT_AUDIO_PRESENTATION_SPEC, seed, scene prompt)
CG = {
    "cg_rank_up": ("rank_up", 75301,
        "koharu_rikka cheering in a bright modern high-rise lobby, colorful confetti falling, both arms raised in celebration, "
        "happy open smile, polished floor, tall glass windows with city skyline, small crowd of office workers clapping in the background"),
    "cg_grand_opening": ("grand_opening", 75302,
        "koharu_rikka at a hotel grand opening ceremony, holding large scissors in front of a red ribbon across the elegant hotel entrance, "
        "flower stands, warm golden lighting, guests applauding, cheerful smile"),
    "cg_mall_opening": ("mall_opening", 75303,
        "koharu_rikka welcoming shoppers in a lively multi-level shopping floor inside a tower, many small shops and cafes, "
        "shoppers with bags, bright daylight from skylights, gesturing with open hand toward the shops, bright smile"),
    "cg_winter_sale": ("winter_sale", 75304,
        "koharu_rikka in a winter-decorated shopping floor, large decorated christmas tree with lights, snow visible outside windows, "
        "warm lights, wearing a red scarf over the uniform, holding shopping bags, gentle smile"),
    "cg_fireworks": ("fireworks", 75305,
        "aerial fireworks, many large colorful fireworks filling the night sky, koharu_rikka on a night observation deck at the top of a skyscraper, "
        "looking up at the fireworks in wonder, city lights below, hands on the glass railing, fireworks light reflecting on her face"),
    "cg_media_feature": ("media_feature", 75306,
        "koharu_rikka being interviewed by a reporter holding a microphone, a camera operator with a tv camera, in a stylish tower lobby, "
        "slightly nervous but proud smile, studio lights, faces of reporter and camera operator partly turned away"),
    "cg_master_complete": ("master_complete", 75307,
        "koharu_rikka standing on a plaza looking up at a completed magnificent tall skyscraper at sunset, seen from behind three-quarter view "
        "turning back toward viewer with a moved happy smile, dramatic orange and purple sky, the tower glowing with lit windows"),
    "cg_first_tenant": ("first_tenant", 75308,
        "koharu_rikka handing a key to a smiling new tenant couple in a bright new apartment hallway inside a tower, cardboard moving boxes, "
        "morning sunlight, warm welcoming smile"),
    "cg_first_profit": ("first_profit", 75309,
        "koharu_rikka in a small management office at evening, holding a tablet showing a rising green line graph with no numbers, "
        "happy surprised smile, desk with documents and a cup of coffee, city lights through the window"),
    "cg_business_expo": ("business_expo", 75310,
        "koharu_rikka guiding business visitors in suits through a large conference hall with exhibition booths inside a tower, "
        "bright stage lighting, blank display screens, polite professional smile, gesturing toward the hall"),
    "cg_summer_sale": ("summer_sale", 75311,
        "koharu_rikka in a summer-decorated shopping floor, hanging paper fans and sunflower decorations, blue sky through skylights, "
        "holding a paper fan and an ice cream, cheerful smile, shoppers in summer clothes"),
    "cg_blackout": ("blackout", 75312,
        "koharu_rikka in a dark office tower corridor during a power outage, holding a flashlight, green emergency lights, "
        "dim blue moonlight from windows, calm but serious expression, guiding people"),
    "cg_typhoon": ("typhoon", 75313,
        "koharu_rikka standing inside a tower lobby looking out through tall glass windows at a typhoon, heavy rain streaks, "
        "trees bending in strong wind, dark gray clouds, worried but determined expression, tablet in hand"),
    "cg_elevator_congestion": ("elevator_congestion", 75314,
        "koharu_rikka in a crowded elevator hall during morning rush, long queue of office workers in front of elevator doors, "
        "directing people with one raised hand, troubled sweatdrop smile"),
    "cg_equipment_fault": ("equipment_fault", 75315,
        "koharu_rikka with a maintenance worker in overalls inspecting an open elevator machine room, warning lamp glowing orange, "
        "tools and panels, concerned serious expression, holding tablet"),
    # EVENT_CG_PRODUCTION_SPEC first batch: the two not generated before (scene text from data/spec/event_cg_production_v08.json).
    "cg_traffic_recovered": ("traffic_recovered", 75336,
        "koharu_rikka in the same crowded-style elevator hall in daylight, now a short orderly queue and passengers boarding smoothly, "
        "character small in frame at left, whole body visible, lowering the tablet with a relieved open smile and a small celebratory fist, calm bright atmosphere"),
    "cg_seasonal_market": ("seasonal_market", 75317,
        "koharu_rikka three-quarter knee-up shot in a small indoor shopping arcade with colorful neutral seasonal decorations, "
        "examining a blank advertising mockup on a clipboard, thoughtful excited smile, shop windows and shoppers in background, no specific holiday"),
}


STANDING_VARIANT_DENOISE = 0.62


def standing_graph(key: str, expression: str, settings: dict, pose: str = STANDING_POSE, seed: int = STANDING_SEED) -> dict:
    """Every expression of a pose set starts from the same base standing latent so proportions, head and
    waist match; non-normal expressions re-sample it at STANDING_VARIANT_DENOISE with their expression prompt."""
    normal = STANDING["standing_normal"][1]
    base_positive = ", ".join([base.CHARACTER, base.OUTFIT, pose, normal, STANDING_STYLE])
    positive = ", ".join([base.CHARACTER, expression, base.OUTFIT, pose, STANDING_STYLE])
    graph = base.build_graph(f"vertical_city/characters/koharu_rikka_{key}_{VERSION}", base_positive, seed, 1024, 1536, settings)
    if not key.endswith("_normal"):
        graph["19"] = {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": positive}}
        graph["20"] = {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["19", 0], "negative": ["6", 0], "latent_image": ["8", 0], "seed": seed + 1, "steps": settings["steps"], "cfg": settings["cfg"], "sampler_name": settings["sampler"], "scheduler": settings["scheduler"], "denoise": STANDING_VARIANT_DENOISE}}
        graph["10"]["inputs"]["samples"] = ["20", 0]
    return graph, positive


def cg_graph(key: str, seed: int, scene: str, settings: dict) -> dict:
    # Framing tags go right after the count tag: Anima weights early tags most, and the character LoRA
    # (trained mostly on portraits) pulls toward close-ups unless its strength is lowered for scenes.
    character = base.CHARACTER.replace("1girl, solo, ", "1girl, " + CG_FRAMING + ", ")
    positive = ", ".join([character, base.OUTFIT, scene, CG_STYLE])
    cg_settings = {**settings, "characterLoraStrength": CG_CHARACTER_LORA_STRENGTH}
    graph = base.build_graph(f"vertical_city/events/koharu_rikka_{key}_{VERSION}", positive, seed, 1344, 768, cg_settings)
    graph["6"]["inputs"]["text"] = base.NEGATIVE.replace(", detailed background", "") + CG_NEGATIVE_EXTRA
    # Hires second pass, then save only the raw image (no background removal for CG).
    for node in ("12", "13", "14", "15", "16"):
        graph.pop(node)
    graph["17"] = {"class_type": "LatentUpscale", "inputs": {"samples": ["8", 0], "upscale_method": "bislerp", "width": 1920, "height": 1088, "crop": "disabled"}}
    graph["18"] = {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["17", 0], "seed": seed, "steps": settings["steps"], "cfg": settings["cfg"], "sampler_name": settings["sampler"], "scheduler": settings["scheduler"], "denoise": 0.45}}
    graph["10"]["inputs"]["samples"] = ["18", 0]
    graph["11"]["inputs"]["filename_prefix"] = f"vertical_city/events/koharu_rikka_{key}_{VERSION}"
    return graph, positive


def download(host: str, image: dict, path: Path) -> None:
    base.copy_alpha_output(host, image, path)


def crop_cg(path: Path) -> None:
    with Image.open(path) as source:
        image = source.convert("RGB")
    if image.size != (1920, 1080):
        top = (image.height - 1080) // 2
        image = image.resize((1920, round(image.height * 1920 / image.width)), Image.Resampling.LANCZOS) if image.width != 1920 else image
        top = (image.height - 1080) // 2
        image = image.crop((0, top, 1920, top + 1080))
    image.save(path, format="PNG", optimize=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="http://127.0.0.1:8189")
    parser.add_argument("--only", nargs="+", help="standing, cg, or individual keys")
    args = parser.parse_args()
    settings, _ = base.load_reference_settings(base.REFERENCE_WORKFLOW_PATH if base.REFERENCE_WORKFLOW_PATH.is_file() else CHAR_DIR / "reference_workflow.json")
    wanted = set(args.only or ["standing", "cg"])
    jobs = []
    for key, (label, expression) in STANDING.items():
        if wanted & {"standing", key}:
            graph, positive = standing_graph(key, expression, settings)
            jobs.append(("standing", key, label, STANDING_SEED, graph, positive))
    for key, (label, expression) in STANDING_FRONT.items():
        if wanted & {"standing_front", key}:
            graph, positive = standing_graph(key, expression, settings, STANDING_FRONT_POSE, STANDING_FRONT_SEED)
            jobs.append(("standing", key, label, STANDING_FRONT_SEED, graph, positive))
    for key, (event_id, seed, scene) in CG.items():
        if wanted & {"cg", key}:
            graph, positive = cg_graph(key, seed, scene, settings)
            jobs.append(("cg", key, event_id, seed, graph, positive))
    queued = [(job, base.post(args.host, job[4])) for job in jobs]
    results = {}
    for (kind, key, label, seed, _graph, positive), prompt_id in queued:
        outputs = base.wait(args.host, prompt_id).get("outputs", {})
        if kind == "standing":
            images = outputs.get("16", {}).get("images", [])
            path = CHAR_DIR / f"{key}.png"
        else:
            images = outputs.get("11", {}).get("images", [])
            path = CG_DIR / f"{key.removeprefix('cg_')}.png"
        if len(images) != 1:
            print(f"Unexpected ComfyUI outputs for {key}: {outputs}", file=sys.stderr)
            return 1
        download(args.host, images[0], path)
        if kind == "standing":
            base.fit_cutout(path, target_height_ratio=0.90, anchor="bottom")
        else:
            crop_cg(path)
        results[key] = {"kind": kind, "label": label, "seed": seed, "promptId": prompt_id, "output": images[0], "assetPath": path.relative_to(REPO_ROOT).as_posix(), "positivePrompt": positive}
        print(key, path.relative_to(REPO_ROOT).as_posix(), flush=True)
    log = REPO_ROOT / "assets" / "events" / f"koharu_generation_{VERSION}.json"
    previous = json.loads(log.read_text(encoding="utf-8")) if log.is_file() else {}
    previous.update(results)
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text(json.dumps({**previous}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

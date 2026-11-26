#!/usr/bin/env python3
"""Build a versioned review sheet for isolated Koharu sit-pose candidates."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
VERSIONS = [
    ("v1", ROOT / "character_sit_candidate_v1/koharu_sit_right_00.png", "Rejected: deep squat"),
    ("v2", ROOT / "character_sit_candidate_v2/koharu_sit_right_00.png", "Review candidate: upright chair pose"),
]
OUTPUT = ROOT / "character_sit_candidate_v2/sit_pose_versions_review.png"
MANIFEST = ROOT / "character_sit_candidate_v2/sit_pose_review_manifest.json"
SCALE = 4
PANEL_SIZE = (420, 460)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    gap = 24
    sheet = Image.new("RGB", (gap + PANEL_SIZE[0] * 2 + gap, PANEL_SIZE[1] + gap * 2), "#f2efe8")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    rows = []
    for index, (version, path, finding) in enumerate(VERSIONS):
        if not path.is_file():
            raise FileNotFoundError(path)
        with Image.open(path) as opened:
            sprite = opened.convert("RGBA")
        if sprite.size != (96, 96):
            raise ValueError(f"unexpected sprite size {path}: {sprite.size}")
        x0, y0 = gap + index * (PANEL_SIZE[0] + gap), gap
        panel = Image.new("RGB", PANEL_SIZE, "#fffdf8")
        panel_draw = ImageDraw.Draw(panel)
        for y in range(36, 36 + 96 * SCALE, 24):
            for x in range(16, 16 + 96 * SCALE, 24):
                if ((x - 16) // 24 + (y - 36) // 24) % 2:
                    panel_draw.rectangle((x, y, x + 23, y + 23), fill="#e5e2dc")
        preview = sprite.resize((96 * SCALE, 96 * SCALE), Image.Resampling.NEAREST)
        panel.paste(preview, (16, 36), preview)
        floor_y = 36 + 88 * SCALE
        panel_draw.line((8, floor_y, PANEL_SIZE[0] - 8, floor_y), fill="#bc5448", width=2)
        panel_draw.text((16, 12), f"{version} / {finding}", fill="#24353b", font=font)
        panel_draw.text((16, PANEL_SIZE[1] - 22), "96x96 sprite | footline y=88 | transparent background", fill="#526a79", font=font)
        sheet.paste(panel, (x0, y0))
        rows.append({"version": version, "file": path.relative_to(ROOT).as_posix(), "sha256": sha256(path), "sizePx": list(sprite.size), "finding": finding})
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUTPUT, optimize=True)
    manifest = {
        "schemaVersion": 1,
        "purpose": "review-only comparison of two ComfyUI seated pose attempts",
        "status": "candidate_review_only",
        "generationTool": "ComfyUI local API via generate_koharu_seated_candidate.py",
        "scale": SCALE,
        "sheet": {"file": OUTPUT.name, "sizePx": list(sheet.size), "sha256": sha256(OUTPUT)},
        "versions": rows,
        "decision": "v1 is rejected as a seated pose because it reads as a deep squat; v2 is a single-frame candidate, not an accepted sit/rest loop.",
        "limitations": [
            "No chair, desk, or furniture occlusion is included.",
            "No 4-frame sit/rest loop or runtime state binding is implemented.",
            "Koharu character and exact LoRA rights remain uncleared for distribution.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"sheet": str(OUTPUT), "manifest": str(MANIFEST), "sha256": sha256(OUTPUT)}, ensure_ascii=False))


if __name__ == "__main__":
    main()

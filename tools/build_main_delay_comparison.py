from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
NORMAL = ROOT / "mockups/screenshots/02_main_normal_1280x720.png"
DELAYED = ROOT / "mockups/screenshots/02_main_overload_1280x720.png"
OUTPUT = ROOT / "mockups/screenshots/main_lag_state_1280x720.png"
MANIFEST = ROOT / "mockups/screenshots/main_lag_state_manifest.json"
TARGET_SIZE = (1280, 720)
LABEL_HEIGHT = 40


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    normal = Image.open(NORMAL).convert("RGB")
    delayed = Image.open(DELAYED).convert("RGB")
    if normal.size != TARGET_SIZE or delayed.size != TARGET_SIZE:
        raise ValueError(f"both screenshots must be {TARGET_SIZE}: {normal.size}, {delayed.size}")

    canvas = Image.new("RGB", (TARGET_SIZE[0] * 2, TARGET_SIZE[1] + LABEL_HEIGHT), "#101c2b")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()
    draw.text((16, 12), "NORMAL (same paused world)", fill="#ffffff", font=font)
    draw.text((TARGET_SIZE[0] + 16, 12), "RETAINED BACKLOG (24 game seconds)", fill="#ffffff", font=font)
    canvas.paste(normal, (0, LABEL_HEIGHT))
    canvas.paste(delayed, (TARGET_SIZE[0], LABEL_HEIGHT))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUTPUT, format="PNG", optimize=True)

    manifest = {
        "purpose": "Matched UI evidence for the VC-02 simulation-lag warning; not full acceptance",
        "captureConditions": {
            "resolutionPx": list(TARGET_SIZE),
            "seed": 314159,
            "scenario": "freeplay_normal",
            "state": "same paused world, clock, camera, and UI; only retained game-time accumulator differs",
            "backlogGeneration": "8x speed, 1.3 real seconds, 600 fixed steps processed, 24 game seconds retained, then paused",
        },
        "normal": {"path": NORMAL.relative_to(ROOT).as_posix(), "sizePx": list(normal.size), "sha256": sha256(NORMAL)},
        "delayed": {"path": DELAYED.relative_to(ROOT).as_posix(), "sizePx": list(delayed.size), "sha256": sha256(DELAYED)},
        "comparison": {"path": OUTPUT.relative_to(ROOT).as_posix(), "sizePx": list(canvas.size), "sha256": sha256(OUTPUT)},
        "expectedDifference": "The delayed state displays the localized warning and pending game-seconds count; no world or camera state changes.",
        "limitations": [
            "The backlog is paused after a real frame-overrun path so both captures can use an identical simulation state.",
            "This verifies the warning's display only; it does not measure rendered FPS or full UI acceptance.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUTPUT.relative_to(ROOT)} ({canvas.width}x{canvas.height})")
    print(f"Wrote {MANIFEST.relative_to(ROOT)}")


if __name__ == "__main__":
    main()

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / "mockups/screenshots/01_title_runtime_1280x720.png"
REFERENCE = ROOT / "mockups/v0.1/01_title.png"
OUTPUT = ROOT / "mockups/screenshots/title_mockup_vs_runtime_1280x720.png"
MANIFEST = ROOT / "mockups/screenshots/title_comparison_manifest.json"
TARGET_SIZE = (1280, 720)
LABEL_HEIGHT = 40


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    runtime = Image.open(RUNTIME).convert("RGB")
    reference = Image.open(REFERENCE).convert("RGB")
    if runtime.size != TARGET_SIZE:
        raise ValueError(f"runtime screenshot must be {TARGET_SIZE}, got {runtime.size}")

    resized_reference = reference.resize(TARGET_SIZE, Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (TARGET_SIZE[0] * 2, TARGET_SIZE[1] + LABEL_HEIGHT), "#101c2b")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.load_default()
    draw.text((16, 12), "RUNTIME (1280x720)", fill="#ffffff", font=font)
    draw.text((TARGET_SIZE[0] + 16, 12), "MOCKUP (resized from 1672x941)", fill="#ffffff", font=font)
    canvas.paste(runtime, (0, LABEL_HEIGHT))
    canvas.paste(resized_reference, (TARGET_SIZE[0], LABEL_HEIGHT))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUTPUT, format="PNG", optimize=True)

    manifest = {
        "purpose": "Title screen visual comparison; evidence only, not acceptance",
        "runtime_image": {
            "path": RUNTIME.relative_to(ROOT).as_posix(),
            "size": list(runtime.size),
            "sha256": sha256(RUNTIME),
        },
        "reference_mockup": {
            "path": REFERENCE.relative_to(ROOT).as_posix(),
            "size": list(reference.size),
            "sha256": sha256(REFERENCE),
            "resize": "LANCZOS to 1280x720; source aspect ratio 1.777896, target 1.777778",
        },
        "comparison_image": {
            "path": OUTPUT.relative_to(ROOT).as_posix(),
            "size": list(canvas.size),
            "sha256": sha256(OUTPUT),
        },
        "observations": [
            {
                "area": "background and composition",
                "classification": "implementation gap against UI_DESIGN_SYSTEM.md",
                "detail": "The runtime uses a plain navy background with a portrait and right-side menu; the mockup shows a full-bleed building scene with logo and vertical menu on the left.",
            },
            {
                "area": "menu entries",
                "classification": "implementation gap against UI_DESIGN_SYSTEM.md",
                "detail": "The runtime shows New Game, Continue, Settings, and Exit. Load, Game Guide, and Credits are absent from the title menu.",
            },
            {
                "area": "continue availability",
                "classification": "spec-conforming behavior observed",
                "detail": "Continue is disabled when no valid save exists, as required by the UI design system.",
            },
        ],
        "limitations": [
            "The reference is resized for display; no crop or image content edits were applied.",
            "This title-only comparison does not verify button behavior, other screens, localization layout, or runtime acceptance.",
            "The mockup is a concept candidate; implementation requirements come from docs/UI_DESIGN_SYSTEM.md.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUTPUT.relative_to(ROOT)} ({canvas.width}x{canvas.height})")
    print(f"Wrote {MANIFEST.relative_to(ROOT)}")


if __name__ == "__main__":
    main()

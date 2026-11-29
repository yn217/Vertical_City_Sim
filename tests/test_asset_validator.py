"""ART-02: the facility asset validator rejects manifests whose size or entrances disagree with the catalog.

Run: python -I tests/test_asset_validator.py
Builds throwaway project roots in a temp directory; never touches the real assets.
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
VALIDATOR = REPO / "tools" / "validate_facility_assets.py"
CELL_PX = 128
FLOOR_PX = 160


def make_root(tmp: Path, mutate) -> Path:
    root = tmp / f"root_{mutate.__name__}"
    (root / "data" / "facilities").mkdir(parents=True)
    shutil.copy(REPO / "data" / "facilities" / "cafe.json", root / "data" / "facilities" / "cafe.json")
    definition = json.loads((REPO / "data" / "facilities" / "cafe.json").read_text(encoding="utf-8"))
    width = int(definition["widthCells"]) * CELL_PX
    height = int(definition["heightFloors"]) * FLOOR_PX
    asset_dir = root / "assets" / "facilities" / "cafe"
    asset_dir.mkdir(parents=True)
    for layer in ("bg", "fg", "night"):
        # The validator requires transparent pixels in the foreground layer (occluders over people), so a valid
        # fixture's fg is see-through; bg and night stay opaque.
        fill = (40, 60, 80, 0) if layer == "fg" else (40, 60, 80, 255)
        Image.new("RGBA", (width, height), fill).save(asset_dir / f"{layer}.png")
    manifest = {
        "id": "cafe",
        "widthCells": definition["widthCells"],
        "heightFloors": definition["heightFloors"],
        "pixelWidth": width,
        "pixelHeight": height,
        "floorAnchors": [FLOOR_PX - 16 + FLOOR_PX * i for i in range(int(definition["heightFloors"]))],
        "entrances": [
            {"x": float(e["xOffsetCells"]) * CELL_PX, "floorIndex": int(e["floorOffset"])}
            for e in definition["entrances"]
        ],
        "layers": {"bg": "bg.png", "fg": "fg.png", "night": "night.png"},
        "source": "test fixture",
        "license": "test fixture",
        "version": 1,
    }
    mutate(manifest)
    (asset_dir / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
    return root


def run(root: Path) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, "-I", str(VALIDATOR), "--root", str(root)],
        capture_output=True, text=True, encoding="utf-8",
    )


def unchanged(manifest: dict) -> None:
    pass


def wrong_size(manifest: dict) -> None:
    manifest["pixelWidth"] = int(manifest["pixelWidth"]) + CELL_PX


def wrong_entrance(manifest: dict) -> None:
    manifest["entrances"][0]["x"] = float(manifest["entrances"][0]["x"]) + CELL_PX


def main() -> int:
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp_name:
        tmp = Path(tmp_name)
        baseline = run(make_root(tmp, unchanged))
        if baseline.returncode != 0:
            failures.append(f"valid manifest rejected: {baseline.stdout}{baseline.stderr}")
        size = run(make_root(tmp, wrong_size))
        if size.returncode == 0 or "pixelWidth" not in size.stdout + size.stderr:
            failures.append(f"size mismatch accepted: rc={size.returncode} {size.stdout}{size.stderr}")
        entrance = run(make_root(tmp, wrong_entrance))
        if entrance.returncode == 0 or "entrances" not in entrance.stdout + entrance.stderr:
            failures.append(f"entrance mismatch accepted: rc={entrance.returncode} {entrance.stdout}{entrance.stderr}")
    if failures:
        for failure in failures:
            print("FAIL ART-02", failure)
        return 1
    print("PASS ART-02 valid=accepted size/entrance mismatch=rejected")
    return 0


if __name__ == "__main__":
    sys.exit(main())

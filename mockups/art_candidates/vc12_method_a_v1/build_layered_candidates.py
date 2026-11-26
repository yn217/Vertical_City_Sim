#!/usr/bin/env python3
"""Split VC-12 candidate previews into reversible RGBA layers."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parent
OUT = ROOT / "layered_previews"
TARGETS = {
    "lobby": (512, 160),
    "office": (768, 160),
    "apartment": (640, 160),
    "convenience": (512, 160),
    "cafe": (640, 160),
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    rooms = []
    for facility_id, expected_size in TARGETS.items():
        base_path = ROOT / f"{facility_id}_method_a.png"
        night_path = ROOT / f"{facility_id}_night_candidate_v2_lit.png"
        with Image.open(base_path) as source:
            base = source.convert("RGB")
        with Image.open(night_path) as source:
            night_target = source.convert("RGB")
        if base.size != expected_size or night_target.size != expected_size:
            raise ValueError(
                f"{facility_id}: base/night size mismatch; expected {expected_size}, "
                f"got {base.size}/{night_target.size}"
            )

        base_rgba = base.convert("RGBA")
        empty_foreground = Image.new("RGBA", expected_size, (0, 0, 0, 0))
        overlay = Image.new("RGBA", expected_size, (0, 0, 0, 0))
        base_pixels = base.load()
        night_pixels = night_target.load()
        overlay_pixels = overlay.load()
        changed_pixels = 0
        for y in range(expected_size[1]):
            for x in range(expected_size[0]):
                target = night_pixels[x, y]
                if base_pixels[x, y] != target:
                    overlay_pixels[x, y] = (*target, 255)
                    changed_pixels += 1

        composed = Image.alpha_composite(base_rgba, overlay).convert("RGB")
        difference = sum(
            1
            for base_pixel, target_pixel in zip(composed.getdata(), night_target.getdata())
            if base_pixel != target_pixel
        )
        if difference != 0:
            raise ValueError(f"{facility_id}: layered reconstruction differs by {difference} pixels")

        facility_dir = OUT / facility_id
        facility_dir.mkdir(parents=True, exist_ok=True)
        paths = {
            "bg": facility_dir / "bg.png",
            "fg": facility_dir / "fg.png",
            "night": facility_dir / "night.png",
            "nightComposite": facility_dir / "night_composite.png",
        }
        base_rgba.save(paths["bg"], format="PNG", optimize=True)
        empty_foreground.save(paths["fg"], format="PNG", optimize=True)
        overlay.save(paths["night"], format="PNG", optimize=True)
        composed.save(paths["nightComposite"], format="PNG", optimize=True)
        with Image.open(paths["bg"]) as saved_bg, Image.open(paths["fg"]) as saved_fg, Image.open(paths["night"]) as saved_night, Image.open(night_path) as saved_target:
            saved_bg_rgba = saved_bg.convert("RGBA")
            saved_fg_rgba = saved_fg.convert("RGBA")
            saved_night_rgba = saved_night.convert("RGBA")
            saved_target_rgb = saved_target.convert("RGB")
            saved_night_alpha = saved_night_rgba.getchannel("A")
            saved_night_opaque = saved_night_alpha.getextrema() == (255, 255)
            reconstructed = Image.alpha_composite(saved_bg_rgba, saved_night_rgba).convert("RGB")
            readback_mismatches = sum(
                1
                for actual, expected in zip(reconstructed.getdata(), saved_target_rgb.getdata())
                if actual != expected
            )
            if saved_fg_rgba.getchannel("A").getextrema() != (0, 0):
                raise ValueError(f"{facility_id}: saved fg is not fully transparent")
            if saved_night_opaque != (changed_pixels == expected_size[0] * expected_size[1]):
                raise ValueError(f"{facility_id}: saved night opacity differs from the measured replacement pixels")
            if readback_mismatches != 0:
                raise ValueError(f"{facility_id}: saved layer reconstruction differs by {readback_mismatches} pixels")
        rooms.append(
            {
                "id": facility_id,
                "sizePx": {"width": expected_size[0], "height": expected_size[1]},
                "sources": {
                    "base": {"path": base_path.name, "sha256": sha256(base_path)},
                    "nightTarget": {"path": night_path.name, "sha256": sha256(night_path)},
                },
                "layers": {
                    layer: {
                        "path": path.relative_to(ROOT).as_posix(),
                        "sha256": sha256(path),
                    }
                    for layer, path in paths.items()
                },
                "checks": {
                    "bgFullyOpaque": base_rgba.getchannel("A").getextrema() == (255, 255),
                    "fgFullyTransparent": empty_foreground.getchannel("A").getextrema() == (0, 0),
                    "nightFullyOpaque": saved_night_opaque,
                    "nightTransparentPixelCount": expected_size[0] * expected_size[1] - changed_pixels,
                    "nightChangedPixelCount": changed_pixels,
                    "reconstructionPixelMismatchCount": readback_mismatches,
                    "reconstructionExact": readback_mismatches == 0,
                },
            }
        )
        base.close()
        night_target.close()
        base_rgba.close()
        empty_foreground.close()
        overlay.close()
        composed.close()

    manifest = {
        "schemaVersion": 1,
        "purpose": "VC-12 candidate layer assembly only; not runtime assets",
        "status": "candidate_review_only",
        "layerOrder": ["bg", "night", "person", "fg"],
        "foregroundPolicy": "Empty transparent fg is emitted because current furnitureZones are all marked bg; no foreground furniture placement is inferred.",
        "nightPolicy": "night is an opaque per-pixel replacement layer derived from the existing v2 lit candidate; all pixels differ in the current inputs, so it is a full-room replacement and not a semantic window-light mask.",
        "rightsStatus": "unreviewed; candidate images remain outside runtime asset directories",
        "allReconstructionsExact": all(room["checks"]["reconstructionExact"] for room in rooms),
        "facilities": rooms,
    }
    manifest_path = OUT / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        "layered candidates written: %d facilities; all reconstructions exact=%s -> %s"
        % (len(rooms), manifest["allReconstructionsExact"], manifest_path.relative_to(ROOT))
    )


if __name__ == "__main__":
    main()

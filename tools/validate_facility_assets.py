"""Validate facility asset manifests against catalog geometry and image files.

Usage: python tools/validate_facility_assets.py [--root PATH] [--require-all-catalog-assets]
Requires Pillow for PNG/WebP dimension, alpha-mode, and file-integrity checks.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

try:
    from PIL import Image
except ImportError:
    Image = None  # type: ignore[assignment,misc]

CELL_PX = 128
FLOOR_PX = 160
FLOOR_ANCHOR_FROM_BOTTOM = 16
REQUIRED_LAYERS = ("bg", "fg", "night")


def read_json(path: Path) -> Any:
    with path.open("r", encoding="utf-8") as file:
        return json.load(file)


def fail(errors: list[str], location: str, message: str) -> None:
    errors.append(f"{location}: {message}")


def validate_image(
    path: Path,
    expected_size: tuple[int, int],
    errors: list[str],
    location: str,
    require_transparent_pixels: bool = False,
) -> None:
    if Image is None:
        fail(errors, location, "Pillow is required; install it with `python -m pip install Pillow`")
        return
    try:
        with Image.open(path) as image:
            image.verify()
        with Image.open(path) as image:
            if image.format not in ("PNG", "WEBP"):
                fail(errors, location, f"unsupported image format {image.format!r}; expected PNG or WebP")
            if image.mode != "RGBA":
                fail(errors, location, f"image mode is {image.mode}; expected RGBA")
            if image.size != expected_size:
                fail(errors, location, f"image size is {image.size}; expected {expected_size}")
            if require_transparent_pixels and image.mode == "RGBA":
                alpha_min, _alpha_max = image.getchannel("A").getextrema()
                if alpha_min == 255:
                    fail(errors, location, "foreground layer has no transparent pixels")
    except Exception as error:  # Pillow uses format-specific exceptions.
        fail(errors, location, f"image cannot be decoded: {error}")


def validate_manifest(
    manifest_path: Path,
    manifest: dict[str, Any],
    expected_id: str,
    definition: dict[str, Any],
    errors: list[str],
) -> None:
    label = manifest_path.as_posix()
    required_fields = (
        "id", "widthCells", "heightFloors", "pixelWidth", "pixelHeight",
        "floorAnchors", "entrances", "layers", "source", "license", "version",
    )
    missing = [key for key in required_fields if key not in manifest]
    if missing:
        fail(errors, label, f"missing fields: {', '.join(missing)}")
        return

    width_cells = int(definition.get("widthCells", 0))
    height_floors = int(definition.get("heightFloors", 0))
    expected_width = width_cells * CELL_PX
    expected_height = height_floors * FLOOR_PX
    for key, expected in (
        ("id", expected_id),
        ("widthCells", width_cells),
        ("heightFloors", height_floors),
        ("pixelWidth", expected_width),
        ("pixelHeight", expected_height),
    ):
        if manifest.get(key) != expected:
            fail(errors, label, f"{key} is {manifest.get(key)!r}; expected {expected!r}")

    anchors = manifest.get("floorAnchors")
    expected_anchors = [FLOOR_PX - FLOOR_ANCHOR_FROM_BOTTOM + FLOOR_PX * i for i in range(height_floors)]
    if anchors != expected_anchors:
        fail(errors, label, f"floorAnchors is {anchors!r}; expected {expected_anchors!r}")

    actual_entrances = manifest.get("entrances")
    definitions_entrances = definition.get("entrances", [])
    if not isinstance(actual_entrances, list) or len(actual_entrances) != len(definitions_entrances):
        fail(errors, label, "entrance count does not match the facility definition")
    else:
        expected_entrances = [
            {
                "x": float(entrance.get("xOffsetCells", -1)) * CELL_PX,
                "floorIndex": int(entrance.get("floorOffset", -1)),
            }
            for entrance in definitions_entrances
        ]
        normalized = [
            {"x": entrance.get("x"), "floorIndex": entrance.get("floorIndex")}
            if isinstance(entrance, dict) else None
            for entrance in actual_entrances
        ]
        if normalized != expected_entrances:
            fail(errors, label, f"entrances are {normalized!r}; expected {expected_entrances!r}")

    for text_field in ("source", "license"):
        value = str(manifest.get(text_field, "")).strip()
        if not value or value.lower() in {"tbd", "todo", "unknown"}:
            fail(errors, label, f"{text_field} must be recorded; placeholder values block distribution")
    if not isinstance(manifest.get("version"), int) or int(manifest["version"]) < 1:
        fail(errors, label, "version must be a positive integer")

    layers = manifest.get("layers")
    if not isinstance(layers, dict):
        fail(errors, label, "layers must be an object")
        return
    for layer_name in REQUIRED_LAYERS:
        if not str(layers.get(layer_name, "")).strip():
            fail(errors, label, f"required layer {layer_name!r} is missing")
    asset_dir = manifest_path.parent.resolve()
    for layer_name, relative_path in layers.items():
        if not isinstance(relative_path, str) or not relative_path.strip():
            continue
        image_path = (manifest_path.parent / relative_path).resolve()
        try:
            image_path.relative_to(asset_dir)
        except ValueError:
            fail(errors, label, f"layer {layer_name!r} escapes its asset directory")
            continue
        if not image_path.is_file():
            fail(errors, label, f"layer {layer_name!r} file does not exist: {relative_path}")
            continue
        validate_image(
            image_path,
            (expected_width, expected_height),
            errors,
            f"{label} [{layer_name}]",
            require_transparent_pixels=(layer_name == "fg"),
        )


def validate_character_manifest(path: Path, manifest: dict[str, Any], errors: list[str]) -> None:
    label = path.as_posix()
    for field in ("id", "version", "alpha", "source", "license", "variants"):
        if field not in manifest:
            fail(errors, label, f"missing field {field!r}")
    if any(field not in manifest for field in ("id", "version", "alpha", "source", "license", "variants")):
        return
    if not str(manifest.get("id", "")).strip() or not str(manifest.get("version", "")).strip():
        fail(errors, label, "id and version must be non-empty")
    if manifest.get("alpha") is not True:
        fail(errors, label, "character cutout manifest must declare alpha=true")
    for text_field in ("source", "license"):
        value = str(manifest.get(text_field, "")).strip()
        if not value or value.lower() in {"tbd", "todo", "unknown"}:
            fail(errors, label, f"{text_field} must be recorded; placeholder values block distribution")
    variants = manifest.get("variants")
    if not isinstance(variants, list) or not variants:
        fail(errors, label, "variants must be a non-empty array")
        return
    filenames: set[str] = set()
    for variant in variants:
        if not isinstance(variant, dict):
            fail(errors, label, "each variant must be an object")
            continue
        filename = str(variant.get("file", "")).strip()
        if not filename or filename in filenames:
            fail(errors, label, f"variant file is missing or duplicated: {filename!r}")
            continue
        filenames.add(filename)
        if not variant.get("anchor"):
            fail(errors, label, f"variant {filename!r} has no anchor")
        if not isinstance(variant.get("pixelWidth"), int) or not isinstance(variant.get("pixelHeight"), int):
            fail(errors, label, f"variant {filename!r} must declare integer pixelWidth/pixelHeight")
            continue
        image_path = (path.parent / filename).resolve()
        try:
            image_path.relative_to(path.parent.resolve())
        except ValueError:
            fail(errors, label, f"variant {filename!r} escapes its character directory")
            continue
        if not image_path.is_file():
            fail(errors, label, f"variant file does not exist: {filename}")
            continue
        size = (int(variant["pixelWidth"]), int(variant["pixelHeight"]))
        validate_image(image_path, size, errors, f"{label} [{filename}]")
        if Image is None:
            continue
        try:
            with Image.open(image_path) as image:
                alpha = image.getchannel("A") if "A" in image.getbands() else None
                if alpha is None or alpha.getextrema()[0] != 0 or alpha.getextrema()[1] == 0:
                    fail(errors, f"{label} [{filename}]", "expected visible RGBA pixels with transparent pixels")
                    continue
                bounds = alpha.getbbox()
                if bounds is None:
                    fail(errors, f"{label} [{filename}]", "image contains no visible pixels")
                    continue
                anchor = str(variant.get("anchor", ""))
                center_x = (bounds[0] + bounds[2]) / 2.0
                if anchor in {"centered_shoulder_portrait", "feet_bottom_center"} and abs(center_x - size[0] / 2.0) > size[0] * 0.05:
                    fail(errors, f"{label} [{filename}]", f"{anchor} anchor is horizontally off-center")
                if anchor == "feet_bottom_center" and bounds[3] < size[1] - 2:
                    fail(errors, f"{label} [{filename}]", "feet_bottom_center anchor does not reach the image bottom")
        except Exception as error:  # Pillow uses format-specific exceptions.
            fail(errors, f"{label} [{filename}]", f"cannot inspect alpha/anchor: {error}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument(
        "--require-all-catalog-assets",
        action="store_true",
        help="fail when any facility definition has no assetId or matching manifest",
    )
    args = parser.parse_args()
    root = args.root.resolve()
    definitions_dir = root / "data" / "facilities"
    assets_root = root / "assets" / "facilities"
    characters_root = root / "assets" / "characters"
    errors: list[str] = []
    warnings: list[str] = []

    definition_paths = sorted(definitions_dir.glob("*.json"))
    if not definition_paths:
        print(f"No individual facility definitions found in {definitions_dir}", file=sys.stderr)
        return 2

    definitions_by_asset: dict[str, dict[str, Any]] = {}
    for definition_path in definition_paths:
        try:
            definition = read_json(definition_path)
        except (OSError, json.JSONDecodeError) as error:
            fail(errors, definition_path.as_posix(), f"cannot read facility definition: {error}")
            continue
        if not isinstance(definition, dict):
            fail(errors, definition_path.as_posix(), "facility definition must be an object")
            continue
        facility_id = str(definition.get("id", "")).strip()
        if facility_id != definition_path.stem:
            fail(errors, definition_path.as_posix(), "filename must match the facility id")
            continue
        asset_id = str(definition.get("assetId", "")).strip()
        if not asset_id:
            if args.require_all_catalog_assets:
                fail(errors, str(definition.get("id", "facility")), "assetId is not assigned")
            continue
        if asset_id in definitions_by_asset:
            fail(errors, definition_path.as_posix(), f"assetId {asset_id!r} is assigned more than once")
            continue
        definitions_by_asset[asset_id] = definition

    manifests_by_id: dict[str, tuple[Path, dict[str, Any]]] = {}
    manifest_paths = sorted(assets_root.rglob("manifest.json")) if assets_root.exists() else []
    for path in manifest_paths:
        try:
            manifest = read_json(path)
        except (OSError, json.JSONDecodeError) as error:
            fail(errors, path.as_posix(), f"cannot read manifest: {error}")
            continue
        if not isinstance(manifest, dict):
            fail(errors, path.as_posix(), "manifest root must be an object")
            continue
        asset_id = str(manifest.get("id", "")).strip()
        if not asset_id:
            fail(errors, path.as_posix(), "manifest id is required")
            continue
        if asset_id in manifests_by_id:
            fail(errors, path.as_posix(), f"duplicate manifest id {asset_id!r}")
            continue
        manifests_by_id[asset_id] = (path, manifest)
        definition = definitions_by_asset.get(asset_id)
        if definition is None:
            warnings.append(f"{path.as_posix()}: not referenced by a facility definition")
            continue
        validate_manifest(path, manifest, asset_id, definition, errors)

    for asset_id, definition in definitions_by_asset.items():
        if asset_id not in manifests_by_id:
            fail(errors, str(definition.get("id", asset_id)), f"manifest for assetId {asset_id!r} is missing")
    if not manifest_paths:
        warnings.append("No facility asset manifests found; facility artwork is not registered yet.")

    character_manifest_paths = sorted(characters_root.rglob("manifest.json")) if characters_root.exists() else []
    character_ids: set[str] = set()
    for path in character_manifest_paths:
        try:
            manifest = read_json(path)
        except (OSError, json.JSONDecodeError) as error:
            fail(errors, path.as_posix(), f"cannot read character manifest: {error}")
            continue
        if not isinstance(manifest, dict):
            fail(errors, path.as_posix(), "character manifest root must be an object")
            continue
        character_id = str(manifest.get("id", "")).strip()
        if character_id and character_id in character_ids:
            fail(errors, path.as_posix(), f"duplicate character id {character_id!r}")
        character_ids.add(character_id)
        validate_character_manifest(path, manifest, errors)

    for warning in warnings:
        print(f"WARNING: {warning}")
    for error in errors:
        print(f"ERROR: {error}", file=sys.stderr)
    if errors:
        print(f"Asset validation failed: {len(errors)} error(s), {len(warnings)} warning(s).", file=sys.stderr)
        return 1
    print(f"Asset validation passed: {len(manifests_by_id)} facility manifest(s), {len(character_manifest_paths)} character manifest(s), {len(warnings)} warning(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

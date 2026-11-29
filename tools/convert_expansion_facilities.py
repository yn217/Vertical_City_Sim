"""VC-15: convert the 70 expansion facility parameters (data/spec/expansion_facilities_v03.json, design data)
into runtime-format candidate definitions (data/facilities schema) plus a per-facility stage table.

The output data/spec/expansion_runtime_candidates_v15.json is still design data: the runtime loader only reads
data/facilities. A facility moves into data/facilities only in a later Issue, after its asset is approved.

Stages:
  runtime      already a runtime definition in data/facilities (kept as is; the converter only reports diffs)
  candidate    converted, passes the runtime validator and the common place/unlock/operate/remove test
  blocked      converted, but its placement rule is not implemented yet (excluded from the operation test)
  not_facility transport equipment (elevators, escalator): belongs to data/transport, VC-17

Usage: python -I tools/convert_expansion_facilities.py [--check]
  --check  exit 1 if the committed output differs from a fresh conversion (no write)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "data" / "spec" / "expansion_facilities_v03.json"
OUTPUT = ROOT / "data" / "spec" / "expansion_runtime_candidates_v15.json"
RUNTIME_DIR = ROOT / "data" / "facilities"

CATEGORY = {
    "オフィス": "office", "商業": "retail", "飲食": "food", "住宅": "residential", "ホテル": "hotel",
    "娯楽": "entertainment", "交通": "transport", "設備": "utility", "公共": "public",
}
ALL_DAYS = [0, 1, 2, 3, 4, 5, 6]
WEEKDAYS = [0, 1, 2, 3, 4]
# FACILITY_EXPANSION_SPEC "営業時間と行動テンプレート" (minutes of day; hotel rooms have no opening interval,
# like the runtime hotel_room definition).
PROFILE_HOURS = {
    "office": (480, 1140, WEEKDAYS), "home": (0, 1440, ALL_DAYS), "shop": (600, 1260, ALL_DAYS),
    "food": (660, 1320, ALL_DAYS), "day": (540, 1260, ALL_DAYS), "evening": (1020, 1440, ALL_DAYS),
    "luxury": (600, 1320, ALL_DAYS), "luxury_food": (660, 1320, ALL_DAYS), "hotel": None,
    "service": (0, 1440, ALL_DAYS), "transport": (0, 1440, ALL_DAYS), "event": (540, 1320, ALL_DAYS),
    "show": (600, 1380, ALL_DAYS), "parking": (0, 1440, ALL_DAYS),
}
# operation -> runtime lifecycleKind. parking uses "public" like the runtime parking definition (the runtime
# validator has no parking lifecycle); "transport" facilities that are rooms (deck, gate) become public.
LIFECYCLE = {"lease": "lease", "direct": "direct", "public": "public", "utility": "utility", "hotel": "hotel", "parking": "public", "transport": "public"}
# Placement rules from FACILITY_EXPANSION_SPEC "追加条件" that the runtime already implements.
PLACEMENT_FLAGS = {
    "roof_garden": {"roofOnly": True}, "solar": {"roofOnly": True},
    "parking": {"undergroundOnly": True, "arrivalPoint": "parking"},
    "subway_gate": {"undergroundOnly": True, "lotEdge": True, "arrivalPoint": "subway"},
}
# Placement rules not implemented yet: these stay "blocked" until the named Issue adds the rule.
BLOCKED = {
    "observatory": "placement rule 'top 20% of the building' is not implemented (FACILITY_EXPANSION_SPEC 追加条件)",
    "pedestrian_deck": "placement rule '2F-5F external boundary' and its own exit graph are not implemented (VC-17)",
}
# Dedicated behaviour that the common lifecycle does not cover (the facility still places/operates/removes).
BEHAVIOUR_ISSUE = {
    "hotel": "VC-16", "hotel_laundry": "VC-16", "public_bath": "VC-16", "banquet": "VC-16", "executive_lounge": "VC-16",
    "sky_lobby": "VC-17", "subway_gate": "VC-17", "parking": "VC-17",
    "loading_dock": "VC-19", "waste_room": "VC-19", "supermarket": "VC-19", "department_store": "VC-19",
    "hvac": "VC-20", "network_room": "VC-20", "maintenance": "VC-20", "fire_control": "VC-20", "battery": "VC-20",
    "research_lab": "VC-21",
}
# Lifts and the escalator span floors and move people: transport definitions, not facility rooms.
TRANSPORT_EQUIPMENT = {"elevator_highspeed", "elevator_express", "elevator_double_deck", "elevator_freight", "elevator_vip", "escalator"}
RESERVATION_PROFILES = {"event", "show"}  # reservation batches (event 10/14/18, show 10/13/16/19) come later


def parse_size(text: str) -> tuple[int, int] | None:
    w, _, h = text.partition("×")
    return (int(w), int(h)) if h.isdigit() else None


def convert(spec: dict) -> dict:
    size = parse_size(spec["size"])
    assert size is not None, spec["id"]
    operation = spec["operation"]
    lifecycle = LIFECYCLE[operation]
    price = int(spec["priceYen"])
    hours = PROFILE_HOURS[spec["demandProfile"]]
    doc = {
        "schemaVersion": 1,
        "id": spec["id"],
        "category": CATEGORY[spec["category"]],
        "lifecycleKind": lifecycle,
        "widthCells": size[0],
        "heightFloors": size[1],
        # Provisional: the spec fixes entrances only after each asset is checked (実装データ化・検査).
        "entrances": [{"xOffsetCells": 0.5, "floorOffset": 0}],
        "buildCostYen": int(spec["buildCostYen"]),
        "buildDurationMs": int(spec["buildDurationMinutes"]) * 60_000,
        "fixedCostYenPerDay": int(spec["fixedCostYenPerDay"]),
        "contractCapacity": int(spec["contractCapacity"]),
        "visitorCapacity": int(spec["visitorCapacity"]),
        "openingIntervals": [] if hours is None else [{"startMinute": hours[0], "endMinute": hours[1], "weekdays": list(hours[2])}],
        "baseRentYenPerDay": price if lifecycle == "lease" else 0,
        "ticketPriceYen": price if lifecycle != "lease" else 0,
        "serviceDurationMs": int(spec["serviceDurationMinutes"]) * 60_000,
        "variableCostRate": spec["variableCostRate"],
        "powerKw": spec["powerKw"],
        "waterUnitsPerDay": spec["waterUnitsPerDay"],
        "noiseEmission": int(spec["noiseEmission"]),
        "noiseTolerance": int(spec["noiseTolerance"]),
        "unlockRank": int(spec["unlockRank"]),
        "assetId": spec["id"],
        "demandProfile": spec["demandProfile"],
    }
    doc.update(PLACEMENT_FLAGS.get(spec["id"], {}))
    return doc


COMPARED = ["category", "lifecycleKind", "widthCells", "heightFloors", "buildCostYen", "buildDurationMs", "fixedCostYenPerDay",
            "contractCapacity", "visitorCapacity", "baseRentYenPerDay", "ticketPriceYen", "serviceDurationMs", "variableCostRate",
            "powerKw", "waterUnitsPerDay", "noiseEmission", "noiseTolerance", "unlockRank", "assetId", "demandProfile"]


def build() -> dict:
    source = json.loads(SOURCE.read_text(encoding="utf-8"))
    specs = source["facilities"]
    ids = [s["id"] for s in specs]
    assert len(ids) == len(set(ids)) == int(source["facilityCount"]) == 70, "70 unique expansion ids expected"
    runtime = {p.stem: json.loads(p.read_text(encoding="utf-8")) for p in sorted(RUNTIME_DIR.glob("*.json"))}
    facilities, stages = [], {}
    for spec in specs:
        fid = spec["id"]
        entry: dict = {"nameJa": spec["nameJa"]}
        if parse_size(spec["size"]) is None or fid in TRANSPORT_EQUIPMENT:
            entry.update(stage="not_facility", reason="transport equipment (lift / escalator): data/transport (VC-17)")
            stages[fid] = entry
            continue
        doc = convert(spec)
        if fid in runtime:
            diffs = {k: [runtime[fid].get(k), doc[k]] for k in COMPARED if runtime[fid].get(k) != doc[k]}
            # Opening hours of runtime definitions are tuned per shop and win over the profile default.
            entry.update(stage="runtime", specDiffs=diffs)
        else:
            facilities.append(doc)
            entry["stage"] = "blocked" if fid in BLOCKED else "candidate"
            if fid in BLOCKED:
                entry["reason"] = BLOCKED[fid]
            entry["entranceProvisional"] = True
        issue = BEHAVIOUR_ISSUE.get(fid) or BEHAVIOUR_ISSUE.get(spec["operation"] if spec["operation"] == "hotel" else "")
        notes = []
        if issue:
            notes.append(f"dedicated behaviour: {issue}")
        if spec["demandProfile"] in RESERVATION_PROFILES:
            notes.append("reservation batch start times not implemented; operates as walk-in for now")
        if notes:
            entry["behaviour"] = notes
        stages[fid] = entry
    return {
        "schemaVersion": 1,
        "status": "vc15_candidates_not_loaded_by_runtime",
        "source": "data/spec/expansion_facilities_v03.json",
        "generator": "tools/convert_expansion_facilities.py",
        "note": "Runtime-format candidates. Values come unchanged from the v0.3 spec (provisional before playtests); "
                "entrances are provisional until each asset is verified. Not part of data/facilities.",
        "counts": {s: sum(1 for e in stages.values() if e["stage"] == s) for s in ("runtime", "candidate", "blocked", "not_facility")},
        "stages": stages,
        "facilities": facilities,
    }


def main() -> int:
    text = json.dumps(build(), ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        same = OUTPUT.exists() and OUTPUT.read_text(encoding="utf-8") == text
        print("expansion candidates up to date" if same else "expansion candidates OUT OF DATE: run tools/convert_expansion_facilities.py")
        return 0 if same else 1
    OUTPUT.write_text(text, encoding="utf-8", newline="\n")
    doc = json.loads(text)
    print(OUTPUT.relative_to(ROOT), doc["counts"])
    return 0


if __name__ == "__main__":
    sys.exit(main())

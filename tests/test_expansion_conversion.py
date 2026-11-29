"""VC-15: the committed expansion candidates match a fresh conversion, and spot-check the unit conversion.

Run: python -I tests/test_expansion_conversion.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import convert_expansion_facilities as conv  # noqa: E402


def main() -> int:
    failures = []
    fresh = conv.build()
    committed = json.loads(conv.OUTPUT.read_text(encoding="utf-8"))
    if fresh != committed:
        failures.append("committed candidates differ from a fresh conversion")
    stages = fresh["stages"]
    if len(stages) != 70 or sum(fresh["counts"].values()) != 70:
        failures.append(f"expected 70 stage entries, got {len(stages)}")
    spec = {s["id"]: s for s in json.loads(conv.SOURCE.read_text(encoding="utf-8"))["facilities"]}
    for doc in fresh["facilities"]:
        s = spec[doc["id"]]
        if doc["buildDurationMs"] != s["buildDurationMinutes"] * 60_000 or doc["serviceDurationMs"] != s["serviceDurationMinutes"] * 60_000:
            failures.append(f"{doc['id']}: minutes -> ms")
        if doc["assetId"] != doc["id"]:
            failures.append(f"{doc['id']}: assetId != id")
        price = doc["baseRentYenPerDay"] if doc["lifecycleKind"] == "lease" else doc["ticketPriceYen"]
        if price != s["priceYen"] or (doc["baseRentYenPerDay"] and doc["ticketPriceYen"]):
            failures.append(f"{doc['id']}: price mapping")
        if stages[doc["id"]]["stage"] not in ("candidate", "blocked"):
            failures.append(f"{doc['id']}: converted but stage {stages[doc['id']]['stage']}")
    runtime_ids = {p.stem for p in conv.RUNTIME_DIR.glob("*.json")}
    for fid, entry in stages.items():
        if entry["stage"] == "runtime" and fid not in runtime_ids:
            failures.append(f"{fid}: runtime stage without data/facilities file")
        if entry["stage"] == "runtime" and set(entry["specDiffs"]) - {"category", "demandProfile"}:
            failures.append(f"{fid}: runtime definition differs from the spec: {entry['specDiffs']}")
    office = next(d for d in fresh["facilities"] if d["id"] == "office_large")
    if office["openingIntervals"] != [{"startMinute": 480, "endMinute": 1140, "weekdays": [0, 1, 2, 3, 4]}]:
        failures.append("office profile hours")
    for f in failures:
        print("FAIL", f)
    print(f"expansion conversion: {fresh['counts']} {'OK' if not failures else 'FAILED'}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

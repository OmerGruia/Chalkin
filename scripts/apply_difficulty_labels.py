#!/usr/bin/env python3
"""Apply the one difficulty rule to every shipped painting. Run after adding packs."""
import json
from pathlib import Path

PACKS = Path(__file__).resolve().parent.parent / "client-godot" / "assets" / "packs"
LABELS = ("Breeze", "Relaxing", "Masterpiece")


def label_for(regions: int) -> str:
    return "Breeze" if regions < 171 else "Relaxing" if regions < 220 else "Masterpiece"


def relabel(entry: dict, label: str) -> None:
    old = entry.get("difficulty", "")
    sub = entry.get("subtitle", "")
    if old in LABELS and sub.endswith(old):
        entry["subtitle"] = sub[: -len(old)] + label
    entry["difficulty"] = label
    if "difficulty_tier" in entry:
        entry["difficulty_tier"] = LABELS.index(label) + 1


def save(path: Path, data: dict, raw: str) -> None:
    for kw in ({"indent": 2}, {"separators": (",", ":")}, {}):
        for ascii_only in (True, False):
            if json.dumps(json.loads(raw), ensure_ascii=ascii_only, **kw) == raw.rstrip("\n"):
                path.write_text(json.dumps(data, ensure_ascii=ascii_only, **kw) + ("\n" if raw.endswith("\n") else ""), encoding="utf-8")
                return
    raise SystemExit(f"unknown JSON formatting: {path}")


def main() -> None:
    changed = 0
    for manifest in sorted(PACKS.glob("*/pack_manifest.json")):
        raw = manifest.read_text(encoding="utf-8")
        data = json.loads(raw)
        dirty = False
        for c in data["canvases"]:
            label = label_for(c["region_count"])
            if c["difficulty"] == label:
                continue
            relabel(c, label)
            meta = manifest.parent / "canvases" / c["canvas_id"] / "meta.json"
            mraw = meta.read_text(encoding="utf-8")
            m = json.loads(mraw)
            relabel(m, label)
            save(meta, m, mraw)
            dirty = True
            changed += 1
        if dirty:
            save(manifest, data, raw)
    print(f"{changed} paintings relabelled")


if __name__ == "__main__":
    main()

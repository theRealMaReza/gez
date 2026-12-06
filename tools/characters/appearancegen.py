#!/usr/bin/env python3
"""Compile data/characters/appearance_1453.txt into
Packages/GezCore/Sources/GezCore/Resources/appearances1453.json.

Validates every character ID against characters1453.json, validates feature
names, values, and confidence tags (recorded / likely / unknown), and maps
human-readable appearance traits to deterministic target gene values (0..255)
plus overlay/congenital flags.

Run after chargen.py:
    python3 tools/characters/appearancegen.py
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/characters/appearance_1453.txt"
RES = ROOT / "Packages/GezCore/Sources/GezCore/Resources"
CHARS_JSON = RES / "characters1453.json"
OUT_JSON = RES / "appearances1453.json"

CONFIDENCE = {"recorded", "likely", "unknown"}

# Gene indices matching GeneIndex in CharacterGenes.swift
GENE_INDEX = {
    "faceWidth": 0,
    "faceLength": 1,
    "faceRoundSquare": 2,
    "jawWidth": 3,
    "chinLength": 4,
    "chinProminence": 5,
    "chinCleft": 6,
    "cheekbonesHeight": 7,
    "cheekFullness": 8,
    "noseLength": 9,
    "noseWidth": 10,
    "noseBridge": 11,
    "noseProminence": 12,
    "eyeSize": 13,
    "eyeTilt": 14,
    "eyeEpicanthus": 15,
    "browHeight": 16,
    "foreheadHeight": 17,
    "lipFullness": 18,
    "earSize": 19,
    "skinMelanin": 20,
    "skinWarmth": 21,
    "hairColor": 22,
    "eyeColor": 23,
    "hairType": 24,
    "beardThickness": 25,
    "height": 26,
    "buildMuscle": 27,
    "weightPropensity": 28,
    "shoulderFrame": 29,
    "cranialEurasian": 30,
    "cranialEastAsian": 31,
    "cranialAfrican": 32,
    "congenitalBeauty": 33,
    "congenitalStature": 34,
    "congenitalConstitution": 35,
}

# Maps (feature_key, value) -> dict of {gene_name: target_0_255}
FEATURE_MAP = {
    "skin": {
        "very_fair": {"skinMelanin": 24, "skinWarmth": 92},
        "fair": {"skinMelanin": 48, "skinWarmth": 118},
        "light_olive": {"skinMelanin": 76, "skinWarmth": 148},
        "olive": {"skinMelanin": 102, "skinWarmth": 158},
        "tan": {"skinMelanin": 128, "skinWarmth": 162},
        "brown": {"skinMelanin": 166, "skinWarmth": 162},
        "dark_brown": {"skinMelanin": 204, "skinWarmth": 152},
        "deep": {"skinMelanin": 236, "skinWarmth": 145},
    },
    "hair": {
        "blonde": {"hairColor": 28},
        "auburn": {"hairColor": 64},
        "reddish_brown": {"hairColor": 78},
        "chestnut": {"hairColor": 124},
        "dark_brown": {"hairColor": 194},
        "black": {"hairColor": 242},
    },
    "eyes": {
        "blue": {"eyeColor": 24},
        "grey": {"eyeColor": 46},
        "green": {"eyeColor": 86},
        "hazel": {"eyeColor": 148},
        "brown": {"eyeColor": 204},
        "dark_brown": {"eyeColor": 242},
    },
    "hair_type": {
        "straight": {"hairType": 36},
        "wavy": {"hairType": 128},
        "curly": {"hairType": 218},
    },
    "beard": {
        "none": {"beardThickness": 18},
        "wispy": {"beardThickness": 78},
        "short": {"beardThickness": 152},
        "full": {"beardThickness": 216},
        "long": {"beardThickness": 240},
    },
    "nose": {
        "aquiline": {"noseBridge": 232, "noseProminence": 202},
        "straight": {"noseBridge": 124, "noseProminence": 132},
        "long": {"noseLength": 214, "noseProminence": 184},
        "wide": {"noseWidth": 206, "noseBridge": 96},
        "upturned": {"noseBridge": 42},
        "prominent": {"noseProminence": 218, "noseLength": 178},
    },
    "face": {
        "long": {"faceLength": 206, "faceWidth": 96},
        "narrow": {"faceWidth": 72, "faceLength": 176},
        "oval": {"faceLength": 142, "faceWidth": 120, "faceRoundSquare": 116},
        "round": {"faceRoundSquare": 42, "faceWidth": 178, "cheekFullness": 182},
        "square": {"faceRoundSquare": 218, "jawWidth": 196},
        "gaunt": {"cheekFullness": 44, "faceWidth": 88},
    },
    "jaw": {
        "narrow": {"jawWidth": 76},
        "strong": {"jawWidth": 198, "chinProminence": 188},
        "wide": {"jawWidth": 218},
        "habsburg": {"jawWidth": 196, "chinProminence": 228, "chinLength": 198},
    },
    "forehead": {
        "low": {"foreheadHeight": 72},
        "high": {"foreheadHeight": 208},
    },
    "eye_size": {
        "small": {"eyeSize": 66},
        "large": {"eyeSize": 204},
    },
    "lips": {
        "thin": {"lipFullness": 62},
        "full": {"lipFullness": 198},
    },
    "height": {
        "short": {"height": 58},
        "medium": {"height": 128},
        "tall": {"height": 202},
        "very_tall": {"height": 238},
    },
    "build": {
        "frail": {"buildMuscle": 46, "shoulderFrame": 72},
        "lean": {"buildMuscle": 98, "weightPropensity": 82},
        "average": {"buildMuscle": 128},
        "robust": {"buildMuscle": 206, "shoulderFrame": 198},
        "heavy": {"buildMuscle": 168, "weightPropensity": 204},
    },
    "weight": {
        "thin": {"weightPropensity": 62},
        "average": {"weightPropensity": 128},
        "stocky": {"weightPropensity": 186},
        "heavy": {"weightPropensity": 222},
    },
    "congenital": {
        "beautiful": {"congenitalBeauty": 236},
        "plain": {"congenitalBeauty": 22},
        "tall": {"congenitalStature": 236, "height": 226},
        "short": {"congenitalStature": 22, "height": 42},
        "robust": {"congenitalConstitution": 236, "buildMuscle": 208},
        "frail": {"congenitalConstitution": 22, "buildMuscle": 52},
    },
}

OVERLAY_VALUES = {"blind", "eye_patch", "scar"}


def main():
    chars_data = json.loads(CHARS_JSON.read_text(encoding="utf-8"))
    valid_ids = {c["id"] for c in chars_data["characters"]}

    entries = []
    seen = set()

    for lineno, raw in enumerate(DATA.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split("|")]
        if len(parts) < 3:
            sys.exit(f"{DATA}:{lineno}: expected at least 3 pipe-separated fields")
        cid = parts[0]
        feat_str = parts[1]
        sources = parts[2]
        note = parts[3] if len(parts) > 3 else ""

        if cid not in valid_ids:
            sys.exit(f"{DATA}:{lineno}: unknown character id '{cid}'")
        if cid in seen:
            sys.exit(f"{DATA}:{lineno}: duplicate character id '{cid}'")
        seen.add(cid)

        genes = {}
        confidence = {}
        overlays = []

        if feat_str:
            for token in feat_str.split(","):
                tok = token.strip()
                if not tok:
                    continue
                if "=" not in tok or ":" not in tok:
                    sys.exit(f"{DATA}:{lineno}: bad feature token '{tok}' (want key=val:conf)")
                k, rest = tok.split("=", 1)
                v, conf = rest.split(":", 1)
                k, v, conf = k.strip(), v.strip(), conf.strip()
                if conf not in CONFIDENCE:
                    sys.exit(f"{DATA}:{lineno}: unknown confidence '{conf}' for {cid}.{k}")
                confidence[k] = conf
                if conf == "unknown":
                    continue
                if k == "overlay":
                    if v not in OVERLAY_VALUES:
                        sys.exit(f"{DATA}:{lineno}: unknown overlay '{v}' for {cid}")
                    overlays.append(v)
                    continue
                if k not in FEATURE_MAP or v not in FEATURE_MAP[k]:
                    sys.exit(f"{DATA}:{lineno}: unknown feature '{k}={v}' for {cid}")
                for gname, gval in FEATURE_MAP[k][v].items():
                    genes[str(GENE_INDEX[gname])] = gval

        entries.append(
            {
                "id": cid,
                "genes": genes,
                "overlays": sorted(set(overlays)),
                "confidence": confidence,
                "sources": sources,
                "note": note,
            }
        )

    entries.sort(key=lambda e: e["id"])
    OUT_JSON.write_text(
        json.dumps({"entries": entries}, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {OUT_JSON} ({len(entries)} documented 1453 appearances)")


if __name__ == "__main__":
    main()

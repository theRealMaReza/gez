#!/usr/bin/env python3
"""
Generate Packages/GezCore/Sources/GezCore/Resources/missions1453.json from:
  - data/missions/*.txt
  - Packages/GezCore/Sources/GezCore/Resources/scenario1453.json
  - Packages/GezCore/Sources/GezCore/Resources/economy1453.json
  - Packages/GezCore/Sources/GezCore/Resources/characters1453.json
  - Packages/GezCore/Sources/GezCore/Resources/government1453.json
  - Packages/GezCore/Sources/GezCore/Resources/military1453.json
  - Packages/GezCore/Sources/GezCore/Resources/technology1453.json
  - Packages/GezCore/Sources/GezCore/Resources/rulings1453.json
  - Packages/GezCore/Sources/GezCore/Resources/events1453.json

Reuses the Phase 14 event condition & effect vocabulary (plus Phase 21 extensions).
Validates every tag, province, state, region, building, modifier, formable, event,
grid coordinate, prerequisite DAG, and fork group. Produces byte-identical JSON.

Run from repo root:
    python3 tools/missions/missiongen.py
"""

from __future__ import annotations
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data" / "missions"
RES_DIR = ROOT / "Packages" / "GezCore" / "Sources" / "GezCore" / "Resources"
OUT_PATH = RES_DIR / "missions1453.json"

sys.path.insert(0, str(ROOT / "tools" / "events"))
import eventgen  # noqa: E402


class MissionReferenceData(eventgen.ReferenceData):
    def __init__(self) -> None:
        super().__init__()
        sc = json.loads((RES_DIR / "scenario1453.json").read_text(encoding="utf-8"))
        eco = json.loads((RES_DIR / "economy1453.json").read_text(encoding="utf-8"))
        ev_path = RES_DIR / "events1453.json"
        ev = json.loads(ev_path.read_text(encoding="utf-8")) if ev_path.exists() else {"events": []}

        self.states: set[str] = {s["name"] for s in sc.get("states", [])}
        self.buildings: set[str] = {b["key"] for b in eco.get("buildings", [])}
        self.event_ids: set[str] = {e["id"] for e in ev.get("events", [])}


def parse_mission_condition(key: str, raw: str, ref: MissionReferenceData, ctx: str) -> dict:
    v = raw.strip()

    if key == "owns_all":
        # Format: ProvA|ProvB|ProvC  or  ProvA|ProvB|ProvC:2
        count = None
        list_part = v
        if ":" in v:
            list_part, cnt_s = v.rsplit(":", 1)
            count = eventgen.parse_int(cnt_s.strip(), ctx)
        names = [x.strip() for x in list_part.split("|") if x.strip()]
        if not names:
            raise SystemExit(f"{ctx}: owns_all expects 'ProvA|ProvB[:min]'")
        for pname in names:
            ref.resolve_province(pname, ctx)
        out: dict = {"kind": key, "str": "|".join(names)}
        if count is not None:
            if count < 1 or count > len(names):
                raise SystemExit(f"{ctx}: owns_all min count {count} out of range 1..{len(names)}")
            out["int"] = count
        return out

    if key == "owns_region_count":
        if ":" not in v:
            raise SystemExit(f"{ctx}: owns_region_count expects 'Region:min'")
        reg, cnt_s = [x.strip() for x in v.rsplit(":", 1)]
        if reg not in ref.regions:
            raise SystemExit(f"{ctx}: unknown region '{reg}'")
        cnt = eventgen.parse_int(cnt_s, ctx)
        return {"kind": key, "str": reg, "int": max(1, cnt)}

    if key == "owns_state":
        count = None
        st = v
        if ":" in v:
            st, cnt_s = [x.strip() for x in v.rsplit(":", 1)]
            count = eventgen.parse_int(cnt_s, ctx)
        if st not in ref.states:
            raise SystemExit(f"{ctx}: unknown state '{st}'")
        out = {"kind": key, "str": st}
        if count is not None:
            out["int"] = max(1, count)
        return out

    if key == "has_claim":
        pidx = ref.resolve_province(v, ctx)
        return {"kind": key, "int": pidx, "str": v}

    if key == "has_claim_on_any":
        count = None
        list_part = v
        if ":" in v:
            list_part, cnt_s = v.rsplit(":", 1)
            count = eventgen.parse_int(cnt_s.strip(), ctx)
        names = [x.strip() for x in list_part.split("|") if x.strip()]
        if not names:
            raise SystemExit(f"{ctx}: has_claim_on_any expects 'ProvA|ProvB[:min]'")
        for pname in names:
            ref.resolve_province(pname, ctx)
        out = {"kind": key, "str": "|".join(names)}
        if count is not None:
            out["int"] = max(1, count)
        return out

    if key == "has_core":
        pidx = ref.resolve_province(v, ctx)
        return {"kind": key, "int": pidx}

    if key == "has_building":
        if ":" in v:
            bkey, cnt_s = [x.strip() for x in v.rsplit(":", 1)]
            cnt = eventgen.parse_int(cnt_s, ctx)
        else:
            bkey, cnt = v, 1
        if bkey not in ref.buildings:
            raise SystemExit(f"{ctx}: unknown building '{bkey}'")
        return {"kind": key, "str": bkey, "int": max(1, cnt)}

    if key in ("army_size_min", "navy_size_min", "ally_count_min", "subject_count_min", "accepted_cultures_min"):
        n = eventgen.parse_int(v, ctx)
        return {"kind": key, "int": n}

    if key == "allied_with":
        if v not in ref.tags:
            raise SystemExit(f"{ctx}: unknown tag '{v}'")
        return {"kind": key, "str": v}

    if key in ("prestige_min", "monthly_income_min", "manpower_min"):
        num = eventgen.parse_float(v, ctx)
        return {"kind": key, "num": num}

    if key in ("province_dev_min", "province_fort_min"):
        if ":" not in v:
            raise SystemExit(f"{ctx}: {key} expects 'capital:min' or 'Province:min'")
        tgt, num_s = [x.strip() for x in v.rsplit(":", 1)]
        num = eventgen.parse_float(num_s, ctx)
        if tgt == "capital":
            return {"kind": key, "str": "capital", "num": num}
        pidx = ref.resolve_province(tgt, ctx)
        return {"kind": key, "int": pidx, "num": num}

    if key == "formed_nation":
        if v not in ref.formables:
            raise SystemExit(f"{ctx}: unknown formable '{v}'")
        return {"kind": key, "str": v}

    if key == "mission_completed":
        if not eventgen.ID_RE.match(v):
            raise SystemExit(f"{ctx}: invalid mission key '{v}'")
        return {"kind": key, "str": v}

    if key == "opinion_min":
        if ":" not in v:
            raise SystemExit(f"{ctx}: opinion_min expects 'TAG:min'")
        tag, n_s = [x.strip() for x in v.split(":", 1)]
        if tag not in ref.tags:
            raise SystemExit(f"{ctx}: unknown tag '{tag}'")
        return {"kind": key, "str": tag, "int": eventgen.parse_int(n_s, ctx)}

    if key == "culture_group_provinces_min":
        if ":" not in v:
            raise SystemExit(f"{ctx}: culture_group_provinces_min expects 'family:min'")
        fam, n_s = [x.strip() for x in v.split(":", 1)]
        if fam not in ref.culture_families:
            raise SystemExit(f"{ctx}: unknown culture family '{fam}'")
        return {"kind": key, "str": fam, "int": max(1, eventgen.parse_int(n_s, ctx))}

    return eventgen.validate_condition(key, v, ref, ctx)


def parse_mission_effect(key: str, raw: str, ref: MissionReferenceData, ctx: str) -> dict:
    v = raw.strip()

    if key == "add_permanent_modifier":
        # Format: mod_key:Display Name:stat=val,stat2=val2
        parts = [x.strip() for x in v.split(":", 2)]
        if len(parts) != 3:
            raise SystemExit(f"{ctx}: add_permanent_modifier expects 'key:Name:stat=val,...'")
        mkey, mname, stats_s = parts
        if not eventgen.ID_RE.match(mkey):
            raise SystemExit(f"{ctx}: invalid modifier key '{mkey}'")
        mods = {}
        for pair in stats_s.split(","):
            pair = pair.strip()
            if not pair:
                continue
            if "=" not in pair:
                raise SystemExit(f"{ctx}: invalid modifier stat '{pair}'")
            sk, sv = [x.strip() for x in pair.split("=", 1)]
            if sk not in eventgen.VALID_MODIFIERS:
                raise SystemExit(f"{ctx}: unknown modifier '{sk}'")
            mods[sk] = eventgen.parse_float(sv, ctx)
        if not mods:
            raise SystemExit(f"{ctx}: add_permanent_modifier needs at least one stat")
        return {"kind": key, "str": mkey, "str2": mname, "mods": mods}

    if key == "add_permanent_claim_region":
        if v not in ref.regions:
            raise SystemExit(f"{ctx}: unknown region '{v}'")
        return {"kind": key, "str": v}

    if key == "add_permanent_claim_state":
        if v not in ref.states:
            raise SystemExit(f"{ctx}: unknown state '{v}'")
        return {"kind": key, "str": v}

    if key == "add_permanent_claim_list":
        names = [x.strip() for x in v.split("|") if x.strip()]
        if not names:
            raise SystemExit(f"{ctx}: add_permanent_claim_list expects 'ProvA|ProvB'")
        for pname in names:
            ref.resolve_province(pname, ctx)
        return {"kind": key, "str": "|".join(names)}

    if key == "add_diplomat":
        n = eventgen.parse_int(v, ctx)
        return {"kind": key, "int": n}

    if key == "trigger_event":
        if v not in ref.event_ids:
            raise SystemExit(f"{ctx}: unknown event id '{v}'")
        return {"kind": key, "str": v}

    if key == "add_building":
        # Format: capital:building_key  or  Province:building_key
        if ":" not in v:
            raise SystemExit(f"{ctx}: add_building expects 'capital:key' or 'Province:key'")
        tgt, bkey = [x.strip() for x in v.rsplit(":", 1)]
        if bkey not in ref.buildings:
            raise SystemExit(f"{ctx}: unknown building '{bkey}'")
        if tgt == "capital":
            return {"kind": key, "target": "capital", "str": bkey}
        pidx = ref.resolve_province(tgt, ctx)
        return {"kind": key, "target": "province", "int": pidx, "str": bkey}

    return eventgen.validate_effect(key, v, ref, ctx)


def parse_file(path: Path, ref: MissionReferenceData) -> list[dict]:
    trees: list[dict] = []
    cur_tree: dict | None = None
    cur_mission: dict | None = None
    section: str | None = None  # None, "trigger", "effect"

    def flush_mission() -> None:
        nonlocal cur_mission, section
        if cur_mission is not None:
            assert cur_tree is not None
            cur_tree["missions"].append(cur_mission)
            cur_mission = None
        section = None

    def flush_tree() -> None:
        nonlocal cur_tree
        flush_mission()
        if cur_tree is not None:
            trees.append(cur_tree)
            cur_tree = None

    for lineno, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        ctx = f"{path.name}:{lineno}"
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue

        if line.startswith("tree "):
            flush_tree()
            tid = line[5:].strip()
            if not eventgen.ID_RE.match(tid):
                raise SystemExit(f"{ctx}: invalid tree id '{tid}'")
            cur_tree = {
                "id": tid,
                "name": tid.replace("_", " ").title(),
                "columns": [],
                "tags": [],
                "formableKey": None,
                "regionalFilter": None,
                "missions": [],
                "_ctx": ctx,
            }
            continue

        if line.startswith("mission "):
            if cur_tree is None:
                raise SystemExit(f"{ctx}: mission before tree declaration")
            flush_mission()
            mkey = line[8:].strip()
            if not eventgen.ID_RE.match(mkey):
                raise SystemExit(f"{ctx}: invalid mission key '{mkey}'")
            cur_mission = {
                "key": mkey,
                "name": "",
                "description": "",
                "column": -1,
                "row": -1,
                "picture": "",
                "requires": [],
                "forkGroup": None,
                "forkLabel": None,
                "aiHistoricalBranch": True,
                "dateFrom": None,
                "dateTo": None,
                "conditions": [],
                "effects": [],
                "_ctx": ctx,
            }
            continue

        if line == "trigger:":
            if cur_mission is None:
                raise SystemExit(f"{ctx}: trigger: outside mission")
            section = "trigger"
            continue

        if line == "effect:":
            if cur_mission is None:
                raise SystemExit(f"{ctx}: effect: outside mission")
            section = "effect"
            continue

        if "=" not in line:
            raise SystemExit(f"{ctx}: expected 'key = value', got '{line}'")
        k, v = [x.strip() for x in line.split("=", 1)]

        if cur_mission is not None:
            if section == "trigger":
                cur_mission["conditions"].append(parse_mission_condition(k, v, ref, ctx))
            elif section == "effect":
                cur_mission["effects"].append(parse_mission_effect(k, v, ref, ctx))
            else:
                if k == "name":
                    cur_mission["name"] = v
                elif k == "text":
                    cur_mission["description"] = v
                elif k == "column":
                    col = eventgen.parse_int(v, ctx)
                    if col < 0 or col > 4:
                        raise SystemExit(f"{ctx}: column must be 0..4, got {col}")
                    cur_mission["column"] = col
                elif k == "row":
                    row = eventgen.parse_int(v, ctx)
                    if row < 0:
                        raise SystemExit(f"{ctx}: row must be >= 0, got {row}")
                    cur_mission["row"] = row
                elif k == "picture":
                    cur_mission["picture"] = v
                elif k == "requires":
                    reqs = [x.strip() for x in v.split(",") if x.strip()]
                    cur_mission["requires"].extend(reqs)
                elif k == "fork_group":
                    if not eventgen.ID_RE.match(v):
                        raise SystemExit(f"{ctx}: invalid fork_group '{v}'")
                    cur_mission["forkGroup"] = v
                elif k == "fork_label":
                    cur_mission["forkLabel"] = v
                elif k == "ai_historical":
                    cur_mission["aiHistoricalBranch"] = eventgen.parse_bool(v, ctx)
                elif k == "date_from":
                    eventgen.parse_date(v, ctx)
                    cur_mission["dateFrom"] = v
                elif k == "date_to":
                    eventgen.parse_date(v, ctx)
                    cur_mission["dateTo"] = v
                else:
                    raise SystemExit(f"{ctx}: unknown mission field '{k}'")
        elif cur_tree is not None:
            if k == "name":
                cur_tree["name"] = v
            elif k == "columns":
                cols = [x.strip() for x in v.split("|") if x.strip()]
                if len(cols) != 5:
                    raise SystemExit(f"{ctx}: tree must declare exactly 5 columns separated by '|', got {len(cols)}")
                cur_tree["columns"] = cols
            elif k == "tags":
                tags = [x.strip() for x in v.split(",") if x.strip()]
                for tg in tags:
                    if tg not in ref.tags:
                        raise SystemExit(f"{ctx}: unknown tag '{tg}'")
                cur_tree["tags"].extend(tags)
            elif k == "formable":
                if v not in ref.formables and not eventgen.ID_RE.match(v):
                    raise SystemExit(f"{ctx}: invalid formable key '{v}'")
                cur_tree["formableKey"] = v
            elif k.startswith("regional_"):
                rf = cur_tree["regionalFilter"]
                if rf is None:
                    rf = {
                        "regions": [],
                        "cultureFamilies": [],
                        "religions": [],
                        "religionFamilies": [],
                        "governments": [],
                        "priority": 0,
                        "fallback": False,
                    }
                    cur_tree["regionalFilter"] = rf
                if k == "regional_regions":
                    items = [x.strip() for x in v.split(",") if x.strip()]
                    for r in items:
                        if r not in ref.regions:
                            raise SystemExit(f"{ctx}: unknown region '{r}'")
                    rf["regions"].extend(items)
                elif k == "regional_culture_families":
                    items = [x.strip() for x in v.split(",") if x.strip()]
                    for cf in items:
                        if cf not in ref.culture_families:
                            raise SystemExit(f"{ctx}: unknown culture family '{cf}'")
                    rf["cultureFamilies"].extend(items)
                elif k == "regional_religions":
                    items = [x.strip() for x in v.split(",") if x.strip()]
                    for rel in items:
                        rel = eventgen.RELIGION_ALIASES.get(rel, rel)
                        if rel not in eventgen.VALID_RELIGIONS:
                            raise SystemExit(f"{ctx}: unknown religion '{rel}'")
                        rf["religions"].append(rel)
                elif k == "regional_religion_families":
                    items = [x.strip() for x in v.split(",") if x.strip()]
                    for fam in items:
                        if fam not in eventgen.VALID_RELIGION_FAMILIES:
                            raise SystemExit(f"{ctx}: unknown religion family '{fam}'")
                    rf["religionFamilies"].extend(items)
                elif k == "regional_governments":
                    items = [x.strip() for x in v.split(",") if x.strip()]
                    for g in items:
                        if g not in eventgen.VALID_GOVERNMENTS:
                            raise SystemExit(f"{ctx}: unknown government '{g}'")
                    rf["governments"].extend(items)
                elif k == "regional_priority":
                    rf["priority"] = eventgen.parse_int(v, ctx)
                elif k == "regional_fallback":
                    rf["fallback"] = eventgen.parse_bool(v, ctx)
                else:
                    raise SystemExit(f"{ctx}: unknown regional filter field '{k}'")
            else:
                raise SystemExit(f"{ctx}: unknown tree field '{k}'")
        else:
            raise SystemExit(f"{ctx}: unexpected line outside tree: '{line}'")

    flush_tree()
    return trees


def validate_tree(tree: dict) -> None:
    ctx = tree["_ctx"]
    tid = tree["id"]
    if len(tree["columns"]) != 5:
        raise SystemExit(f"{ctx}: tree '{tid}' must have 5 columns")

    seen_keys: set[str] = set()
    seen_cells: dict[tuple[int, int], str] = {}
    fork_groups: dict[str, list[str]] = {}

    for m in tree["missions"]:
        mctx = m["_ctx"]
        mk = m["key"]
        if mk in seen_keys:
            raise SystemExit(f"{mctx}: duplicate mission key '{mk}' in tree '{tid}'")
        seen_keys.add(mk)
        if not m["name"]:
            raise SystemExit(f"{mctx}: mission '{mk}' is missing name")
        if not m["description"]:
            raise SystemExit(f"{mctx}: mission '{mk}' is missing text")
        if m["column"] < 0 or m["row"] < 0:
            raise SystemExit(f"{mctx}: mission '{mk}' must set column (0..4) and row (>= 0)")
        cell = (m["column"], m["row"])
        if cell in seen_cells:
            raise SystemExit(
                f"{mctx}: mission '{mk}' collides with '{seen_cells[cell]}' at column {cell[0]}, row {cell[1]} in tree '{tid}'"
            )
        seen_cells[cell] = mk
        if m["forkGroup"]:
            fork_groups.setdefault(m["forkGroup"], []).append(mk)

    # Validate prerequisites exist and graph is acyclic (DAG).
    deps: dict[str, list[str]] = {}
    for m in tree["missions"]:
        mk = m["key"]
        mctx = m["_ctx"]
        for req in m["requires"]:
            if req not in seen_keys:
                raise SystemExit(f"{mctx}: mission '{mk}' requires unknown mission '{req}' in tree '{tid}'")
            if req == mk:
                raise SystemExit(f"{mctx}: mission '{mk}' cannot require itself")
        deps[mk] = list(m["requires"])

    # Cycle detection via DFS.
    state: dict[str, int] = {}  # 0=unvisited, 1=visiting, 2=done

    def dfs(node: str) -> None:
        state[node] = 1
        for nxt in deps[node]:
            st = state.get(nxt, 0)
            if st == 1:
                raise SystemExit(f"{ctx}: prerequisite cycle detected involving '{node}' -> '{nxt}' in tree '{tid}'")
            if st == 0:
                dfs(nxt)
        state[node] = 2

    for mk in seen_keys:
        if state.get(mk, 0) == 0:
            dfs(mk)

    # Validate fork groups have at least 2 members.
    for fg, members in fork_groups.items():
        if len(members) < 2:
            raise SystemExit(f"{ctx}: fork_group '{fg}' in tree '{tid}' has only 1 mission ({members[0]}); need >= 2")


def clean_tree(tree: dict) -> dict:
    out: dict = {
        "id": tree["id"],
        "name": tree["name"],
        "columns": tree["columns"],
    }
    if tree["tags"]:
        out["tags"] = tree["tags"]
    if tree["formableKey"]:
        out["formableKey"] = tree["formableKey"]
    if tree["regionalFilter"] is not None:
        rf = tree["regionalFilter"]
        rf_clean: dict = {}
        if rf["regions"]:
            rf_clean["regions"] = rf["regions"]
        if rf["cultureFamilies"]:
            rf_clean["cultureFamilies"] = rf["cultureFamilies"]
        if rf["religions"]:
            rf_clean["religions"] = rf["religions"]
        if rf["religionFamilies"]:
            rf_clean["religionFamilies"] = rf["religionFamilies"]
        if rf["governments"]:
            rf_clean["governments"] = rf["governments"]
        if rf["priority"] != 0:
            rf_clean["priority"] = rf["priority"]
        if rf["fallback"]:
            rf_clean["fallback"] = True
        out["regionalFilter"] = rf_clean

    missions_out = []
    for m in tree["missions"]:
        mo: dict = {
            "key": m["key"],
            "name": m["name"],
            "description": m["description"],
            "column": m["column"],
            "row": m["row"],
        }
        if m["picture"]:
            mo["picture"] = m["picture"]
        if m["requires"]:
            mo["requires"] = m["requires"]
        if m["forkGroup"]:
            mo["forkGroup"] = m["forkGroup"]
        if m["forkLabel"]:
            mo["forkLabel"] = m["forkLabel"]
        if not m["aiHistoricalBranch"]:
            mo["aiHistoricalBranch"] = False
        if m["dateFrom"]:
            mo["dateFrom"] = m["dateFrom"]
        if m["dateTo"]:
            mo["dateTo"] = m["dateTo"]
        if m["conditions"]:
            mo["conditions"] = m["conditions"]
        if m["effects"]:
            mo["effects"] = m["effects"]
        missions_out.append(mo)
    out["missions"] = missions_out
    return out


def main() -> None:
    ref = MissionReferenceData()
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in DATA_DIR.glob("*.txt") if p.name != "README.txt")

    all_trees: list[dict] = []
    seen_tree_ids: set[str] = set()
    seen_tags: dict[str, str] = {}

    for path in files:
        for tree in parse_file(path, ref):
            tid = tree["id"]
            if tid in seen_tree_ids:
                raise SystemExit(f"{tree['_ctx']}: duplicate tree id '{tid}'")
            seen_tree_ids.add(tid)
            for tag in tree["tags"]:
                if tag in seen_tags:
                    raise SystemExit(f"{tree['_ctx']}: tag '{tag}' already assigned to tree '{seen_tags[tag]}'")
                seen_tags[tag] = tid
            validate_tree(tree)
            all_trees.append(clean_tree(tree))

    payload = {"trees": all_trees}
    encoded = json.dumps(payload, indent=2, ensure_ascii=False) + "\n"
    OUT_PATH.write_text(encoded, encoding="utf-8")
    total_missions = sum(len(t["missions"]) for t in all_trees)
    print(f"missiongen: wrote {len(all_trees)} trees ({total_missions} missions) -> {OUT_PATH.relative_to(ROOT)}")


if __name__ == "__main__":
    main()

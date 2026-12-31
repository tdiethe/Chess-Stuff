"""Picks the shipped tactics from checked candidates: python3 select.py <out.json> <checked.json>...

Keeps a mix of pieces within each theme, and orders each theme from few pieces to many.
"""
import collections, json, sys

QUOTA = {"fork": 24, "skewer": 20, "forced": 12, "pin": 12, "discovered": 8}

pool = [d for path in sys.argv[2:] for d in json.load(open(path))]
shipped = []
for theme, quota in QUOTA.items():
    found = sorted((d for d in pool if d["kind"] == theme), key=lambda d: (len(d["line"]), d["pieces"], d["fen"]))
    # Take turns between combinations of attacker and victim, so no single pattern dominates.
    groups = collections.defaultdict(list)
    for d in found:
        groups[d["mover"], d["victim"], len(d["line"])].append(d)
    chosen = []
    while any(groups.values()) and len(chosen) < quota:
        for group in groups.values():
            if group and len(chosen) < quota:
                chosen.append(group.pop(0))
    chosen.sort(key=lambda d: (len(d["line"]), d["pieces"]))
    if len(chosen) < 4:  # too few to make a level
        print(f"{theme}: only {len(chosen)}, left out")
        continue
    print(f"{theme}: {len(chosen)} of {len(found)}")
    for i, d in enumerate(chosen, 1):
        shipped.append({"id": f"t-{theme}-{i:02}", "fen": d["fen"], "mateIn": len(d["line"]) // 2 + 1,
                        "solution": d["line"], "tactic": {"theme": theme, "wins": d["victim"].upper(), "answers": d["replies"]}})
with open(sys.argv[1], "w") as f:
    f.write("[\n" + ",\n".join(json.dumps(d) for d in shipped) + "\n]\n")

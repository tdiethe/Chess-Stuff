"""Replace the beginner puzzles in puzzles.json, leaving every other puzzle and its id alone.

    python3 Tools/select_starters.py simplified.jsonl XiangqiKit/Sources/XiangqiKit/Resources/puzzles.json

Takes output from `PuzzleGen simplify`. Puzzles run as short lessons, one mating idea at a time,
fewest pieces first, skipping positions that are near copies or mirror images of one another.
"""
import json
import sys

LESSONS = [("chariot", 8), ("cannon", 5), ("doubleCannon", 4), ("horse", 5), ("horseCannon", 3),
           ("soldier", 4), ("doubleCheck", 1)]


def pieces(fen):
    for row, text in enumerate(fen.split()[0].split("/")):
        file = 0
        for ch in text:
            if ch.isdigit():
                file += int(ch)
            else:
                yield ch, file, 9 - row
                file += 1


def shape(c):
    """What makes two beginner puzzles feel the same, ignoring left and right."""
    general = next((f, r) for ch, f, r in pieces(c["fen"]) if ch == "k")
    move = c["solution"][0]
    target = (ord(move[2]) - 97, int(move[3]))
    kinds = "".join(sorted(ch for ch, _, _ in pieces(c["fen"])))
    return kinds, min((general, target), ((8 - general[0], general[1]), (8 - target[0], target[1])))


def moves_named_piece(c):
    """False for a discovered check, where moving one piece uncovers a mate by another."""
    move = c["solution"][0]
    origin = (ord(move[0]) - 97, int(move[1]))
    moved = next(ch for ch, f, r in pieces(c["fen"]) if (f, r) == origin)
    return {"chariot": "R", "horse": "N", "soldier": "P"}.get(c["pattern"], moved) == moved


simplified, path = sys.argv[1:]
candidates = [c for c in map(json.loads, open(simplified)) if moves_named_piece(c)]
rows, seen = [], set()
for pattern, quota in LESSONS:
    pool = sorted((c for c in candidates if c["pattern"] == pattern),
                  key=lambda c: (c["pieces"], c["checks"], c["fen"]))
    kinds_used, picked = {}, []
    # Allow a second puzzle with the same pieces only once the varied ones run out.
    for allowed in (1, 2, 3):
        for c in pool:
            key = shape(c)
            if len(picked) < quota and key not in seen and kinds_used.get(key[0], 0) < allowed:
                seen.add(key)
                kinds_used[key[0]] = kinds_used.get(key[0], 0) + 1
                picked.append(c)
    rows += sorted(picked, key=lambda c: (c["pieces"], c["checks"]))

starters = [{"id": f"s-{i:02}", "fen": c["fen"], "mateIn": 1, "solution": c["solution"],
             "pattern": c["pattern"], "starter": True} for i, c in enumerate(rows, 1)]
others = [p for p in json.load(open(path)) if not p.get("starter")]
with open(path, "w") as out:
    out.write("[\n" + ",\n".join(json.dumps(p) for p in starters + others) + "\n]\n")
print(len(starters), "starters,", len(others), "others")

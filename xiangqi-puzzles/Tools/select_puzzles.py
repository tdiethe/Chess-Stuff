"""Pick the shipped puzzles from PuzzleGen's candidates.

    python3 Tools/select_puzzles.py candidates*.jsonl > XiangqiKit/Sources/XiangqiKit/Resources/puzzles.json

Takes at most one puzzle per self-play game, and favours offers of material, quiet-looking first
moves, plenty of tempting wrong checks and less common mating patterns.
"""
import json
import sys
from collections import Counter

QUOTA = {1: 12, 2: 24, 3: 24, 4: 12, 5: 8}

candidates = [json.loads(line) for path in sys.argv[1:] for line in open(path)]
used_games, chosen = set(), []
# Longest first: they are the scarcest, so they get first claim on a game.
for level in sorted(QUOTA, reverse=True):
    pool = [c for c in candidates if c["mateIn"] == level]
    patterns = Counter()
    for _ in range(QUOTA[level]):
        pool = [c for c in pool if c["game"] not in used_games]
        if not pool:
            break
        best = max(pool, key=lambda c: (4 * c["sacrifices"] - 3 * c["firstIsCapture"] + min(c["checks"], 6)
                                        - patterns[c["pattern"]], c["fen"]))
        patterns[best["pattern"]] += 1
        used_games.add(best["game"])
        chosen.append(best)

# Within a level, more wrong checks and more pieces make a harder puzzle.
chosen.sort(key=lambda c: (c["mateIn"], c["checks"] + 3 * c["sacrifices"] + c["pieces"] / 8))
numbers, rows = Counter(), []
for c in chosen:
    numbers[c["mateIn"]] += 1
    rows.append({"id": f"m{c['mateIn']}-{numbers[c['mateIn']]:02}",
                 **{k: c[k] for k in ("fen", "mateIn", "solution", "pattern")}})
print("[\n" + ",\n".join(json.dumps(r) for r in rows) + "\n]")
print(dict(numbers), dict(Counter(c["pattern"] for c in chosen)), file=sys.stderr)

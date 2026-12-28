# Xiangqi Puzzles

An iPhone app (iOS 17+, SwiftUI) of Chinese chess checkmate puzzles. You play Red, and every move
must give check until Black is mated.

- 80 puzzles, from mate in 1 to mate in 5
- any move that keeps the mate on is accepted, and Black picks the longest defence
- daily puzzle with a streak, hints, and solution playback
- traditional characters on the pieces, with optional letters for learners
- works offline; progress stays on the phone

## Run it

Open `XiangqiPuzzles.xcodeproj` in Xcode 16 or later, pick a simulator and press ⌘R. To run on
your own iPhone, choose your team under **Signing & Capabilities** first.

## Layout

| Path | What it is |
| --- | --- |
| `App/` | The SwiftUI app |
| `XiangqiKit/` | Rules, mate solver, notation and the puzzles, with no UI. Test with `swift test --package-path XiangqiKit` (Mac or Linux) |
| `UITests/` | Solves a puzzle through the real interface |
| `Tools/make_project.rb` | Regenerates the Xcode project |

## Making more puzzles

Puzzles are mined from computer self-play, then checked by the solver. The first move of each is the
only check that mates in time. The tests re-prove every shipped puzzle.

```bash
swift run -c release --package-path XiangqiKit PuzzleGen 1 60 > /tmp/candidates.jsonl   # seed, seconds
python3 Tools/select_puzzles.py /tmp/candidates.jsonl > XiangqiKit/Sources/XiangqiKit/Resources/puzzles.json
```

This replaces the whole set and reuses the ids (`m2-07`), so saved progress would point at different
puzzles. The shipped set came from about 1,700 candidates.

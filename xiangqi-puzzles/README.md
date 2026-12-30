# Xiangqi Puzzles

An iPhone app (iOS 17+, SwiftUI) of Chinese chess checkmate puzzles. You play Red, and every move
must give check until Black is mated.

- 30 beginner puzzles with only a few pieces, one mating idea at a time
- 80 full-board puzzles, from mate in 1 to mate in 5
- any move that keeps the mate on is accepted, and Black picks the longest defence; a check that
  fails is answered on the board, so you can see why
- daily puzzle with a streak, hints, and solution playback
- traditional characters on the pieces, with optional letters and piece names for learners
- light and dark appearance
- works offline; progress stays on the phone

## Run it

Open `XiangqiPuzzles.xcodeproj` in Xcode 16 or later, pick a simulator and press ⌘R. To run on
your own iPhone, choose your team under **Signing & Capabilities** first.

## TestFlight

`.github/workflows/xiangqi-testflight.yml` builds, signs and uploads the app for internal testers.
It runs when you push a tag starting `xiangqi-v`:

```bash
git tag xiangqi-v1.0-1 && git push origin xiangqi-v1.0-1
```

Once the workflow is on `main` you can also start it from the repo's **Actions** tab.

One-time setup:

1. Create the app in [App Store Connect](https://appstoreconnect.apple.com) with the bundle ID
   `com.tomdiethe.xiangqi-puzzles`, and an internal testing group with automatic distribution on.
2. In **Users and Access → Integrations → App Store Connect API**, create a **team** key with the
   **Admin** role (cloud signing needs it) and download the `.p8` file. Apple lets you download it once.
3. Add the secrets. Each command without a file prompts for the value:

   ```bash
   gh secret set ASC_KEY_P8 --repo tdiethe/Chess-Stuff < ~/Downloads/AuthKey_XXXXXXXXXX.p8
   gh secret set ASC_KEY_ID --repo tdiethe/Chess-Stuff
   gh secret set ASC_ISSUER_ID --repo tdiethe/Chess-Stuff
   gh secret set APPLE_TEAM_ID --repo tdiethe/Chess-Stuff
   ```

Build numbers are the UTC date and time (`20261228.2330`), so an upload made by hand from Xcode
afterwards needs a higher one. The version (1.0) is `MARKETING_VERSION` in `Tools/make_project.rb`.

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

The beginner puzzles are mate-in-1 candidates with every piece that doesn't matter taken away:

```bash
swift run -c release --package-path XiangqiKit PuzzleGen simplify < /tmp/candidates.jsonl > /tmp/simple.jsonl
python3 Tools/select_starters.py /tmp/simple.jsonl XiangqiKit/Sources/XiangqiKit/Resources/puzzles.json
```

Run that second, because `select_puzzles.py` replaces the whole set. Both scripts reuse ids (`m2-07`),
so saved progress would point at different puzzles. The shipped set came from about 1,700 candidates.

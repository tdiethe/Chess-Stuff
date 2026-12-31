# Xiangqi Puzzles

An iPhone app (iOS 17+, SwiftUI) of Chinese chess puzzles. You play Red. In the checkmates every
move must give check until Black is mated; in the tactics you win a piece.

- 30 beginner puzzles with only a few pieces, one mating idea at a time
- 80 full-board puzzles, from mate in 1 to mate in 5
- 73 tactics by theme (forks, skewers, forced blocks, pins and discovered attacks), on small boards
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

## App Store

`AppStore.md` has the text for the App Store page. Builds are for internal testing only unless you
start the TestFlight workflow with `app_store` ticked:

```bash
gh workflow run xiangqi-testflight.yml --repo tdiethe/Chess-Stuff -f app_store=true
```

That only uploads the build. Choose it and submit it for review in App Store Connect. The **Xiangqi
App Store screenshots** workflow takes the pictures, at the size Apple asks for.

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

### Tactics

The mate solver can't judge a puzzle that only wins a piece, so these are found and checked with
[Fairy-Stockfish](https://github.com/fairy-stockfish/fairy-stockfish.wasm) (GPL-3.0). It is a
development tool only: the app contains no engine, just the answers in `tactics.json`.

```bash
mkdir /tmp/engine && npm install --prefix /tmp/engine --ignore-scripts fairy-stockfish-nnue.wasm@1.1.12
cd Tools/tactics && mkdir -p /tmp/found
node from_small_boards.js /tmp/engine 1 600 > /tmp/found/a.jsonl     # seed, seconds; or from_games.js
python3 classify.py /tmp/found                                       # names the theme, writes classified.json
node check.js /tmp/engine /tmp/found/classified.json /tmp/found/checked.json 0 1
python3 select.py ../../XiangqiKit/Sources/XiangqiKit/Resources/tactics.json /tmp/found/checked.json
```

`check.js` keeps a puzzle only if its first move is the one move that wins, and records Black's best
answer to the others. The tests then check every tactic against the app's own rules. `select.py`
replaces the whole set and reuses ids, as above.

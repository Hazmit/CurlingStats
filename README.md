# CurlTrack

iPhone Duo app for charting curling shot stats and recording games (fours & mixed doubles).

## Features

- **Teams** — create fours or mixed doubles rosters
- **Games** — start a sheet with hammer, ends, and opponent
- **Charting scope** — grade **my team only** or **both teams** (changeable mid-game)
- **Shots** — type, turn (in/out), 0–4 / X grade
- **Timing** — optional split (back→hog) and hog-to-hog stopwatches
- **Scoreboard** — classic end-by-end board + running total
- **Stats** — player shot percentages by draw / hit family
- **iPhone Duo** — `ArrangementView` split for book/tabletop poses; compact fallbacks on flat iPhone

## Requirements

- Xcode with **iOS 27 SDK** (Duo `ArrangementView` APIs)
- iPhone or Simulator

## Open & run

```bash
# Install the Origin CLI (if needed)
curl -fsSL https://downloads.cursor.com/origin/install.sh | sh
origin auth login
origin repo clone jon-johnson/curl-track

cd curl-track
open CurlTrack.xcodeproj
```

In Xcode: select an iPhone / iPhone Duo destination, then **Run**.

If `origin` isn’t found after install:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

Origin CLI docs: https://cursor.com/docs/origin/cli

## How charting works

World Curling / CURLIT style: grade execution of the **called** shot on a **0–4** scale (X excludes throw-throughs / unplayed stones).

**Percentage** = points ÷ (4 × graded shots) × 100.

See [PLAN.md](./PLAN.md) for domain research, Duo mode map, and build phases.

## Project layout

```
CurlTrack/
  App/           # App entry, theme, sample data
  Models/        # SwiftData models + enums
  Services/      # Game sequencing, stats, timers
  Views/         # Home, teams, setup, live chart, scoreboard
CurlTrack.xcodeproj/
```

# Curling Stats

iPhone Duo app for tracking curling shot stats and recording games (fours & mixed doubles).

## Status

**Planning complete.** See [PLAN.md](./PLAN.md) for domain research, product scope, data model, Duo mode map, and build phases.

## Planned stack

- SwiftUI (iOS 27+)
- SwiftData (local-first)
- iPhone Duo adaptive layouts (`ArrangementView`, reserved regions)

## What it will do

- Set up teams and rosters
- Start fours or mixed doubles games
- Record each shot: type, turn (handle), 0–4 / X grade
- Optional split and hog-to-hog timing
- End-by-end scoreboard and player percentages
- Layouts for closed, open, book, tabletop, and tent Duo poses

## Next

Scaffold the SwiftUI project and implement the live charting loop (Phases 1–2 in the plan).

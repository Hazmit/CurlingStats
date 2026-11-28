# Curling Stats — Product Plan

Native **iPhone Duo** app for live curling game charting: teams, fours & mixed doubles, shot-by-shot grading, ice timing, and scoreboard.

**Stack:** SwiftUI / iOS 27+, SwiftData (local-first), Duo `ArrangementView` + reserved regions.

---

## 1. Domain — how curling shot stats work

Competitive charting grades **execution of the called shot**, not strategy or ice conditions.

### Grade scale (World Curling / CURLIT)

| Grade | Meaning |
| --- | --- |
| 4 | 100% — intended job achieved |
| 3 | 75% — mostly achieved |
| 2 | 50% — meaningful part achieved |
| 1 | 25% — limited part achieved |
| 0 | Miss — job not achieved |
| X | Excluded from percentage (throw-through, not thrown, etc.) |

**Percentage** = `total points ÷ (4 × graded shots) × 100`. Count only numeric 0–4; exclude X and blanks.

### Recording principles

1. Agree the call before delivery.
2. Grade outcome vs the call — not ice, sweepers, or skip choice.
3. Record turn (handle) and shot type separately from grade.
4. Benefit of the doubt when borderline.

Sources: CURLIT *Curling Statistics: How to Score* (2025–26), Curl Coach charting rules, HouseCall team shot stats, Maritime CurlStat.

### Shot types (v1 catalog)

| Family | Code | Shot | Notes |
| --- | --- | --- | --- |
| Draw | D | Draw / come-around | Stops in house |
| Draw | G | Guard | Protect another stone; line > weight |
| Draw | F | Front / free guard | In front of house |
| Draw | Z | Freeze | Stop tight to another stone |
| Draw | R | Raise / tap-back | Promote or nudge without removing |
| Draw | W | Wick | Glancing redirect |
| Hit | T | Takeout | Remove opponent; shooter stays |
| Hit | H | Hit & roll | Remove + finish on called spot |
| Hit | C | Clear / peel | Remove front stone / guard |
| Hit | S | Double | Remove two same-colour stones |
| Hit | P | Promotion takeout | Use own stone to remove opponent |
| Hit | I | In-off | Redirect shooter off a stone |
| Other | X | Throw-through / not thrown | Excluded (X grade) |

### Turn (handle)

Clockwise (CW) or counter-clockwise (CCW), viewed from above. This reads the same for left- and right-handed players, unlike in-turn/out-turn. (Stored values stay `inTurn` = CW and `outTurn` = CCW so older games load unchanged.)

### Timing

| Method | Interval | Purpose |
| --- | --- | --- |
| **Split** | Back line → near hog | Throw weight for sweeping (player-specific). Typical draws ~3.6–4.0s. |
| **Hog-to-hog** | Near hog → far hog | Ice speed (delivery-independent). Typical draw ice ~13.0–14.5s. Higher = faster/slicker ice. |

Optional per shot in v1 via in-app dual stopwatch.

---

## 2. Game formats

### Fours

- Roster: Lead, Second, Third/Vice, Skip (+ optional alternate)
- 8 stones/end (2 per player), alternating with opponent
- Configurable 8 or 10 ends
- Hammer (last stone) tracked; flips when a team scores; stays on blank

### Mixed Doubles

- Two players (1 male + 1 female); 5 delivered stones/end
- Thrower of stones 1 & 5 vs 2–4 (swappable per end)
- Scheduled 8 ends; pre-placed stones (Position A guard / Position B house) each end
- Power Play once per team (not in extras)
- Positioned stones count toward scoring

---

## 3. v1 product scope

One complete loop: **set up teams → start game → chart shots (+ timing) → enter end scores → scoreboard & percentages**.

| Area | In v1 | Later |
| --- | --- | --- |
| Teams | Create/edit roster, positions, colour | Shared invites, seasons |
| Games | Fours & MD, ends, hammer, sheet, opponent, charting scope | Multi-device sync, brackets |
| Charting scope | **My team only** or **Both teams** (chosen at game start; changeable mid-game) | Per-player scouting packs for opponents |
| Shots | Type, turn, 0–4/X, thrower, end#, stone# | House diagram charting |
| Timing | Split & hog-to-hog stopwatch | Bluetooth watch, ice trends |
| Scoreboard | Classic end-by-end board + totals | Broadcast overlays, PDF |
| Stats | Player % overall / by family / by end | HE / FE / SE, scouting |
| Duo | Closed, open, book, tabletop, tent | Pencil, StandBy widgets |

---

## 4. Core user flows

### A. Team setup

1. Create team (name, colour, format default)
2. Add players + positions / MD roles
3. Save reusable roster

### B. Start game

1. Pick format: Fours or Mixed Doubles
2. Select **your team** + opponent (name required; full roster optional)
3. Choose **charting scope**: My team only | Both teams
4. Ends (8/10), sheet, hammer / LSD winner
5. MD: placement decision + Power Play flag

### Charting scope (locked decision)

| Mode | Shot entry | Scoreboard | Stats |
| --- | --- | --- | --- |
| **My team only** | Advance through your stones only; opponent deliveries are skipped (still show whose rock is up for context) | Full end scores for both sides | % for your roster only |
| **Both teams** | Chart every stone for both sides | Same | % for both rosters |

- Chosen at game start; can be switched mid-game (e.g. start my-team, flip to both if a spare charts).
- In my-team mode, opponent stones do not require type/turn/grade; optional note that a stone was delivered so end progress stays correct.
- Scoreboard always tracks both teams’ end scores regardless of charting scope.

### C. Record a shot

1. Auto-advance thrower & stone from lineup **and charting scope**
2. Select shot type + turn
3. Optional: split and/or hog-to-hog timer
4. Grade 0–4 or X
5. Save → next chartable stone; support undo

### D. End & scoreboard

1. Enter points for scoring team (blank = 0)
2. Update hammer rules
3. Refresh board; next end
4. Post-game: % by player and shot family (scoped to charted teams)

---

## 5. Data model (conceptual)

- **Team** — id, name, colour, formatPreference, players[]
- **Player** — id, name, preferredPosition, handedness (display only)
- **Game** — id, format, endsScheduled, sheet, startedAt, status, homeTeam, awayTeam, hammerTeamId, **chartingScope** (`myTeam` | `bothTeams`), chartedTeamId (your team when scope is myTeam)
- **End** — number, hammerTeamId, homeScore, awayScore, mdPlacement, powerPlayUsed
- **Shot** — end#, stone#, teamId, playerId?, type?, turn?, grade?, splitSec?, hogToHogSec?, notes?, **isCharted** (false for skipped opponent stones in my-team mode)

Local-first SwiftData. No accounts or cloud in v1.

---

## 6. iPhone Duo mode map

Use **ArrangementView** + **reservedRegion** for layout. Use **onHingeChange** only for interaction effects (timers), not layout.

| Mode | Display | App layout |
| --- | --- | --- |
| Closed | 5.4″ outer | Compact charting: large grade pad, next stone, mini score |
| Open landscape | 7.6″ inner flat | Split: shot entry \| scoreboard + timeline |
| Open portrait | 7.6″ inner flat | Entry above; log + board below |
| Book (partial) | Inner folded | Controls off crease; entry one side, board/log other |
| Tabletop (~90°) | Inner folded | Top: scoreboard. Bottom: timer + grade (hands-free) |
| Tent | Outer out | Large scoreboard + current end for rink-side view |

**Primary pattern:** Live Game = `ArrangementView` with `.split` — Shot Entry (primary) + Scoreboard/Log (secondary).

---

## 7. Screen inventory

- Home — resume, new game, teams, recents
- Teams — list / detail / edit roster
- New Game — format wizard, charting scope, hammer / MD setup
- Live Chart — type, turn, grade, timers; respects my-team vs both
- Scoreboard — ends grid + totals (always both teams)
- End Review — shots this end + enter score
- Game Summary — player %, family %, timing for charted team(s)
- Settings — default ends, default charting scope, grade tips, haptics

---

## 8. Tech approach

- SwiftUI app targeting **iOS 27+** (Duo APIs)
- SwiftData persistence
- Haptics on grade commit & timer marks
- Duo: `ArrangementView`, `reservedRegion`, multi-scene (outer vs inner)
- Native Duo builds require Xcode on macOS / Xcode Cloud

---

## 9. Build phases

1. **Foundation** — models (incl. chartingScope), sample data, navigation; fours vs MD sequencing
2. **Charting** — live entry for my-team & both modes, undo, timers, end scores; outer-display speed
3. **Scoreboard & stats** — board + percentages scoped to charted teams; X / blank-end edge cases
4. **Duo layouts** — ArrangementView Live Game; tent scoreboard
5. **Polish** — empty/error states, haptics, README, hinge previews

---

## 10. Open decisions (recommendations)

| Topic | Recommendation |
| --- | --- |
| Bonus grades 5–6 | Omit in v1 (current CURLIT: no bonus). Keep 0–4 + X. |
| Charting scope | **Decided:** My team only **or** both teams (see §4). Default at start: My team only (faster for a playing teammate); both available for dedicated charting. |
| Opponent roster | Optional names; else Opp Lead/Second/… placeholders |
| Lineup changes | Manual override of thrower / stone# |
| Visual design | Ice-rink: deep slate, house-ring accents, high-contrast grade controls |

---

## Next step

Approve (or adjust open decisions), then scaffold SwiftUI + SwiftData and implement Phases 1–2 (live charting loop).

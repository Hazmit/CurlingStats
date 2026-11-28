import Foundation
import SwiftData

/// Builds delivery order and advances ends for fours and mixed doubles.
enum GameEngine {

    struct DeliverySlot: Equatable {
        var deliveryIndex: Int
        var stoneNumber: Int
        var teamIsHome: Bool
        var player: LineupPlayer
    }

    // MARK: - Lineup helpers

    static func defaultLineup(for format: GameFormat, team: Team?, teamName: String, isOpponent: Bool) -> [LineupPlayer] {
        if let team, !team.sortedPlayers.isEmpty {
            return snapshotLineup(from: team, format: format)
        }
        return placeholderLineup(format: format, teamName: teamName, isOpponent: isOpponent)
    }

    static func snapshotLineup(from team: Team, format: GameFormat) -> [LineupPlayer] {
        let players = team.sortedPlayers
        switch format {
        case .fours:
            let order = PlayerPosition.foursOrder()
            var result: [LineupPlayer] = []
            for (idx, position) in order.enumerated() {
                if let match = players.first(where: { $0.preferredPosition == position }) {
                    result.append(LineupPlayer(player: match))
                } else if idx < players.count {
                    let existing = players[idx]
                    result.append(LineupPlayer(id: existing.id, name: existing.name, position: position))
                } else {
                    result.append(LineupPlayer(name: "\(team.name) \(position.displayName)", position: position))
                }
            }
            return result
        case .mixedDoubles:
            let a = players.first { $0.preferredPosition == .mixedA } ?? players.first
            let b = players.first { $0.preferredPosition == .mixedB } ?? players.dropFirst().first
            return [
                LineupPlayer(
                    id: a?.id ?? UUID(),
                    name: a?.name ?? "\(team.name) A",
                    position: .mixedA
                ),
                LineupPlayer(
                    id: b?.id ?? UUID(),
                    name: b?.name ?? "\(team.name) B",
                    position: .mixedB
                ),
            ]
        }
    }

    static func placeholderLineup(format: GameFormat, teamName: String, isOpponent: Bool) -> [LineupPlayer] {
        let prefix = isOpponent ? "Opp" : teamName
        switch format {
        case .fours:
            return PlayerPosition.foursOrder().map {
                LineupPlayer(name: "\(prefix) \($0.displayName)", position: $0)
            }
        case .mixedDoubles:
            return [
                LineupPlayer(name: "\(prefix) A", position: .mixedA),
                LineupPlayer(name: "\(prefix) B", position: .mixedB),
            ]
        }
    }

    // MARK: - Delivery sequence

    /// Absolute delivery order for one end (home/away alternating).
    /// Fours: without hammer throws first. Mixed doubles: same — team without last stone delivers first.
    static func deliverySlots(
        format: GameFormat,
        hammerIsHome: Bool,
        homeLineup: [LineupPlayer],
        awayLineup: [LineupPlayer]
    ) -> [DeliverySlot] {
        let firstIsHome = !hammerIsHome
        var slots: [DeliverySlot] = []
        let stonesPerTeam = format.stonesPerTeamPerEnd

        for stone in 1...stonesPerTeam {
            let homePlayer = thrower(format: format, stoneNumber: stone, lineup: homeLineup)
            let awayPlayer = thrower(format: format, stoneNumber: stone, lineup: awayLineup)

            if firstIsHome {
                slots.append(DeliverySlot(deliveryIndex: slots.count, stoneNumber: stone, teamIsHome: true, player: homePlayer))
                slots.append(DeliverySlot(deliveryIndex: slots.count, stoneNumber: stone, teamIsHome: false, player: awayPlayer))
            } else {
                slots.append(DeliverySlot(deliveryIndex: slots.count, stoneNumber: stone, teamIsHome: false, player: awayPlayer))
                slots.append(DeliverySlot(deliveryIndex: slots.count, stoneNumber: stone, teamIsHome: true, player: homePlayer))
            }
        }
        return slots
    }

    static func thrower(format: GameFormat, stoneNumber: Int, lineup: [LineupPlayer]) -> LineupPlayer {
        switch format {
        case .fours:
            // Stones 1-2 lead, 3-4 second, 5-6 third, 7-8 skip
            let index = min((stoneNumber - 1) / 2, max(lineup.count - 1, 0))
            if lineup.indices.contains(index) {
                return lineup[index]
            }
            return LineupPlayer(name: "Unknown", position: .lead)
        case .mixedDoubles:
            // Stone 1 & 5: mixedA; 2-4: mixedB
            let wantsA = stoneNumber == 1 || stoneNumber == 5
            if wantsA {
                return lineup.first { $0.position == .mixedA } ?? lineup.first
                    ?? LineupPlayer(name: "A", position: .mixedA)
            }
            return lineup.first { $0.position == .mixedB } ?? lineup.dropFirst().first
                ?? LineupPlayer(name: "B", position: .mixedB)
        }
    }

    // MARK: - Game mutations

    @MainActor
    static func startEnd(
        game: Game,
        number: Int,
        hammerIsHome: Bool,
        mixedPlacement: MixedPlacement? = nil,
        context: ModelContext
    ) -> EndRecord {
        let end = EndRecord(number: number, hammerIsHome: hammerIsHome, mixedPlacement: mixedPlacement)
        end.game = game
        game.ends.append(end)

        let slots = deliverySlots(
            format: game.format,
            hammerIsHome: hammerIsHome,
            homeLineup: game.homeLineup,
            awayLineup: game.awayLineup
        )

        for slot in slots {
            let charted = game.shouldChart(isHome: slot.teamIsHome)
            let shot = Shot(
                deliveryIndex: slot.deliveryIndex,
                stoneNumber: slot.stoneNumber,
                teamIsHome: slot.teamIsHome,
                playerID: slot.player.id,
                playerName: slot.player.name,
                isCharted: charted
            )
            shot.end = end
            shot.game = game
            end.shots.append(shot)
            game.shots.append(shot)
        }

        context.insert(end)
        // If the other team throws first, move straight to our first stone.
        autoSkipUncharted(in: end)
        return end
    }

    /// The next stone the user needs to chart. Stones from a team that isn't being charted
    /// are never actionable; they are settled automatically by `autoSkipUncharted`.
    static func nextActionableShot(in end: EndRecord, game: Game) -> Shot? {
        end.sortedShots.first { $0.isCharted && !$0.isResolved }
    }

    /// Settles uncharted stones (e.g. the opponent's in "My team only" mode) so play flows
    /// straight from one charted stone to the next. Stops at the first charted stone still
    /// waiting to be graded; if none remain, every trailing uncharted stone is settled too.
    @MainActor
    static func autoSkipUncharted(in end: EndRecord) {
        for shot in end.sortedShots where !shot.isResolved {
            if shot.isCharted { break }
            skipUncharted(shot)
        }
    }

    /// Marks an uncharted stone as delivered without grading it.
    @MainActor
    static func skipUncharted(_ shot: Shot) {
        guard !shot.isCharted else { return }
        shot.notes = shot.notes ?? "Delivered"
        shot.recordedAt = .now
        // Mark complete by setting excluded-like sentinel without counting in stats
        shot.gradeRaw = ShotGrade.excluded.rawValue
        shot.shotTypeRaw = ShotType.throwThrough.rawValue
    }

    @MainActor
    static func recordShot(
        _ shot: Shot,
        type: ShotType,
        turn: TurnHandle,
        grade: ShotGrade,
        splitSeconds: Double?,
        hogToHogSeconds: Double?,
        notes: String?
    ) {
        shot.isCharted = true
        shot.shotType = type
        shot.turn = turn
        shot.grade = grade
        shot.splitSeconds = splitSeconds
        shot.hogToHogSeconds = hogToHogSeconds
        if let note = normalizedNote(notes) {
            shot.notes = note
        }
        shot.recordedAt = .now
    }

    /// Corrects a stone that was already charted (in any end). Only the grade-related details
    /// change; the stone's place in the delivery order and its player stay as they were.
    @MainActor
    static func updateRecordedShot(
        _ shot: Shot,
        type: ShotType,
        turn: TurnHandle,
        grade: ShotGrade,
        splitSeconds: Double?,
        hogToHogSeconds: Double?,
        notes: String?
    ) {
        guard shot.isCharted, shot.isResolved else { return }
        // Same rule as when charting: an excluded stone is stored as a throw-through.
        shot.shotType = grade == .excluded ? .throwThrough : type
        shot.turn = turn
        shot.grade = grade
        shot.splitSeconds = splitSeconds
        shot.hogToHogSeconds = hogToHogSeconds
        // An empty note clears it.
        shot.notes = normalizedNote(notes)
    }

    static let maxNoteLength = 500

    /// Trims a note and caps its length; blank means "no note".
    static func normalizedNote(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(maxNoteLength))
    }

    @MainActor
    static func undoLastResolvedShot(in end: EndRecord) -> Shot? {
        let shots = end.sortedShots
        // Undo targets the last stone the user actually charted. Auto-settled uncharted stones
        // are skipped over (and reopened if they came after it) so undo never gets stuck on them.
        guard let last = shots.last(where: { $0.isCharted && $0.isResolved }) else { return nil }
        clearResult(of: last)
        for shot in shots where shot.deliveryIndex > last.deliveryIndex && !shot.isCharted && shot.isResolved {
            clearResult(of: shot)
        }
        return last
    }

    private static func clearResult(of shot: Shot) {
        shot.shotTypeRaw = nil
        shot.turnRaw = nil
        shot.gradeRaw = nil
        shot.splitSeconds = nil
        shot.hogToHogSeconds = nil
        shot.notes = nil
        shot.housePositionJSON = nil
    }

    @MainActor
    static func completeEnd(
        _ end: EndRecord,
        homeScore: Int,
        awayScore: Int,
        game: Game,
        context: ModelContext
    ) {
        end.homeScore = homeScore
        end.awayScore = awayScore
        end.isComplete = true

        let nextHammerIsHome = hammerAfter(end)

        if end.number >= game.endsScheduled {
            // Extra end if tied
            if game.homeTotal == game.awayTotal {
                _ = startEnd(game: game, number: end.number + 1, hammerIsHome: nextHammerIsHome, context: context)
            } else {
                game.status = .completed
                game.completedAt = .now
            }
        } else {
            _ = startEnd(game: game, number: end.number + 1, hammerIsHome: nextHammerIsHome, context: context)
        }
    }

    // MARK: - Mixed doubles setup

    /// Sets how the positioned stones are placed for `end`: the standard centre-line setup or a Power Play.
    /// `calledByHome` is the team spending its Power Play. Returns false if that team has already used
    /// it or the end can't have one (extra ends), in which case nothing changes.
    ///
    /// Positions already saved in this end follow the change, except stones the user has since moved.
    @MainActor
    @discardableResult
    static func setMixedSetup(
        _ placement: MixedPlacement,
        calledByHome: Bool?,
        for end: EndRecord,
        game: Game
    ) -> Bool {
        guard game.format == .mixedDoubles else { return false }
        let callerIsHome = calledByHome ?? end.hammerIsHome
        if placement.isPowerPlay, !game.canUsePowerPlay(isHome: callerIsHome, in: end) { return false }

        let old = HouseLogic.setupRocks(for: end)
        end.mixedPlacement = placement
        end.powerPlayUsedByHome = placement.isPowerPlay && callerIsHome
        end.powerPlayUsedByAway = placement.isPowerPlay && !callerIsHome
        syncPowerPlayAvailability(game)
        HouseLogic.remapSavedPositions(in: end, from: old, to: HouseLogic.setupRocks(for: end))
        return true
    }

    /// Changes which guard marker the sheet uses, and which side of it the guard sits. Applies to the
    /// whole game; positions saved in `end` follow the change.
    @MainActor
    static func setGuardPlacement(point: Int, inFront: Bool, for end: EndRecord, game: Game) {
        guard game.format == .mixedDoubles else { return }
        let old = HouseLogic.setupRocks(for: end)
        game.mixedGuardPoint = point
        game.mixedGuardInFront = inFront
        HouseLogic.remapSavedPositions(in: end, from: old, to: HouseLogic.setupRocks(for: end))
    }

    @MainActor
    static func syncPowerPlayAvailability(_ game: Game) {
        guard game.format == .mixedDoubles else { return }
        game.homePowerPlayAvailable = !game.hasUsedPowerPlay(isHome: true)
        game.awayPowerPlayAvailable = !game.hasUsedPowerPlay(isHome: false)
    }

    /// Hammer for the end after `end`: the scoring team gives it up, a blank end keeps it.
    static func hammerAfter(_ end: EndRecord) -> Bool {
        let home = end.displayHomeScore
        let away = end.displayAwayScore
        if home == 0 && away == 0 {
            return end.hammerIsHome
        }
        return home == 0
    }

    /// Corrects the score of an already-completed end (e.g. a mistake at end of the end).
    ///
    /// Knock-on effects are applied only where nothing has been charted yet, so recorded shots
    /// are never discarded:
    /// - The next end's hammer (and so its throwing order) follows the corrected score.
    /// - Whether the game needs an extra end, or is finished, is re-evaluated.
    @MainActor
    static func updateEndScore(
        _ end: EndRecord,
        homeScore: Int,
        awayScore: Int,
        game: Game,
        context: ModelContext
    ) {
        guard end.isComplete else { return }
        end.homeScore = homeScore
        end.awayScore = awayScore

        // Later ends' hammer follows the corrected score (charted results are kept).
        realignHammer(in: game)

        reconcileGameResult(game: game, context: context)
    }

    /// An end can be safely re-ordered while nothing has been scored or charted in it.
    private static func canRebuild(_ end: EndRecord) -> Bool {
        !end.isComplete
            && !end.hasScoreEntered
            && !end.shots.contains { $0.isCharted && $0.isResolved }
    }

    /// Sets who has hammer in the first end, then carries that through every later end using
    /// the scores already entered (the scoring team gives hammer up; a blank end keeps it).
    ///
    /// Nothing that was charted is lost: every stone keeps its team, player, stone number and
    /// result. Only the order the two teams throw in changes.
    @MainActor
    static func setFirstEndHammer(isHome: Bool, game: Game) {
        game.initialHammerIsHome = isHome
        realignHammer(in: game)
    }

    /// Walks the ends in order and re-deals any end whose hammer no longer matches the
    /// first-end hammer plus the scores before it.
    @MainActor
    static func realignHammer(in game: Game) {
        var expected = game.initialHammerIsHome
        for end in game.sortedEnds {
            if end.hammerIsHome != expected {
                redeal(end, hammerIsHome: expected, game: game)
            }
            expected = hammerAfter(end)
        }
    }

    /// Changes which team throws first in an end without touching what was recorded: each
    /// stone is matched by (team, stone number) to its new place in the order.
    @MainActor
    private static func redeal(_ end: EndRecord, hammerIsHome: Bool, game: Game) {
        // Mixed doubles: the positioned stones swap owners (guard vs house) when the hammer changes.
        let oldSetup = HouseLogic.setupRocks(for: end)
        end.hammerIsHome = hammerIsHome
        HouseLogic.remapSavedPositions(in: end, from: oldSetup, to: HouseLogic.setupRocks(for: end))
        let slots = deliverySlots(
            format: game.format,
            hammerIsHome: hammerIsHome,
            homeLineup: game.homeLineup,
            awayLineup: game.awayLineup
        )
        for shot in end.shots {
            if let slot = slots.first(where: { $0.teamIsHome == shot.teamIsHome && $0.stoneNumber == shot.stoneNumber }) {
                shot.deliveryIndex = slot.deliveryIndex
            }
        }
        // The other team may now throw first; settle its stones so play lands on ours.
        autoSkipUncharted(in: end)
    }

    /// After a score correction, make sure the game has an extra end exactly when it's tied
    /// after the scheduled ends.
    @MainActor
    private static func reconcileGameResult(game: Game, context: ModelContext) {
        guard let last = game.sortedEnds.last else { return }
        let tied = game.homeTotal == game.awayTotal

        if last.isComplete {
            guard last.number >= game.endsScheduled else { return }
            if tied {
                _ = startEnd(game: game, number: last.number + 1, hammerIsHome: hammerAfter(last), context: context)
                game.status = .inProgress
                game.completedAt = nil
            } else {
                game.status = .completed
                game.completedAt = game.completedAt ?? .now
            }
        } else if last.number > game.endsScheduled, !tied, canRebuild(last) {
            // The extra end is no longer needed.
            game.ends.removeAll { $0.id == last.id }
            context.delete(last)
            game.status = .completed
            game.completedAt = game.completedAt ?? .now
        }
    }

    @MainActor
    static func createGame(
        format: GameFormat,
        endsScheduled: Int,
        sheetName: String,
        chartingScope: ChartingScope,
        chartedSideIsHome: Bool,
        homeTeam: Team,
        awayTeamName: String,
        awayTeam: Team?,
        awayColor: TeamColorToken,
        initialHammerIsHome: Bool,
        mixedPlacement: MixedPlacement?,
        context: ModelContext
    ) -> Game {
        let homeLineup = snapshotLineup(from: homeTeam, format: format)
        let awayLineup = defaultLineup(
            for: format,
            team: awayTeam,
            teamName: awayTeamName,
            isOpponent: true
        )

        let game = Game(
            format: format,
            endsScheduled: endsScheduled,
            sheetName: sheetName,
            chartingScope: chartingScope,
            chartedSideIsHome: chartedSideIsHome,
            homeTeam: homeTeam,
            awayTeamName: awayTeamName,
            awayTeam: awayTeam,
            awayColor: awayColor,
            initialHammerIsHome: initialHammerIsHome,
            homeLineup: homeLineup,
            awayLineup: awayLineup
        )
        context.insert(game)
        _ = startEnd(
            game: game,
            number: 1,
            hammerIsHome: initialHammerIsHome,
            mixedPlacement: format == .mixedDoubles ? (mixedPlacement ?? .positionA) : nil,
            context: context
        )
        return game
    }
}

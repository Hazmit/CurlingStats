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
        return end
    }

    static func nextActionableShot(in end: EndRecord, game: Game) -> Shot? {
        end.sortedShots.first { !$0.isResolved }
    }

    /// For my-team mode: skip an uncharted opponent stone without grading.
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
        if let notes, !notes.isEmpty {
            shot.notes = notes
        }
        shot.recordedAt = .now
    }

    @MainActor
    static func undoLastResolvedShot(in end: EndRecord) -> Shot? {
        guard let last = end.sortedShots.reversed().first(where: \.isResolved) else { return nil }
        last.shotTypeRaw = nil
        last.turnRaw = nil
        last.gradeRaw = nil
        last.splitSeconds = nil
        last.hogToHogSeconds = nil
        last.notes = nil
        return last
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

        // Hammer: scoring team gives up hammer; blank keeps hammer
        let nextHammerIsHome: Bool
        if homeScore == 0 && awayScore == 0 {
            nextHammerIsHome = end.hammerIsHome
        } else if homeScore > 0 {
            nextHammerIsHome = false
        } else {
            nextHammerIsHome = true
        }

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

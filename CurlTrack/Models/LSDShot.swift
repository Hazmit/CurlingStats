import Foundation
import SwiftData

/// How an LSD distance is entered and shown. Distances are always stored in centimetres.
enum LSDUnit: String, CaseIterable, Identifiable, Codable {
    case centimeters
    case inches

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .centimeters: return "cm"
        case .inches: return "in"
        }
    }

    var displayName: String {
        switch self {
        case .centimeters: return "Centimetres"
        case .inches: return "Inches"
        }
    }

    static let centimetersPerInch = 2.54

    /// Converts a value typed in this unit to centimetres.
    func toCentimeters(_ value: Double) -> Double {
        switch self {
        case .centimeters: return value
        case .inches: return value * Self.centimetersPerInch
        }
    }

    /// Converts centimetres to this unit.
    func fromCentimeters(_ cm: Double) -> Double {
        switch self {
        case .centimeters: return cm
        case .inches: return cm / Self.centimetersPerInch
        }
    }

    func format(centimeters cm: Double) -> String {
        String(format: "%.1f %@", fromCentimeters(cm), symbol)
    }
}

/// A Last Shot Draw: one stone thrown toward the button before the game, measured by its
/// distance from the centre. Used to decide who has hammer in the first end.
@Model
final class LSDShot {
    var id: UUID
    var distanceCentimeters: Double
    var teamIsHome: Bool
    /// Nil when the thrower was typed in rather than picked from the lineup.
    var playerID: UUID?
    var playerName: String
    var recordedAt: Date

    var game: Game?

    init(distanceCentimeters: Double, teamIsHome: Bool, playerID: UUID?, playerName: String) {
        self.id = UUID()
        self.distanceCentimeters = distanceCentimeters
        self.teamIsHome = teamIsHome
        self.playerID = playerID
        self.playerName = playerName
        self.recordedAt = .now
    }
}

extension Game {
    /// LSD stones, nearest to the button first.
    var sortedLSDShots: [LSDShot] {
        lsdShots.sorted {
            if $0.distanceCentimeters != $1.distanceCentimeters {
                return $0.distanceCentimeters < $1.distanceCentimeters
            }
            return $0.recordedAt < $1.recordedAt
        }
    }

    /// The team's closest LSD stone.
    func bestLSD(isHome: Bool) -> LSDShot? {
        sortedLSDShots.first { $0.teamIsHome == isHome }
    }

    /// The team that should have first-end hammer by LSD: whoever has the closest stone,
    /// comparing each team's best. Nil until both teams have one, or if they are exactly level.
    var lsdHammerWinnerIsHome: Bool? {
        guard let home = bestLSD(isHome: true), let away = bestLSD(isHome: false) else { return nil }
        if home.distanceCentimeters == away.distanceCentimeters { return nil }
        return home.distanceCentimeters < away.distanceCentimeters
    }
}

enum LSDService {
    static let maxDistanceCentimeters = 1000.0
    static let maxPlayerNameLength = 40

    /// Parses a typed distance (accepts a decimal comma) and converts it to centimetres.
    /// Returns nil for empty, non-numeric, negative, or implausibly large values.
    static func centimeters(fromText text: String, unit: LSDUnit) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value.isFinite, value >= 0 else { return nil }
        let cm = unit.toCentimeters(value)
        guard cm <= maxDistanceCentimeters else { return nil }
        return cm
    }

    /// Cleans a typed thrower name; blank is not allowed.
    static func normalizedName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(maxPlayerNameLength))
    }

    @MainActor
    @discardableResult
    static func add(
        to game: Game,
        distanceCentimeters: Double,
        teamIsHome: Bool,
        playerID: UUID?,
        playerName: String,
        context: ModelContext
    ) -> LSDShot {
        let shot = LSDShot(
            distanceCentimeters: distanceCentimeters,
            teamIsHome: teamIsHome,
            playerID: playerID,
            playerName: playerName
        )
        shot.game = game
        game.lsdShots.append(shot)
        context.insert(shot)
        return shot
    }

    @MainActor
    static func update(
        _ shot: LSDShot,
        distanceCentimeters: Double,
        teamIsHome: Bool,
        playerID: UUID?,
        playerName: String
    ) {
        shot.distanceCentimeters = distanceCentimeters
        shot.teamIsHome = teamIsHome
        shot.playerID = playerID
        shot.playerName = playerName
    }

    @MainActor
    static func delete(_ shot: LSDShot, from game: Game, context: ModelContext) {
        game.lsdShots.removeAll { $0.id == shot.id }
        context.delete(shot)
    }
}

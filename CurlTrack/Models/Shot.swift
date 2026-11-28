import Foundation
import SwiftData

@Model
final class Shot {
    var id: UUID
    var deliveryIndex: Int
    var stoneNumber: Int
    var teamIsHome: Bool
    var playerID: UUID?
    var playerName: String
    var shotTypeRaw: String?
    var turnRaw: String?
    var gradeRaw: String?
    var splitSeconds: Double?
    var hogToHogSeconds: Double?
    var notes: String?
    /// JSON-encoded `HousePosition`: the house after this shot and where the broom was held.
    var housePositionJSON: Data?
    var isCharted: Bool
    var recordedAt: Date

    var end: EndRecord?
    var game: Game?

    init(
        deliveryIndex: Int,
        stoneNumber: Int,
        teamIsHome: Bool,
        playerID: UUID?,
        playerName: String,
        isCharted: Bool
    ) {
        self.id = UUID()
        self.deliveryIndex = deliveryIndex
        self.stoneNumber = stoneNumber
        self.teamIsHome = teamIsHome
        self.playerID = playerID
        self.playerName = playerName
        self.shotTypeRaw = nil
        self.turnRaw = nil
        self.gradeRaw = nil
        self.splitSeconds = nil
        self.hogToHogSeconds = nil
        self.notes = nil
        self.housePositionJSON = nil
        self.isCharted = isCharted
        self.recordedAt = .now
    }

    var shotType: ShotType? {
        get {
            guard let shotTypeRaw else { return nil }
            return ShotType(rawValue: shotTypeRaw)
        }
        set { shotTypeRaw = newValue?.rawValue }
    }

    var turn: TurnHandle? {
        get {
            guard let turnRaw else { return nil }
            return TurnHandle(rawValue: turnRaw)
        }
        set { turnRaw = newValue?.rawValue }
    }

    var grade: ShotGrade? {
        get {
            guard let gradeRaw else { return nil }
            return ShotGrade(rawValue: gradeRaw)
        }
        set { gradeRaw = newValue?.rawValue }
    }

    /// Charted shots need type, turn, and grade. Uncharted (skipped) shots are resolved once marked delivered.
    var isResolved: Bool {
        if isCharted {
            return shotType != nil && turn != nil && grade != nil
        }
        return gradeRaw != nil
    }
}

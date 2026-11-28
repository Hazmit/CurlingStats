import Foundation
import SwiftUI

enum GameFormat: String, Codable, CaseIterable, Identifiable {
    case fours
    case mixedDoubles

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fours: return "Fours"
        case .mixedDoubles: return "Mixed Doubles"
        }
    }

    var defaultEnds: Int {
        switch self {
        case .fours: return 8
        case .mixedDoubles: return 8
        }
    }

    var stonesPerTeamPerEnd: Int {
        switch self {
        case .fours: return 8
        case .mixedDoubles: return 5
        }
    }

    var playerSlots: Int {
        switch self {
        case .fours: return 4
        case .mixedDoubles: return 2
        }
    }
}

enum PlayerPosition: String, Codable, CaseIterable, Identifiable {
    case lead
    case second
    case third
    case skip
    case alternate
    case mixedA
    case mixedB

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lead: return "Lead"
        case .second: return "Second"
        case .third: return "Third / Vice"
        case .skip: return "Skip"
        case .alternate: return "Alternate"
        case .mixedA: return "Throws 1 & 5"
        case .mixedB: return "Throws 2–4"
        }
    }

    static func foursOrder() -> [PlayerPosition] {
        [.lead, .second, .third, .skip]
    }
}

enum ChartingScope: String, Codable, CaseIterable, Identifiable {
    case myTeam
    case bothTeams

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .myTeam: return "My team only"
        case .bothTeams: return "Both teams"
        }
    }

    var detail: String {
        switch self {
        case .myTeam:
            return "Grade your stones. Opponent deliveries stay in sequence but aren’t graded."
        case .bothTeams:
            return "Grade every stone for both sides."
        }
    }
}

enum GameStatus: String, Codable {
    case setup
    case inProgress
    case completed
}

enum ShotFamily: String, Codable, CaseIterable {
    case draw
    case hit
    case other

    var displayName: String {
        switch self {
        case .draw: return "Draw"
        case .hit: return "Hit"
        case .other: return "Other"
        }
    }
}

enum ShotType: String, Codable, CaseIterable, Identifiable {
    case draw
    case guardShot
    case front
    case freeze
    case raise
    case wick
    case takeout
    case hitAndRoll
    case clear
    case doubleTakeout
    case promotion
    case inOff
    case throwThrough

    var id: String { rawValue }

    var code: String {
        switch self {
        case .draw: return "D"
        case .guardShot: return "G"
        case .front: return "F"
        case .freeze: return "Z"
        case .raise: return "R"
        case .wick: return "W"
        case .takeout: return "T"
        case .hitAndRoll: return "H"
        case .clear: return "C"
        case .doubleTakeout: return "S"
        case .promotion: return "P"
        case .inOff: return "I"
        case .throwThrough: return "X"
        }
    }

    var displayName: String {
        switch self {
        case .draw: return "Draw"
        case .guardShot: return "Guard"
        case .front: return "Front / Free Guard"
        case .freeze: return "Freeze"
        case .raise: return "Raise / Tap"
        case .wick: return "Wick"
        case .takeout: return "Takeout"
        case .hitAndRoll: return "Hit & Roll"
        case .clear: return "Clear / Peel"
        case .doubleTakeout: return "Double"
        case .promotion: return "Promotion"
        case .inOff: return "In-Off"
        case .throwThrough: return "Throw-through"
        }
    }

    var family: ShotFamily {
        switch self {
        case .draw, .guardShot, .front, .freeze, .raise, .wick:
            return .draw
        case .takeout, .hitAndRoll, .clear, .doubleTakeout, .promotion, .inOff:
            return .hit
        case .throwThrough:
            return .other
        }
    }

    static var chartable: [ShotType] {
        allCases.filter { $0 != .throwThrough }
    }
}

/// Which way the handle turns, as seen from above. Clockwise/counter-clockwise reads the same
/// for left- and right-handed throwers, unlike in-turn/out-turn.
enum TurnHandle: String, Codable, CaseIterable, Identifiable {
    // The stored values are the original "inTurn"/"outTurn" strings so games saved before the
    // rename still load. In-turn was recorded as clockwise, so the meaning is unchanged.
    case clockwise = "inTurn"
    case counterClockwise = "outTurn"

    var id: String { rawValue }

    var code: String {
        switch self {
        case .clockwise: return "CW"
        case .counterClockwise: return "CCW"
        }
    }

    var displayName: String {
        switch self {
        case .clockwise: return "Clockwise"
        case .counterClockwise: return "Counter-clockwise"
        }
    }
}

enum ShotGrade: String, Codable, CaseIterable, Identifiable {
    case four
    case three
    case two
    case one
    case zero
    case excluded

    var id: String { rawValue }

    var points: Int? {
        switch self {
        case .four: return 4
        case .three: return 3
        case .two: return 2
        case .one: return 1
        case .zero: return 0
        case .excluded: return nil
        }
    }

    var label: String {
        switch self {
        case .four: return "4"
        case .three: return "3"
        case .two: return "2"
        case .one: return "1"
        case .zero: return "0"
        case .excluded: return "X"
        }
    }

    var detail: String {
        switch self {
        case .four: return "100%"
        case .three: return "75%"
        case .two: return "50%"
        case .one: return "25%"
        case .zero: return "Miss"
        case .excluded: return "Excluded"
        }
    }

    static var numeric: [ShotGrade] {
        [.four, .three, .two, .one, .zero]
    }
}

/// How the two "positioned" stones are set up at the start of a mixed doubles end.
/// `positionA` (and `positionB`, kept so older saved games still load) mean the standard centre-line
/// setup: the guard in Position A and the house stone in Position B.
enum MixedPlacement: String, Codable, CaseIterable, Identifiable {
    case positionA
    case positionB
    case powerPlayLeft
    case powerPlayRight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .positionA, .positionB: return "Standard (centre line)"
        case .powerPlayLeft: return "Power Play — left"
        case .powerPlayRight: return "Power Play — right"
        }
    }

    var isPowerPlay: Bool {
        self == .powerPlayLeft || self == .powerPlayRight
    }

    /// -1 for the left side of the board, +1 for the right; nil for the standard setup.
    var powerPlaySide: Int? {
        switch self {
        case .powerPlayLeft: return -1
        case .powerPlayRight: return 1
        case .positionA, .positionB: return nil
        }
    }

    /// The choices offered when setting up an end.
    static let setupChoices: [MixedPlacement] = [.positionA, .powerPlayLeft, .powerPlayRight]
}

enum TeamSide: String, Codable {
    case home
    case away
}

struct TeamColorToken: Codable, Hashable {
    var name: String
    var red: Double
    var green: Double
    var blue: Double

    var color: Color {
        Color(red: red, green: green, blue: blue)
    }

    static let redRock = TeamColorToken(name: "Red", red: 0.78, green: 0.18, blue: 0.18)
    static let yellowRock = TeamColorToken(name: "Yellow", red: 0.92, green: 0.72, blue: 0.12)
    static let blueIce = TeamColorToken(name: "Blue", red: 0.22, green: 0.42, blue: 0.72)
    static let slate = TeamColorToken(name: "Slate", red: 0.28, green: 0.34, blue: 0.40)

    static let presets: [TeamColorToken] = [.redRock, .yellowRock, .blueIce, .slate]
}

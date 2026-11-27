import Foundation
import SwiftData
import SwiftUI

@Model
final class Team {
    var id: UUID
    var name: String
    var colorName: String
    var colorRed: Double
    var colorGreen: Double
    var colorBlue: Double
    var formatPreferenceRaw: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Player.team)
    var players: [Player]

    init(
        name: String,
        color: TeamColorToken = .redRock,
        formatPreference: GameFormat = .fours,
        players: [Player] = []
    ) {
        self.id = UUID()
        self.name = name
        self.colorName = color.name
        self.colorRed = color.red
        self.colorGreen = color.green
        self.colorBlue = color.blue
        self.formatPreferenceRaw = formatPreference.rawValue
        self.createdAt = .now
        self.players = players
    }

    var formatPreference: GameFormat {
        get { GameFormat(rawValue: formatPreferenceRaw) ?? .fours }
        set { formatPreferenceRaw = newValue.rawValue }
    }

    var colorToken: TeamColorToken {
        get {
            TeamColorToken(
                name: colorName,
                red: colorRed,
                green: colorGreen,
                blue: colorBlue
            )
        }
        set {
            colorName = newValue.name
            colorRed = newValue.red
            colorGreen = newValue.green
            colorBlue = newValue.blue
        }
    }

    var color: Color { colorToken.color }

    var sortedPlayers: [Player] {
        players.sorted { $0.sortOrder < $1.sortOrder }
    }

    func player(for position: PlayerPosition) -> Player? {
        sortedPlayers.first { $0.preferredPosition == position }
    }
}

import Foundation
import SwiftData

@Model
final class Player {
    var id: UUID
    var name: String
    var preferredPositionRaw: String
    var sortOrder: Int
    var createdAt: Date

    var team: Team?

    init(
        name: String,
        preferredPosition: PlayerPosition,
        sortOrder: Int = 0
    ) {
        self.id = UUID()
        self.name = name
        self.preferredPositionRaw = preferredPosition.rawValue
        self.sortOrder = sortOrder
        self.createdAt = .now
    }

    var preferredPosition: PlayerPosition {
        get { PlayerPosition(rawValue: preferredPositionRaw) ?? .lead }
        set { preferredPositionRaw = newValue.rawValue }
    }
}

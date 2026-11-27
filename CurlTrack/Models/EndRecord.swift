import Foundation
import SwiftData

@Model
final class EndRecord {
    var id: UUID
    var number: Int
    var hammerIsHome: Bool
    var homeScore: Int?
    var awayScore: Int?
    var mixedPlacementRaw: String?
    var powerPlayUsedByHome: Bool
    var powerPlayUsedByAway: Bool
    var isComplete: Bool

    var game: Game?

    @Relationship(deleteRule: .cascade, inverse: \Shot.end)
    var shots: [Shot]

    init(
        number: Int,
        hammerIsHome: Bool,
        mixedPlacement: MixedPlacement? = nil
    ) {
        self.id = UUID()
        self.number = number
        self.hammerIsHome = hammerIsHome
        self.homeScore = nil
        self.awayScore = nil
        self.mixedPlacementRaw = mixedPlacement?.rawValue
        self.powerPlayUsedByHome = false
        self.powerPlayUsedByAway = false
        self.isComplete = false
        self.shots = []
    }

    var mixedPlacement: MixedPlacement? {
        get {
            guard let mixedPlacementRaw else { return nil }
            return MixedPlacement(rawValue: mixedPlacementRaw)
        }
        set { mixedPlacementRaw = newValue?.rawValue }
    }

    var sortedShots: [Shot] {
        shots.sorted { $0.deliveryIndex < $1.deliveryIndex }
    }

    var hasScoreEntered: Bool {
        homeScore != nil || awayScore != nil
    }

    var displayHomeScore: Int { homeScore ?? 0 }
    var displayAwayScore: Int { awayScore ?? 0 }
}

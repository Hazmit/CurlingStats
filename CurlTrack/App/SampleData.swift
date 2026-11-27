import Foundation
import SwiftData

enum SampleData {
    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<Team>()
        let existing = (try? context.fetch(descriptor)) ?? []
        guard existing.isEmpty else { return }

        let home = Team(name: "North End", color: .redRock, formatPreference: .fours)
        home.players = [
            Player(name: "Alex Chen", preferredPosition: .lead, sortOrder: 0),
            Player(name: "Sam Rivera", preferredPosition: .second, sortOrder: 1),
            Player(name: "Jordan Blake", preferredPosition: .third, sortOrder: 2),
            Player(name: "Casey Morgan", preferredPosition: .skip, sortOrder: 3),
        ]

        let doubles = Team(name: "Twin Sheet", color: .blueIce, formatPreference: .mixedDoubles)
        doubles.players = [
            Player(name: "Riley Fox", preferredPosition: .mixedA, sortOrder: 0),
            Player(name: "Quinn Hayes", preferredPosition: .mixedB, sortOrder: 1),
        ]

        context.insert(home)
        context.insert(doubles)
    }
}

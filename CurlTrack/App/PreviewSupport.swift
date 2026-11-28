import SwiftData
import SwiftUI

enum PreviewSupport {
    @MainActor
    static var container: ModelContainer {
        let schema = Schema([Team.self, Player.self, Game.self, EndRecord.self, Shot.self, LSDShot.self])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        SampleData.seedIfNeeded(context: container.mainContext)
        return container
    }
}

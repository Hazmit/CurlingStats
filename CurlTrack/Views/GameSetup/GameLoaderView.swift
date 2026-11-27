import SwiftUI
import SwiftData

struct GameLoaderView: View {
    let gameID: UUID
    @Query private var games: [Game]

    init(gameID: UUID) {
        self.gameID = gameID
        let id = gameID
        _games = Query(filter: #Predicate<Game> { $0.id == id })
    }

    var body: some View {
        if let game = games.first {
            LiveGameView(game: game)
        } else {
            ContentUnavailableView("Game not found", systemImage: "flag.slash")
        }
    }
}

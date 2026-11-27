import SwiftUI
import SwiftData

struct TeamsListView: View {
    @Query(sort: \Team.createdAt) private var teams: [Team]
    @State private var showingCreate = false

    var body: some View {
        ZStack {
            IceBackground()
            List {
                if teams.isEmpty {
                    ContentUnavailableView(
                        "No teams yet",
                        systemImage: "person.3",
                        description: Text("Create a fours or mixed doubles roster to start a game.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(teams) { team in
                        NavigationLink {
                            TeamDetailView(team: team)
                        } label: {
                            TeamRowCard(team: team)
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Teams")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingCreate = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingCreate) {
            NavigationStack {
                TeamEditorView(mode: .create)
            }
        }
    }
}

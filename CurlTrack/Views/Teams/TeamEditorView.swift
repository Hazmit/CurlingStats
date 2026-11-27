import SwiftUI
import SwiftData

enum TeamEditorMode {
    case create
    case edit(Team)
}

struct DraftPlayer: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var position: PlayerPosition
}

struct TeamEditorView: View {
    let mode: TeamEditorMode

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var format: GameFormat = .fours
    @State private var color: TeamColorToken = .redRock
    @State private var players: [DraftPlayer] = []

    var body: some View {
        Form {
            Section("Team") {
                TextField("Team name", text: $name)
                Picker("Format", selection: $format) {
                    ForEach(GameFormat.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .onChange(of: format) { _, newValue in
                    players = defaultPlayers(for: newValue)
                }
            }

            Section("Colour") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 12) {
                    ForEach(TeamColorToken.presets, id: \.name) { token in
                        Button {
                            color = token
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(token.color)
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        if color.name == token.name {
                                            Circle().stroke(CurlTheme.houseWhite, lineWidth: 2)
                                        }
                                    }
                                Text(token.name)
                                    .font(.caption2)
                                    .foregroundStyle(.primary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("Players") {
                ForEach($players) { $player in
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Name", text: $player.name)
                        Picker("Position", selection: $player.position) {
                            ForEach(positions(for: format)) { position in
                                Text(position.displayName).tag(position)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(!canSave)
            }
        }
        .onAppear(perform: load)
    }

    private var title: String {
        switch mode {
        case .create: return "New team"
        case .edit: return "Edit team"
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && players.allSatisfy { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func positions(for format: GameFormat) -> [PlayerPosition] {
        switch format {
        case .fours: return PlayerPosition.foursOrder() + [.alternate]
        case .mixedDoubles: return [.mixedA, .mixedB]
        }
    }

    private func defaultPlayers(for format: GameFormat) -> [DraftPlayer] {
        switch format {
        case .fours:
            return PlayerPosition.foursOrder().map { DraftPlayer(name: "", position: $0) }
        case .mixedDoubles:
            return [
                DraftPlayer(name: "", position: .mixedA),
                DraftPlayer(name: "", position: .mixedB),
            ]
        }
    }

    private func load() {
        switch mode {
        case .create:
            players = defaultPlayers(for: format)
        case .edit(let team):
            name = team.name
            format = team.formatPreference
            color = team.colorToken
            players = team.sortedPlayers.map {
                DraftPlayer(id: $0.id, name: $0.name, position: $0.preferredPosition)
            }
            if players.isEmpty {
                players = defaultPlayers(for: format)
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .create:
            let team = Team(name: trimmed, color: color, formatPreference: format)
            for (index, draft) in players.enumerated() {
                let player = Player(
                    name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    preferredPosition: draft.position,
                    sortOrder: index
                )
                player.team = team
                team.players.append(player)
            }
            modelContext.insert(team)
        case .edit(let team):
            team.name = trimmed
            team.formatPreference = format
            team.colorToken = color
            for existing in team.players {
                modelContext.delete(existing)
            }
            team.players.removeAll()
            for (index, draft) in players.enumerated() {
                let player = Player(
                    name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    preferredPosition: draft.position,
                    sortOrder: index
                )
                player.id = draft.id
                player.team = team
                team.players.append(player)
            }
        }
        dismiss()
    }
}

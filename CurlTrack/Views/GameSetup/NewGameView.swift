import SwiftUI
import SwiftData

struct NewGameView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Team.createdAt) private var teams: [Team]

    @State private var format: GameFormat = .fours
    @State private var homeTeamID: UUID?
    @State private var awayTeamID: UUID?
    @State private var awayName: String = "Opponent"
    @State private var awayColor: TeamColorToken = .yellowRock
    @State private var useNamedAwayTeam = false
    @State private var chartingScope: ChartingScope = .myTeam
    @State private var endsScheduled = 8
    @State private var sheetName = "Sheet A"
    @State private var hammerIsHome = true
    @State private var guardPoint = MixedDoublesSetup.defaultGuardPoint
    @State private var guardInFront = true
    @State private var createdGameID: UUID?

    private var homeTeam: Team? {
        teams.first { $0.id == homeTeamID }
    }

    private var awayTeam: Team? {
        guard useNamedAwayTeam else { return nil }
        return teams.first { $0.id == awayTeamID }
    }

    private var canStart: Bool {
        homeTeam != nil && !awayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ZStack {
            IceBackground()
            Form {
                Section("Format") {
                    Picker("Game type", selection: $format) {
                        ForEach(GameFormat.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: format) { _, newValue in
                        endsScheduled = newValue.defaultEnds
                        if let home = homeTeam {
                            // Keep selection; nudge color prefs
                            _ = home
                        }
                    }
                }

                Section("Your team") {
                    Picker("Team", selection: $homeTeamID) {
                        Text("Select…").tag(UUID?.none)
                        ForEach(teams) { team in
                            Text(team.name).tag(Optional(team.id))
                        }
                    }
                }

                Section("Opponent") {
                    Toggle("Use saved team", isOn: $useNamedAwayTeam)
                    if useNamedAwayTeam {
                        Picker("Opponent team", selection: $awayTeamID) {
                            Text("Select…").tag(UUID?.none)
                            ForEach(teams.filter { $0.id != homeTeamID }) { team in
                                Text(team.name).tag(Optional(team.id))
                            }
                        }
                        .onChange(of: awayTeamID) { _, newValue in
                            if let team = teams.first(where: { $0.id == newValue }) {
                                awayName = team.name
                                awayColor = team.colorToken
                            }
                        }
                    } else {
                        TextField("Opponent name", text: $awayName)
                        Picker("Colour", selection: $awayColor.name) {
                            ForEach(TeamColorToken.presets, id: \.name) { token in
                                Text(token.name).tag(token.name)
                            }
                        }
                        .onChange(of: awayColor.name) { _, newName in
                            if let token = TeamColorToken.presets.first(where: { $0.name == newName }) {
                                awayColor = token
                            }
                        }
                    }
                }

                Section {
                    Picker("Charting", selection: $chartingScope) {
                        ForEach(ChartingScope.allCases) { scope in
                            Text(scope.displayName).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(chartingScope.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Charting scope")
                }

                Section("Sheet setup") {
                    Stepper("Ends: \(endsScheduled)", value: $endsScheduled, in: 4...12)
                    TextField("Sheet", text: $sheetName)
                    Picker("Hammer", selection: $hammerIsHome) {
                        Text(homeTeam?.name ?? "Your team").tag(true)
                        Text(awayDisplayName).tag(false)
                    }
                }

                if format == .mixedDoubles {
                    Section {
                        Picker("Guard marker", selection: $guardPoint) {
                            ForEach(MixedDoublesSetup.guardLabels.indices, id: \.self) { index in
                                Text("\(MixedDoublesSetup.guardLabels[index]) from the house").tag(index)
                            }
                        }
                        Picker("Guard placed", selection: $guardInFront) {
                            Text("Just in front of marker").tag(true)
                            Text("Just behind marker").tag(false)
                        }
                    } header: {
                        Text("Mixed doubles")
                    } footer: {
                        Text("The guard stone's setup for the whole game. Use the House position tab at the start of an end to choose a Power Play.")
                    }
                }

                Section {
                    Button {
                        startGame()
                    } label: {
                        Label("Begin end 1", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!canStart)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("New game")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if homeTeamID == nil {
                homeTeamID = teams.first?.id
            }
        }
        .navigationDestination(item: $createdGameID) { id in
            GameLoaderView(gameID: id)
        }
    }

    private var awayDisplayName: String {
        awayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Opponent" : awayName
    }

    private func startGame() {
        guard let homeTeam else { return }
        let trimmedAway = awayDisplayName
        let game = GameEngine.createGame(
            format: format,
            endsScheduled: endsScheduled,
            sheetName: sheetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Sheet A" : sheetName,
            chartingScope: chartingScope,
            chartedSideIsHome: true,
            homeTeam: homeTeam,
            awayTeamName: trimmedAway,
            awayTeam: awayTeam,
            awayColor: awayColor,
            initialHammerIsHome: hammerIsHome,
            mixedPlacement: nil,
            context: modelContext
        )
        if format == .mixedDoubles {
            game.mixedGuardPoint = guardPoint
            game.mixedGuardInFront = guardInFront
        }
        createdGameID = game.id
    }
}

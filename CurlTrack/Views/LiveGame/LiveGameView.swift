import SwiftUI
import SwiftData

struct LiveGameView: View {
    @Bindable var game: Game
    @Environment(\.modelContext) private var modelContext

    @State private var showingScoreSheet = false
    @State private var showingSummary = false
    @State private var showingScopeSheet = false

    private var end: EndRecord? { game.currentEnd }
    private var currentShot: Shot? {
        guard let end else { return nil }
        return GameEngine.nextActionableShot(in: end, game: game)
    }

    var body: some View {
        ZStack {
            IceBackground()
            if let end {
                ScrollView {
                    DuoAdaptiveSplit {
                        ShotEntryPanel(
                            game: game,
                            end: end,
                            shot: currentShot,
                            onSkipOpponent: { skipOpponent() },
                            onSave: { type, turn, grade, split, hog in
                                saveShot(type: type, turn: turn, grade: grade, split: split, hog: hog)
                            },
                            onUndo: { undo() },
                            onEnterScore: { showingScoreSheet = true }
                        )
                    } secondary: {
                        VStack(spacing: 14) {
                            ScoreboardView(game: game)
                            ShotLogView(game: game, end: end)
                            if game.status == .completed {
                                Button("View summary") { showingSummary = true }
                                    .buttonStyle(PrimaryIceButtonStyle())
                                    .padding(.top, 4)
                            }
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 28)
                }
            } else {
                ContentUnavailableView("No end in progress", systemImage: "flag")
            }
        }
        .navigationTitle("\(game.homeTeamName) vs \(game.awayTeamName)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Charting scope…", systemImage: "scope") {
                        showingScopeSheet = true
                    }
                    Button("Game summary", systemImage: "chart.bar") {
                        showingSummary = true
                    }
                    if game.status == .inProgress {
                        Button("Complete game", systemImage: "checkmark.seal") {
                            game.status = .completed
                            game.completedAt = .now
                            showingSummary = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingScoreSheet) {
            if let end {
                EndScoreSheet(game: game, end: end) { home, away in
                    GameEngine.completeEnd(end, homeScore: home, awayScore: away, game: game, context: modelContext)
                }
            }
        }
        .sheet(isPresented: $showingSummary) {
            NavigationStack {
                GameSummaryView(game: game)
            }
        }
        .confirmationDialog("Charting scope", isPresented: $showingScopeSheet, titleVisibility: .visible) {
            Button("My team only") {
                game.chartingScope = .myTeam
                refreshChartFlags()
            }
            Button("Both teams") {
                game.chartingScope = .bothTeams
                refreshChartFlags()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Change who you grade for the rest of this game. Already recorded shots stay as they are.")
        }
        .onChange(of: end?.sortedShots.filter(\.isResolved).count) { _, _ in
            autoPromptScoreIfNeeded()
        }
    }

    private func saveShot(type: ShotType, turn: TurnHandle, grade: ShotGrade, split: Double?, hog: Double?) {
        guard let shot = currentShot else { return }
        GameEngine.recordShot(
            shot,
            type: type,
            turn: turn,
            grade: grade,
            splitSeconds: split,
            hogToHogSeconds: hog,
            notes: nil
        )
        autoPromptScoreIfNeeded()
    }

    private func skipOpponent() {
        guard let shot = currentShot, !shot.isCharted else { return }
        GameEngine.skipUncharted(shot)
        autoPromptScoreIfNeeded()
    }

    private func undo() {
        guard let end else { return }
        _ = GameEngine.undoLastResolvedShot(in: end)
    }

    private func autoPromptScoreIfNeeded() {
        guard let end, game.status == .inProgress else { return }
        if end.sortedShots.allSatisfy(\.isResolved), !end.isComplete {
            showingScoreSheet = true
        }
    }

    private func refreshChartFlags() {
        guard let end else { return }
        for shot in end.shots where !shot.isResolved {
            shot.isCharted = game.shouldChart(isHome: shot.teamIsHome)
        }
    }
}

import SwiftUI
import SwiftData

struct LiveGameView: View {
    @Bindable var game: Game
    @Environment(\.modelContext) private var modelContext

    /// The end whose score is being entered. Held explicitly so the sheet keeps showing that end
    /// while the engine advances `game.currentEnd` to the next one during dismissal.
    @State private var scoringEnd: EndRecord?
    @State private var showingSummary = false
    @State private var showingScopeSheet = false
    @State private var editingEnd: EndRecord?
    @State private var editingShot: Shot?
    @State private var secondaryTab: GameTab = .status
    @State private var houseDraft = HouseDraft()

    private var end: EndRecord? { game.currentEnd }
    private var currentShot: Shot? {
        guard let end else { return nil }
        return GameEngine.nextActionableShot(in: end, game: game)
    }

    var body: some View {
        ZStack {
            IceBackground()
            if let end {
                DuoAdaptiveSplit {
                    ShotEntryPanel(
                        game: game,
                        end: end,
                        shot: currentShot,
                        onSave: { type, turn, grade, split, hog, note in
                            saveShot(type: type, turn: turn, grade: grade, split: split, hog: hog, note: note)
                        },
                        onUndo: { undo() },
                        onEnterScore: { scoringEnd = end },
                        onRepair: { repairEnd() }
                    )
                } secondary: {
                    GameTabsPanel(selection: $secondaryTab) {
                        VStack(spacing: 14) {
                            ScoreboardView(game: game, onSelectEnd: { editingEnd = $0 })
                            ShotLogView(game: game, end: end, onSelectShot: { editingShot = $0 })
                            if game.status == .completed {
                                Button("View summary") { showingSummary = true }
                                    .buttonStyle(PrimaryIceButtonStyle())
                                    .padding(.top, 4)
                            }
                        }
                    } house: {
                        HousePositionView(game: game, end: end, currentShot: currentShot, draft: houseDraft)
                    }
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
        .sheet(item: $scoringEnd) { scoring in
            EndScoreSheet(game: game, end: scoring) { home, away in
                GameEngine.completeEnd(scoring, homeScore: home, awayScore: away, game: game, context: modelContext)
            }
        }
        .sheet(item: $editingEnd) { editing in
            EndScoreSheet(game: game, end: editing) { home, away in
                GameEngine.updateEndScore(editing, homeScore: home, awayScore: away, game: game, context: modelContext)
            }
        }
        .sheet(item: $editingShot) { editing in
            ShotEditSheet(game: game, shot: editing) { type, turn, grade, split, hog, note in
                GameEngine.updateRecordedShot(
                    editing,
                    type: type,
                    turn: turn,
                    grade: grade,
                    splitSeconds: split,
                    hogToHogSeconds: hog,
                    notes: note
                )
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
        .onAppear {
            settleUnchartedShots()
        }
        .onChange(of: end?.sortedShots.filter(\.isResolved).count) { _, _ in
            autoPromptScoreIfNeeded()
        }
        .onChange(of: end?.id) { _, _ in
            // A new end just began: make sure nothing is left waiting on an uncharted stone.
            repairEnd()
        }
    }

    /// Auto-delivers stones from a team that isn't being charted so we move straight to the next charted stone.
    private func settleUnchartedShots() {
        guard let end, game.status == .inProgress else { return }
        GameEngine.autoSkipUncharted(in: end)
    }

    private func saveShot(type: ShotType, turn: TurnHandle, grade: ShotGrade, split: Double?, hog: Double?, note: String?) {
        guard let shot = currentShot else { return }
        GameEngine.recordShot(
            shot,
            type: type,
            turn: turn,
            grade: grade,
            splitSeconds: split,
            hogToHogSeconds: hog,
            notes: note
        )
        // Keep any house position edits made for this stone.
        houseDraft.commitIfEditing(shot)
        settleUnchartedShots()
        autoPromptScoreIfNeeded()
    }

    private func undo() {
        guard let end else { return }
        _ = GameEngine.undoLastResolvedShot(in: end)
    }

    private func autoPromptScoreIfNeeded() {
        guard let end, game.status == .inProgress else { return }
        if end.sortedShots.allSatisfy(\.isResolved), !end.isComplete, scoringEnd == nil {
            scoringEnd = end
        }
    }

    /// Recovers from any state where stones are unresolved but none is actionable, so the
    /// shot panel can never be left waiting on nothing.
    private func repairEnd() {
        settleUnchartedShots()
        autoPromptScoreIfNeeded()
    }

    private func refreshChartFlags() {
        guard let end else { return }
        for shot in end.shots where !shot.isResolved {
            shot.isCharted = game.shouldChart(isHome: shot.teamIsHome)
        }
        settleUnchartedShots()
    }
}

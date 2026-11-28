import SwiftUI

struct GameSummaryView: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss

    @State private var showingRenameOpponent = false
    @State private var opponentNameDraft = ""

    private var lines: [PlayerStatLine] {
        StatsCalculator.playerLines(for: game)
    }

    var body: some View {
        ZStack {
            IceBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(game.status == .completed ? "Final" : "In progress")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(CurlTheme.accentGold)
                        Text("\(game.homeTeamName) \(game.homeTotal) – \(game.awayTotal) \(game.awayTeamName)")
                            .font(.system(size: 28, weight: .bold, design: .serif))
                            .foregroundStyle(CurlTheme.houseWhite)
                        Text("\(game.format.displayName) · \(game.sheetName) · \(game.chartingScope.displayName)")
                            .foregroundStyle(CurlTheme.iceFog.opacity(0.75))
                        Button {
                            opponentNameDraft = game.awayTeamName
                            showingRenameOpponent = true
                        } label: {
                            Label("Rename opponent", systemImage: "pencil")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(CurlTheme.iceDeep.opacity(0.6), in: Capsule())
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }

                    ScoreboardView(game: game)

                    TeamColorCard(game: game)

                    HammerCard(game: game)

                    LSDCard(game: game)

                    NavigationLink {
                        TimingAnalysisView(game: game)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "stopwatch")
                                .font(.title3)
                                .foregroundStyle(CurlTheme.accentGold)
                                .frame(width: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Timing analysis")
                                    .font(.headline)
                                    .foregroundStyle(CurlTheme.houseWhite)
                                Text("Ice times vs. shot scores, and the ideal times")
                                    .font(.caption)
                                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.4))
                        }
                        .padding(14)
                        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Shot percentages")
                            .font(.system(size: 18, weight: .bold, design: .serif))
                            .foregroundStyle(CurlTheme.houseWhite)

                        if lines.isEmpty {
                            Text("No graded shots yet.")
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                        } else {
                            Label("Tap a player for their full breakdown", systemImage: "hand.tap")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))

                            ForEach(lines) { line in
                                NavigationLink {
                                    PlayerStatsView(game: game, playerID: line.playerID)
                                } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(line.playerName)
                                            .font(.headline)
                                            .foregroundStyle(CurlTheme.houseWhite)
                                        Text("\(line.teamName) · \(line.gradedShots) shots")
                                            .font(.caption)
                                            .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(line.percentageLabel)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(CurlTheme.accentGold)
                                        HStack(spacing: 8) {
                                            if let draw = line.drawPercentage {
                                                Text(String(format: "D %.0f%%", draw))
                                            }
                                            if let hit = line.hitPercentage {
                                                Text(String(format: "H %.0f%%", hit))
                                            }
                                        }
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
                                    }
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(CurlTheme.iceFog.opacity(0.4))
                                }
                                .padding(12)
                                .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        .alert("Opponent name", isPresented: $showingRenameOpponent) {
            TextField("Opponent name", text: $opponentNameDraft)
                .textInputAutocapitalization(.words)
            Button("Save") { game.renameOpponent(to: opponentNameDraft) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Changes the name for this game only. You don't need a saved team.")
        }
        .navigationTitle("Summary")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}

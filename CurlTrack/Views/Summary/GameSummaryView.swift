import SwiftUI

struct GameSummaryView: View {
    let game: Game
    @Environment(\.dismiss) private var dismiss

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
                    }

                    ScoreboardView(game: game)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Shot percentages")
                            .font(.system(size: 18, weight: .bold, design: .serif))
                            .foregroundStyle(CurlTheme.houseWhite)

                        if lines.isEmpty {
                            Text("No graded shots yet.")
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                        } else {
                            ForEach(lines) { line in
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
                                }
                                .padding(12)
                                .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .padding(20)
            }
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

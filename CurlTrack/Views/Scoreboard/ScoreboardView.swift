import SwiftUI

struct ScoreboardView: View {
    let game: Game

    private var ends: [EndRecord] { game.sortedEnds }
    private var columns: [Int] { Array(1...max(game.endsScheduled, ends.map(\.number).max() ?? game.endsScheduled)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Scoreboard")
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(CurlTheme.houseWhite)
                Spacer()
                scopeBadge
            }

            ScrollView(.horizontal, showsIndicators: false) {
                VStack(spacing: 0) {
                    headerRow
                    teamRow(isHome: true)
                    teamRow(isHome: false)
                }
            }

            if let homePct = StatsCalculator.teamPercentage(for: game, isHome: true),
               game.shouldChart(isHome: true) {
                Text("\(game.homeTeamName) \(String(format: "%.0f%%", homePct))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.8))
            }
            if let awayPct = StatsCalculator.teamPercentage(for: game, isHome: false),
               game.shouldChart(isHome: false) {
                Text("\(game.awayTeamName) \(String(format: "%.0f%%", awayPct))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.8))
            }
        }
        .padding(16)
        .background(CurlTheme.iceMid.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CurlTheme.iceFog.opacity(0.12), lineWidth: 1)
        )
    }

    private var scopeBadge: some View {
        Text(game.chartingScope.displayName)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(CurlTheme.iceDeep.opacity(0.6), in: Capsule())
            .foregroundStyle(CurlTheme.iceFog.opacity(0.85))
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            cell("", width: 88, emphasis: true)
            ForEach(columns, id: \.self) { number in
                cell("\(number)", width: 36, emphasis: true)
            }
            cell("T", width: 40, emphasis: true)
        }
    }

    private func teamRow(isHome: Bool) -> some View {
        let name = game.teamName(isHome: isHome)
        let total = isHome ? game.homeTotal : game.awayTotal
        let color = isHome ? game.homeColor.color : game.awayColor.color

        return HStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(name)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .frame(width: 88, alignment: .leading)
            .padding(.vertical, 10)

            ForEach(columns, id: \.self) { number in
                let end = ends.first { $0.number == number }
                let value: String = {
                    guard let end, end.hasScoreEntered else { return "·" }
                    let score = isHome ? end.displayHomeScore : end.displayAwayScore
                    let other = isHome ? end.displayAwayScore : end.displayHomeScore
                    if score == 0 && other == 0 { return "0" }
                    if score == 0 { return "—" }
                    return "\(score)"
                }()
                let hasHammer = end?.hammerIsHome == isHome && !(end?.isComplete ?? false)
                cell(value, width: 36, hammer: hasHammer)
            }

            cell("\(total)", width: 40, emphasis: true)
        }
        .foregroundStyle(CurlTheme.houseWhite)
    }

    private func cell(_ text: String, width: CGFloat, emphasis: Bool = false, hammer: Bool = false) -> some View {
        Text(text)
            .font(.system(size: emphasis ? 14 : 13, weight: emphasis ? .bold : .medium, design: .rounded))
            .monospacedDigit()
            .frame(width: width, height: 36)
            .background(hammer ? CurlTheme.accentGold.opacity(0.2) : Color.clear)
    }
}

struct ShotLogView: View {
    let game: Game
    let end: EndRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("End \(end.number) shots")
                .font(.system(size: 16, weight: .bold, design: .serif))
                .foregroundStyle(CurlTheme.houseWhite)

            if end.sortedShots.isEmpty {
                Text("No shots yet.")
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            } else {
                ForEach(end.sortedShots) { shot in
                    HStack(spacing: 10) {
                        Text("\(shot.stoneNumber)")
                            .font(.caption.weight(.bold))
                            .frame(width: 20)
                            .foregroundStyle(CurlTheme.iceFog.opacity(0.6))
                        Circle()
                            .fill(shot.teamIsHome ? game.homeColor.color : game.awayColor.color)
                            .frame(width: 8, height: 8)
                        Text(shot.playerName)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                        Spacer()
                        if shot.isCharted, shot.isResolved {
                            Text(shot.shotType?.code ?? "—")
                                .font(.caption.weight(.bold))
                            Text(shot.turn?.code ?? "")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                            Text(shot.grade?.label ?? "—")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(CurlTheme.gradeColors[shot.grade ?? .excluded] ?? .secondary)
                        } else if !shot.isCharted, shot.isResolved {
                            Text("skip")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.5))
                        } else {
                            Text("…")
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.4))
                        }
                    }
                    .foregroundStyle(CurlTheme.houseWhite)
                }
            }
        }
        .padding(16)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

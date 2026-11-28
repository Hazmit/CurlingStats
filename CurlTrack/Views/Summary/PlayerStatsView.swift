import SwiftUI
import Charts

/// One player's statistics for a single game: shot mix, per-type percentages,
/// CW vs CCW performance, and a short written analysis.
struct PlayerStatsView: View {
    let game: Game
    let playerID: UUID

    /// Angle value reported by the pie chart while a slice is selected.
    @State private var selectedAngle: Double?

    private var detail: PlayerDetailStats? {
        StatsCalculator.playerDetail(for: game, playerID: playerID)
    }

    var body: some View {
        ZStack {
            IceBackground()
            if let detail, detail.overall.shots > 0 {
                ScrollView {
                    VStack(spacing: 16) {
                        headerCard(detail)
                        shotMixCard(detail)
                        turnCard(detail)
                        analysisCard(detail)
                    }
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .padding(20)
                }
            } else {
                ContentUnavailableView(
                    "No graded shots yet",
                    systemImage: "chart.pie",
                    description: Text("Stats appear once this player has graded shots in the game.")
                )
            }
        }
        .navigationTitle(detail?.playerName ?? "Player")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Header

    private func headerCard(_ detail: PlayerDetailStats) -> some View {
        StatsCard {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(detail.teamName.uppercased())
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(CurlTheme.accentGold)
                    Text(detail.playerName)
                        .font(.system(size: 30, weight: .bold, design: .serif))
                        .foregroundStyle(CurlTheme.houseWhite)
                }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(detail.overall.percentageLabel)
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .foregroundStyle(CurlTheme.accentGold)
                    Text("overall · \(detail.overall.shots) graded \(detail.overall.shots == 1 ? "shot" : "shots")")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.8))
                }
                HStack(spacing: 10) {
                    summaryChip(title: "Draws", tally: detail.draw)
                    summaryChip(title: "Hits", tally: detail.hit)
                }
            }
        }
    }

    private func summaryChip(title: String, tally: ScoreTally) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.6))
            Text(tally.percentageLabel)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(CurlTheme.houseWhite)
            Text(tally.shotsLabel)
                .font(.caption)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(CurlTheme.iceDeep.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Shot mix

    private func shotMixCard(_ detail: PlayerDetailStats) -> some View {
        let selected = selectedStat(in: detail)
        return StatsCard(title: "Shot mix", subtitle: "Share of shots thrown, and how each type scored. Touch the chart to focus a type.") {
            VStack(spacing: 18) {
                Chart(detail.byType) { stat in
                    SectorMark(
                        angle: .value("Shots", stat.overall.shots),
                        innerRadius: .ratio(0.60),
                        angularInset: 1.5
                    )
                    .cornerRadius(4)
                    .foregroundStyle(CurlTheme.shotTypeColor(stat.type))
                    .opacity(selected == nil || selected?.type == stat.type ? 1 : 0.3)
                }
                .chartLegend(.hidden)
                .chartAngleSelection(value: $selectedAngle)
                .frame(height: 230)
                .overlay { donutCenter(detail, selected: selected) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Shot mix pie chart")
                .accessibilityValue(detail.byType.map { "\($0.type.displayName) \($0.overall.shots)" }.joined(separator: ", "))

                VStack(spacing: 8) {
                    ForEach(detail.byType) { stat in
                        typeRow(stat, detail: detail, isSelected: selected?.type == stat.type, dimmed: selected != nil && selected?.type != stat.type)
                    }
                }
            }
        }
    }

    private func donutCenter(_ detail: PlayerDetailStats, selected: ShotTypeStat?) -> some View {
        VStack(spacing: 2) {
            if let selected {
                Text(selected.type.displayName)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(CurlTheme.shotTypeColor(selected.type))
                    .multilineTextAlignment(.center)
                Text(selected.overall.percentageLabel)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("\(selected.overall.shots) \(selected.overall.shots == 1 ? "shot" : "shots")")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            } else {
                Text("\(detail.overall.shots)")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("shots")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
        }
        .frame(maxWidth: 130)
        .allowsHitTesting(false)
    }

    private func typeRow(_ stat: ShotTypeStat, detail: PlayerDetailStats, isSelected: Bool, dimmed: Bool) -> some View {
        let color = CurlTheme.shotTypeColor(stat.type)
        let fraction = min(max((stat.overall.percentage ?? 0) / 100, 0), 1)
        return HStack(spacing: 12) {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(stat.type.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("\(stat.overall.shots) \(stat.overall.shots == 1 ? "shot" : "shots") · \(String(format: "%.0f%%", detail.share(of: stat.type) * 100)) of mix")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                Text(stat.overall.percentageLabel)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Self.percentColor(stat.overall.percentage))
                Capsule()
                    .fill(CurlTheme.iceDeep.opacity(0.7))
                    .frame(width: 84, height: 5)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(color)
                            .frame(width: 84 * fraction, height: 5)
                    }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            CurlTheme.iceDeep.opacity(isSelected ? 0.85 : 0.45),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? color : Color.clear, lineWidth: 1.5)
        )
        .opacity(dimmed ? 0.55 : 1)
    }

    /// Maps the pie chart's cumulative angle value back to the slice it falls in.
    private func selectedStat(in detail: PlayerDetailStats) -> ShotTypeStat? {
        guard let selectedAngle else { return nil }
        var running = 0.0
        for stat in detail.byType {
            running += Double(stat.overall.shots)
            if selectedAngle <= running { return stat }
        }
        return nil
    }

    // MARK: - Turn analysis

    private func turnCard(_ detail: PlayerDetailStats) -> some View {
        StatsCard(title: "Turn analysis", subtitle: "CW is clockwise and CCW is counter-clockwise, the same for left- and right-handed players.") {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    turnTile(.clockwise, tally: detail.clockwise)
                    turnTile(.counterClockwise, tally: detail.counterClockwise)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("BY SHOT TYPE")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.55))

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("Shot")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("CW").gridColumnAlignment(.trailing)
                            Text("CCW").gridColumnAlignment(.trailing)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.6))

                        Divider().gridCellUnsizedAxes(.horizontal).overlay(CurlTheme.iceFog.opacity(0.15))

                        ForEach(detail.byType) { stat in
                            GridRow {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(CurlTheme.shotTypeColor(stat.type))
                                        .frame(width: 9, height: 9)
                                    Text(stat.type.displayName)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(CurlTheme.houseWhite)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                turnCell(stat.clockwise)
                                turnCell(stat.counterClockwise)
                            }
                        }

                        Divider().gridCellUnsizedAxes(.horizontal).overlay(CurlTheme.iceFog.opacity(0.15))

                        GridRow {
                            Text("All shots")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(CurlTheme.houseWhite)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            turnCell(detail.clockwise, emphasized: true)
                            turnCell(detail.counterClockwise, emphasized: true)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func turnTile(_ turn: TurnHandle, tally: ScoreTally) -> some View {
        let fraction = min(max((tally.percentage ?? 0) / 100, 0), 1)
        return VStack(alignment: .leading, spacing: 6) {
            Text("\(turn.code) · \(turn.displayName)".uppercased())
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.6))
            Text(tally.percentageLabel)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(Self.percentColor(tally.percentage))
            Text(tally.shotsLabel)
                .font(.caption)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            Capsule()
                .fill(CurlTheme.iceDeep.opacity(0.7))
                .frame(height: 5)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(CurlTheme.accentGold)
                            .frame(width: proxy.size.width * fraction)
                    }
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(CurlTheme.iceDeep.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func turnCell(_ tally: ScoreTally, emphasized: Bool = false) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(tally.percentageLabel)
                .font(.system(size: emphasized ? 16 : 15, weight: .bold, design: .rounded))
                .foregroundStyle(tally.shots == 0 ? CurlTheme.iceFog.opacity(0.4) : Self.percentColor(tally.percentage))
            Text(tally.shots == 0 ? "no shots" : "\(tally.shots)")
                .font(.caption2)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
        }
    }

    // MARK: - Analysis

    private func analysisCard(_ detail: PlayerDetailStats) -> some View {
        let items = StatsCalculator.insights(for: detail)
        return StatsCard(title: "Analysis", subtitle: "Comparisons use types with at least \(StatsCalculator.insightMinimumSample) shots.") {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: item.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Self.color(for: item.tone))
                            .frame(width: 24)
                        Text(item.text)
                            .font(.subheadline)
                            .foregroundStyle(CurlTheme.houseWhite.opacity(0.92))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - Colors

    private static func color(for tone: StatInsight.Tone) -> Color {
        switch tone {
        case .positive: return CurlTheme.success
        case .neutral: return CurlTheme.iceFog
        case .caution: return CurlTheme.accentGold
        }
    }

    /// Same scale as the grade pad: green is strong, red is a struggle.
    private static func percentColor(_ percentage: Double?) -> Color {
        guard let percentage else { return CurlTheme.iceFog.opacity(0.5) }
        switch percentage {
        case 80...: return CurlTheme.success
        case 60..<80: return CurlTheme.gradeColors[.three] ?? CurlTheme.success
        case 40..<60: return CurlTheme.accentGold
        case 20..<40: return CurlTheme.gradeColors[.one] ?? CurlTheme.accentGold
        default: return CurlTheme.ringRed
        }
    }
}

// MARK: - Helpers

private extension ScoreTally {
    var percentageLabel: String {
        guard let percentage else { return "—" }
        return String(format: "%.0f%%", percentage)
    }

    var shotsLabel: String {
        shots == 0 ? "no shots" : "\(shots) \(shots == 1 ? "shot" : "shots")"
    }
}

/// A rounded panel matching the scoreboard and summary cards.
/// Shared card style for the stats pages.
struct StatsCard<Content: View>: View {
    var title: String?
    var subtitle: String?
    @ViewBuilder var content: () -> Content

    init(title: String? = nil, subtitle: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(CurlTheme.houseWhite)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
                    }
                }
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(CurlTheme.iceMid.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CurlTheme.iceFog.opacity(0.12), lineWidth: 1)
        )
    }
}

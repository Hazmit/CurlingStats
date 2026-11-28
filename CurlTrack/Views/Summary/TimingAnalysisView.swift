import Charts
import SwiftData
import SwiftUI

/// Compares the Split and Hog–Hog times captured while charting with how the shots scored, and
/// estimates the times that gave the best results.
struct TimingAnalysisView: View {
    let game: Game?
    @Query private var games: [Game]

    enum Scope: String, CaseIterable, Identifiable {
        case thisGame = "This game"
        case allGames = "All games"
        var id: String { rawValue }
    }

    @State private var scope: Scope
    @State private var group: TimingGroup = .draws
    @State private var kind: TimerKind = .split

    init(game: Game? = nil) {
        self.game = game
        _scope = State(initialValue: game == nil ? .allGames : .thisGame)
    }

    /// Everything the page shows, worked out once per refresh.
    private struct Computed {
        let shots: [TimedShot]
        let split: TimingAnalysis
        let hogToHog: TimingAnalysis
        let combined: (both: ScoreTally, other: ScoreTally)?

        func analysis(for kind: TimerKind) -> TimingAnalysis {
            kind == .split ? split : hogToHog
        }
    }

    private func compute() -> Computed {
        let shots: [TimedShot]
        if scope == .thisGame, let game {
            shots = TimingAnalyzer.timedShots(in: game)
        } else {
            shots = TimingAnalyzer.timedShots(in: games)
        }
        let split = TimingAnalyzer.analyze(shots, group: group, kind: .split)
        let hog = TimingAnalyzer.analyze(shots, group: group, kind: .hogToHog)
        return Computed(
            shots: shots,
            split: split,
            hogToHog: hog,
            combined: TimingAnalyzer.combinedComparison(shots, group: group, split: split, hogToHog: hog)
        )
    }

    var body: some View {
        let data = compute()
        return ZStack {
            IceBackground()
            ScrollView {
                VStack(spacing: 16) {
                    controlsCard(data)
                    if data.shots.isEmpty {
                        emptyCard
                    } else {
                        idealCard(data)
                        chartCard(data)
                        bucketsCard(data.analysis(for: kind))
                        analysisCard(data)
                        methodCard
                    }
                }
                .frame(maxWidth: 720)
                .padding(16)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Timing analysis")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Controls

    private func controlsCard(_ data: Computed) -> some View {
        StatsCard {
            VStack(alignment: .leading, spacing: 12) {
                if game != nil {
                    Picker("Scope", selection: $scope) {
                        ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Picker("Shots", selection: $group) {
                    ForEach(TimingGroup.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                Text(scopeSummary(data))
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
            }
        }
    }

    private func scopeSummary(_ data: Computed) -> String {
        let inGroup = data.shots.filter { group.includes($0.family) }
        let source = scope == .thisGame && game != nil
            ? "this game"
            : "your side in \(games.count) \(games.count == 1 ? "game" : "games")"
        return "\(inGroup.count) timed \(group.noun) from \(source). Ideal times differ between draws and hits, so they're analysed separately."
    }

    private var emptyCard: some View {
        StatsCard(title: "No timed shots yet") {
            Text("Use the Split and Hog–Hog timers while charting. Once some graded shots have times, this page compares the times with how the shots scored and estimates the ideal times.")
                .font(.subheadline)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.85))
        }
    }

    // MARK: - Ideal times

    private func idealCard(_ data: Computed) -> some View {
        StatsCard(
            title: "Ideal times",
            subtitle: "Estimated from your own results. More timed shots makes it more reliable."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    idealTile(data.split)
                    idealTile(data.hogToHog)
                }
                if let combined = data.combined, let both = combined.both.percentage, let other = combined.other.percentage {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal")
                            .foregroundStyle(both > other ? CurlTheme.success : CurlTheme.iceFog)
                        Text("Both times in their windows: **\(Int(both.rounded()))%** (\(combined.both.shots) shots) vs **\(Int(other.rounded()))%** otherwise (\(combined.other.shots) shots)")
                            .font(.footnote)
                            .foregroundStyle(CurlTheme.houseWhite.opacity(0.9))
                    }
                }
            }
        }
    }

    private func idealTile(_ analysis: TimingAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(analysis.kind.displayName.uppercased())
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.6))

            if let lower = analysis.windowLower, let upper = analysis.windowUpper, let ideal = analysis.idealSeconds {
                Text(TimingAnalyzer.range(lower, upper))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(CurlTheme.accentGold)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text("centre \(TimingAnalyzer.secs(ideal))")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.8))
                Text(trendLabel(analysis.trend))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
                confidenceChip(analysis)
            } else {
                Text("—")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.5))
                let needed = max(0, TimingAnalyzer.minimumSamples - analysis.samples.count)
                Text(needed > 0 ? "Needs \(needed) more timed \(needed == 1 ? "shot" : "shots")" : "Times too similar to compare")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                Text("\(analysis.samples.count) so far")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.5))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(CurlTheme.iceDeep.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func trendLabel(_ trend: TimingTrend) -> String {
        switch trend {
        case .sweetSpot: return "Clear sweet spot"
        case .fasterIsBetter: return "Quicker scores better"
        case .slowerIsBetter: return "Slower scores better"
        case .noPattern: return "No clear pattern yet"
        }
    }

    private func confidenceChip(_ analysis: TimingAnalysis) -> some View {
        let confidence = analysis.confidence
        let color: Color = {
            switch confidence {
            case .low: return CurlTheme.gradeColors[.one] ?? CurlTheme.accentGold
            case .moderate: return CurlTheme.accentGold
            case .good: return CurlTheme.success
            }
        }()
        return Text("\(confidence.label) · \(analysis.samples.count) shots")
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // MARK: - Chart

    private func chartCard(_ data: Computed) -> some View {
        let analysis = data.analysis(for: kind)
        return StatsCard(
            title: "Score by time",
            subtitle: "Each dot is a shot. The gold line is the average score at that time."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Picker("Timer", selection: $kind) {
                    ForEach(TimerKind.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)

                if analysis.samples.isEmpty {
                    Text("No \(group.noun) with a \(kind.displayName.lowercased()) time yet.")
                        .font(.subheadline)
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                } else {
                    scatter(analysis)
                    legend(analysis)
                }
            }
        }
    }

    private func scatter(_ analysis: TimingAnalysis) -> some View {
        let times = analysis.samples.map(\.seconds)
        let low = times.min() ?? 0, high = times.max() ?? 1
        let pad = max((high - low) * 0.06, 0.05)
        return Chart {
            if let window = analysis.window {
                RectangleMark(
                    xStart: .value("From", window.lowerBound),
                    xEnd: .value("To", window.upperBound),
                    yStart: .value("Bottom", 0),
                    yEnd: .value("Top", 100)
                )
                .foregroundStyle(CurlTheme.accentGold.opacity(0.16))
            }
            ForEach(analysis.samples) { sample in
                PointMark(
                    x: .value("Seconds", sample.seconds),
                    y: .value("Score", sample.percent)
                )
                .foregroundStyle(Self.gradeColor(points: sample.points))
                .symbolSize(44)
                .opacity(0.6)
            }
            ForEach(analysis.curve) { point in
                LineMark(
                    x: .value("Seconds", point.seconds),
                    y: .value("Average", point.percent)
                )
                .foregroundStyle(CurlTheme.accentGold)
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                .interpolationMethod(.catmullRom)
            }
            if let ideal = analysis.idealSeconds {
                RuleMark(x: .value("Ideal", ideal))
                    .foregroundStyle(CurlTheme.houseWhite.opacity(0.85))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
        }
        .chartXScale(domain: (low - pad)...(high + pad))
        .chartYScale(domain: -5...105)
        .chartYAxis {
            AxisMarks(values: [0, 25, 50, 75, 100]) { value in
                AxisGridLine().foregroundStyle(CurlTheme.iceFog.opacity(0.12))
                AxisValueLabel {
                    if let v = value.as(Int.self) { Text("\(v)%") }
                }
                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisGridLine().foregroundStyle(CurlTheme.iceFog.opacity(0.08))
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text(String(format: "%.1f", v)) }
                }
                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
        }
        .chartXAxisLabel("\(analysis.kind.displayName) time (seconds)", alignment: .center)
        .frame(height: 250)
    }

    private func legend(_ analysis: TimingAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                ForEach([4, 3, 2, 1, 0], id: \.self) { points in
                    HStack(spacing: 4) {
                        Circle().fill(Self.gradeColor(points: points)).frame(width: 8, height: 8)
                        Text("\(points)").font(.caption2.weight(.semibold))
                    }
                }
                Spacer()
            }
            .foregroundStyle(CurlTheme.iceFog.opacity(0.75))

            if analysis.hasEnoughData {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2).fill(CurlTheme.accentGold.opacity(0.3)).frame(width: 16, height: 8)
                    Text("Shaded band = ideal window. Dashed line = its centre.")
                        .font(.caption2)
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
                }
            } else {
                Text("Capture at least \(TimingAnalyzer.minimumSamples) timed shots to see the ideal window.")
                    .font(.caption2)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
            }
        }
    }

    // MARK: - Buckets

    private func bucketsCard(_ analysis: TimingAnalysis) -> some View {
        StatsCard(title: "Average score by time range", subtitle: "\(analysis.kind.displayName) time, grouped into even ranges.") {
            if analysis.buckets.isEmpty {
                Text("Appears once there are \(TimingAnalyzer.minimumSamples) or more timed shots.")
                    .font(.subheadline)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            } else {
                VStack(spacing: 10) {
                    ForEach(analysis.buckets) { bucket in
                        bucketRow(bucket, window: analysis.window)
                    }
                }
            }
        }
    }

    private func bucketRow(_ bucket: TimingBucket, window: ClosedRange<Double>?) -> some View {
        let inWindow = window.map { bucket.upper > $0.lowerBound && bucket.lower < $0.upperBound } ?? false
        let fraction = min(max((bucket.tally.percentage ?? 0) / 100, 0), 1)
        let tint = inWindow ? CurlTheme.accentGold : CurlTheme.iceFog.opacity(0.55)
        return HStack(spacing: 10) {
            Text(String(format: "%.2f–%.2f", bucket.lower, bucket.upper))
                .font(.caption.weight(inWindow ? .bold : .medium).monospacedDigit())
                .foregroundStyle(inWindow ? CurlTheme.accentGold : CurlTheme.houseWhite)
                .frame(width: 92, alignment: .leading)
            Capsule()
                .fill(CurlTheme.iceDeep.opacity(0.7))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(tint).frame(width: proxy.size.width * fraction)
                    }
                }
            Text(bucket.tally.shots == 0 ? "—" : String(format: "%.0f%%", bucket.tally.percentage ?? 0))
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(CurlTheme.houseWhite)
                .frame(width: 40, alignment: .trailing)
            Text("n=\(bucket.tally.shots)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(CurlTheme.iceFog.opacity(0.6))
                .frame(width: 38, alignment: .trailing)
        }
    }

    // MARK: - Written analysis

    private func analysisCard(_ data: Computed) -> some View {
        let analysis = data.analysis(for: kind)
        let combined = data.combined
        let items = TimingAnalyzer.insights(for: analysis, group: group, combined: combined)
        return StatsCard(title: "Analysis", subtitle: "\(analysis.kind.displayName) timing for \(group.noun).") {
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

    private var methodCard: some View {
        StatsCard {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("• Scores are the grade as a percentage: 4 = 100%, 3 = 75%, 2 = 50%, 1 = 25%, 0 = 0%. Excluded (X) stones are ignored.")
                    Text("• The gold line averages the scores of shots with similar times, so one lucky shot can't create a sweet spot.")
                    Text("• The ideal window is where that average stays within 5 points of its best. A \"sweet spot\" or \"quicker/slower is better\" pattern is only reported when randomly shuffled scores rarely look as strong.")
                    Text("• Times far outside the rest (likely a timer you forgot to stop) are left out.")
                    Text("• Results describe your own timing habits. They can't see why a shot missed, so treat the window as a guide, not a rule.")
                }
                .font(.caption)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.8))
                .padding(.top, 8)
            } label: {
                Text("How are ideal times worked out?")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CurlTheme.houseWhite)
            }
            .tint(CurlTheme.iceFog)
        }
    }

    // MARK: - Colors

    private static func gradeColor(points: Int) -> Color {
        let grade: ShotGrade
        switch points {
        case 4: grade = .four
        case 3: grade = .three
        case 2: grade = .two
        case 1: grade = .one
        default: grade = .zero
        }
        return CurlTheme.gradeColors[grade] ?? .secondary
    }

    private static func color(for tone: StatInsight.Tone) -> Color {
        switch tone {
        case .positive: return CurlTheme.success
        case .neutral: return CurlTheme.iceFog
        case .caution: return CurlTheme.accentGold
        }
    }
}

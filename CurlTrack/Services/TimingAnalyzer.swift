import Foundation

// MARK: - Inputs

/// Which stones to analyse. Ideal times differ a lot between draws and hits, so they are
/// looked at separately by default.
enum TimingGroup: String, CaseIterable, Identifiable {
    case draws
    case hits
    case all

    var id: String { rawValue }

    var label: String {
        switch self {
        case .draws: return "Draws"
        case .hits: return "Hits"
        case .all: return "All shots"
        }
    }

    var noun: String {
        switch self {
        case .draws: return "draws"
        case .hits: return "hits"
        case .all: return "shots"
        }
    }

    func includes(_ family: ShotFamily) -> Bool {
        switch self {
        case .draws: return family == .draw
        case .hits: return family == .hit
        case .all: return family == .draw || family == .hit
        }
    }
}

/// One graded, charted stone with whichever times were captured for it.
struct TimedShot: Hashable {
    var split: Double?
    var hogToHog: Double?
    var points: Int
    var family: ShotFamily

    func seconds(for kind: TimerKind) -> Double? {
        switch kind {
        case .split: return split
        case .hogToHog: return hogToHog
        }
    }
}

// MARK: - Outputs

struct TimingSample: Identifiable, Hashable {
    let id: Int
    let seconds: Double
    let points: Int
    var percent: Double { Double(points) * 25 }
}

struct TimingCurvePoint: Identifiable, Hashable {
    var id: Double { seconds }
    let seconds: Double
    let percent: Double
}

struct TimingBucket: Identifiable, Hashable {
    var id: Double { lower }
    let lower: Double
    let upper: Double
    var tally = ScoreTally()
}

enum TimingConfidence: Int, Comparable {
    case low, moderate, good

    init(sampleCount: Int) {
        switch sampleCount {
        case ..<12: self = .low
        case 12..<30: self = .moderate
        default: self = .good
        }
    }

    var label: String {
        switch self {
        case .low: return "Low confidence"
        case .moderate: return "Moderate confidence"
        case .good: return "Good confidence"
        }
    }

    static func < (lhs: TimingConfidence, rhs: TimingConfidence) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum TimingTrend {
    /// Scores peak at a time inside the range captured.
    case sweetSpot
    /// Scores keep improving towards the fast end of what was captured.
    case fasterIsBetter
    /// Scores keep improving towards the slow end of what was captured.
    case slowerIsBetter
    /// Timing doesn't clearly relate to score (yet).
    case noPattern
}

struct TimingAnalysis {
    let kind: TimerKind
    let samples: [TimingSample]
    let outliersRemoved: Int

    var curve: [TimingCurvePoint] = []
    var idealSeconds: Double?
    var windowLower: Double?
    var windowUpper: Double?
    var insideWindow = ScoreTally()
    var outsideWindow = ScoreTally()
    var correlation: Double?
    /// Chance of seeing a curve this pronounced if timing had no effect at all (lower = more
    /// convincing). Nil until there's enough data.
    var patternPValue: Double?
    var trend: TimingTrend = .noPattern
    var perfectMedian: Double?
    var missMedian: Double?
    var goodRange: ClosedRange<Double>?
    var buckets: [TimingBucket] = []

    var confidence: TimingConfidence { TimingConfidence(sampleCount: samples.count) }

    /// True once there are enough timed shots to look for a pattern.
    var hasEnoughData: Bool { idealSeconds != nil }

    var window: ClosedRange<Double>? {
        guard let windowLower, let windowUpper else { return nil }
        return windowLower...windowUpper
    }

    func contains(_ seconds: Double) -> Bool {
        window?.contains(seconds) ?? false
    }
}

// MARK: - Analyzer

enum TimingAnalyzer {
    /// Anything outside this is assumed to be a timer slip (forgot to stop, tapped by mistake).
    static let plausibleSeconds = 0.3...60.0
    static let minimumSamples = 6
    /// How far below the best smoothed score a time can be and still count as "ideal".
    static let windowTolerancePoints = 5.0
    /// Below this spread between best and worst smoothed score, timing doesn't show a pattern.
    static let minimumCurveSpread = 8.0
    static let gridSteps = 60
    /// A pattern is only reported when shuffled data would produce one this strong less often than this.
    static let significanceLevel = 0.05
    static let permutations = 200

    // MARK: Gathering shots

    /// Charted, graded stones in `game` with at least one valid time. When `side` is given, only
    /// that team's stones (true = home).
    static func timedShots(in game: Game, side: Bool? = nil) -> [TimedShot] {
        game.shots.compactMap { shot in
            guard shot.isCharted,
                  let points = shot.grade?.points,
                  let family = shot.shotType?.family, family != .other else { return nil }
            if let side, shot.teamIsHome != side { return nil }
            let split = validTime(shot.splitSeconds)
            let hog = validTime(shot.hogToHogSeconds)
            guard split != nil || hog != nil else { return nil }
            return TimedShot(split: split, hogToHog: hog, points: points, family: family)
        }
    }

    /// Across games, only the side that was being charted as "ours" is included, so opponents'
    /// stones never mix into your own ideal times.
    static func timedShots(in games: [Game]) -> [TimedShot] {
        games.flatMap { timedShots(in: $0, side: $0.chartedSideIsHome) }
    }

    static func validTime(_ value: Double?) -> Double? {
        guard let value, value.isFinite, plausibleSeconds.contains(value) else { return nil }
        return value
    }

    // MARK: Analysis

    static func analyze(_ shots: [TimedShot], group: TimingGroup, kind: TimerKind) -> TimingAnalysis {
        let raw: [(seconds: Double, points: Int)] = shots.compactMap { shot in
            guard group.includes(shot.family), let seconds = shot.seconds(for: kind) else { return nil }
            return (seconds, shot.points)
        }
        let kept = trimOutliers(raw)
        let samples = kept.enumerated().map { TimingSample(id: $0.offset, seconds: $0.element.seconds, points: $0.element.points) }
        var result = TimingAnalysis(kind: kind, samples: samples, outliersRemoved: raw.count - kept.count)

        guard samples.count >= minimumSamples,
              let lo = samples.map(\.seconds).min(), let hi = samples.map(\.seconds).max(),
              hi - lo > 0.05 else { return result }

        let times = samples.map(\.seconds)
        let percents = samples.map(\.percent)
        let n = Double(samples.count)
        let span = hi - lo

        // Kernel bandwidth: Silverman's rule, widened a little so a few lucky shots can't
        // make a spike, and kept inside sensible limits of the data range.
        let sd = standardDeviation(times)
        let iqr = percentile(times.sorted(), 0.75) - percentile(times.sorted(), 0.25)
        let sigma = iqr > 0 ? min(sd, iqr / 1.349) : sd
        var bandwidth = 1.06 * sigma * pow(n, -0.2) * 1.4
        bandwidth = min(max(bandwidth, span * 0.08, 0.02), span * 0.35)

        // Smoothed average score at each point, only where enough shots back it up.
        let minimumWeight = max(1.5, 0.08 * n)
        var fits: [(x: Double, fit: Double)?] = []
        var kernel: [(weights: [Double], sum: Double)?] = []   // per valid grid point, reused by the shuffle test
        for step in 0...gridSteps {
            let x = lo + span * Double(step) / Double(gridSteps)
            var weights = [Double](repeating: 0, count: times.count)
            var weightSum = 0.0, weighted = 0.0
            for i in times.indices {
                let z = (x - times[i]) / bandwidth
                let w = exp(-0.5 * z * z)
                weights[i] = w
                weightSum += w
                weighted += w * percents[i]
            }
            if weightSum >= minimumWeight {
                fits.append((x, weighted / weightSum))
                kernel.append((weights, weightSum))
            } else {
                fits.append(nil)
                kernel.append(nil)
            }
        }
        let valid = fits.compactMap { $0 }
        guard let best = valid.max(by: { $0.fit < $1.fit }), let worst = valid.min(by: { $0.fit < $1.fit }),
              let peakIndex = fits.firstIndex(where: { $0?.x == best.x }) else { return result }
        result.curve = valid.map { TimingCurvePoint(seconds: $0.x, percent: $0.fit) }

        // Ideal window: the stretch around the peak that stays within a few points of it.
        let threshold = best.fit - windowTolerancePoints
        var left = peakIndex, right = peakIndex
        while left > 0, let p = fits[left - 1], p.fit >= threshold { left -= 1 }
        while right < fits.count - 1, let p = fits[right + 1], p.fit >= threshold { right += 1 }
        let windowPoints = (left...right).compactMap { fits[$0] }
        result.windowLower = windowPoints.first?.x
        result.windowUpper = windowPoints.last?.x

        // Centre of the window, leaning towards the better-scoring times.
        let centreWeights = windowPoints.map { $0.fit - threshold + 1 }
        result.idealSeconds = zip(windowPoints, centreWeights).reduce(0) { $0 + $1.0.x * $1.1 } / centreWeights.reduce(0, +)

        // How scores relate to time overall (rank correlation: ignores outliers and curve shape).
        let rho = spearman(times, percents)
        result.correlation = rho

        let position = (best.x - lo) / span
        let spread = best.fit - worst.fit

        // Would shuffled scores make a curve this pronounced just as easily? Seeded so the
        // answer for the same data never changes between refreshes.
        let pValue = shuffleTest(percents: percents, times: times, kernel: kernel.compactMap { $0 }, observedSpread: spread)
        result.patternPValue = pValue

        if spread < minimumCurveSpread || pValue >= significanceLevel {
            result.trend = .noPattern
        } else if position < 0.15 {
            result.trend = (rho ?? 0) <= -0.2 ? .fasterIsBetter : .noPattern
        } else if position > 0.85 {
            result.trend = (rho ?? 0) >= 0.2 ? .slowerIsBetter : .noPattern
        } else {
            result.trend = .sweetSpot
        }

        // Inside vs outside the window.
        for sample in samples {
            if result.contains(sample.seconds) {
                result.insideWindow.add(points: sample.points)
            } else {
                result.outsideWindow.add(points: sample.points)
            }
        }

        // What good and bad shots looked like.
        let perfect = samples.filter { $0.points == 4 }.map(\.seconds).sorted()
        let misses = samples.filter { $0.points <= 1 }.map(\.seconds).sorted()
        let good = samples.filter { $0.points >= 3 }.map(\.seconds).sorted()
        if perfect.count >= 3 { result.perfectMedian = percentile(perfect, 0.5) }
        if misses.count >= 3 { result.missMedian = percentile(misses, 0.5) }
        if good.count >= 5 { result.goodRange = percentile(good, 0.25)...percentile(good, 0.75) }

        result.buckets = makeBuckets(samples, low: lo, high: hi)
        return result
    }

    /// Permutation test: how often does randomly re-pairing scores with times give a smoothed
    /// curve at least as uneven (best minus worst) as the real one?
    private static func shuffleTest(
        percents: [Double],
        times: [Double],
        kernel: [(weights: [Double], sum: Double)],
        observedSpread: Double
    ) -> Double {
        var generator = SeededGenerator(seed: UInt64(times.count) &* 0x9E37_79B9_7F4A_7C15 ^ times.reduce(UInt64(1)) { $0 &* 31 &+ $1.bitPattern })
        var shuffled = percents
        var atLeastAsStrong = 0
        for _ in 0..<permutations {
            shuffled.shuffle(using: &generator)
            var best = -Double.infinity, worst = Double.infinity
            for point in kernel {
                var weighted = 0.0
                for i in shuffled.indices { weighted += point.weights[i] * shuffled[i] }
                let fit = weighted / point.sum
                best = max(best, fit)
                worst = min(worst, fit)
            }
            if best - worst >= observedSpread { atLeastAsStrong += 1 }
        }
        return Double(atLeastAsStrong + 1) / Double(permutations + 1)
    }

    /// Compares stones where both times fell inside their ideal windows with all the others
    /// that have both times. Nil unless both windows exist and there's enough of each.
    static func combinedComparison(
        _ shots: [TimedShot],
        group: TimingGroup,
        split: TimingAnalysis,
        hogToHog: TimingAnalysis
    ) -> (both: ScoreTally, other: ScoreTally)? {
        guard let splitWindow = split.window, let hogWindow = hogToHog.window else { return nil }
        var both = ScoreTally(), other = ScoreTally()
        for shot in shots where group.includes(shot.family) {
            guard let s = shot.split, let h = shot.hogToHog else { continue }
            if splitWindow.contains(s) && hogWindow.contains(h) {
                both.add(points: shot.points)
            } else {
                other.add(points: shot.points)
            }
        }
        guard both.shots >= 3, other.shots >= 3 else { return nil }
        return (both, other)
    }

    // MARK: Written analysis

    static func insights(
        for analysis: TimingAnalysis,
        group: TimingGroup,
        combined: (both: ScoreTally, other: ScoreTally)? = nil
    ) -> [StatInsight] {
        let name = analysis.kind.displayName.lowercased()
        var result: [StatInsight] = []

        guard analysis.hasEnoughData, let lower = analysis.windowLower, let upper = analysis.windowUpper,
              let ideal = analysis.idealSeconds else {
            let needed = max(0, minimumSamples - analysis.samples.count)
            let text = needed > 0
                ? "\(analysis.samples.count) timed \(group.noun) with a \(name) time so far. Capture \(needed) more to look for a pattern."
                : "The \(name) times captured are almost identical, so there's nothing to compare yet."
            return [StatInsight(symbol: "timer", text: text, tone: .neutral)]
        }

        switch analysis.trend {
        case .sweetSpot:
            result.append(StatInsight(
                symbol: "scope",
                text: "Your best \(group.noun) came with a \(name) time of \(range(lower, upper)), centred on \(secs(ideal)).",
                tone: .positive
            ))
        case .fasterIsBetter:
            result.append(StatInsight(
                symbol: "hare",
                text: "Quicker \(name) times scored better. The best region was \(range(lower, upper)), at the fast edge of your data, so the ideal may be even quicker than you've captured.",
                tone: .positive
            ))
        case .slowerIsBetter:
            result.append(StatInsight(
                symbol: "tortoise",
                text: "Slower \(name) times scored better. The best region was \(range(lower, upper)), at the slow edge of your data, so the ideal may be even slower than you've captured.",
                tone: .positive
            ))
        case .noPattern:
            result.append(StatInsight(
                symbol: "questionmark.circle",
                text: "No clear link between \(name) time and score yet. The slightly better region was \(range(lower, upper)), but treat it as a guess.",
                tone: .neutral
            ))
        }

        if analysis.trend != .noPattern,
           let inside = analysis.insideWindow.percentage, let outside = analysis.outsideWindow.percentage,
           analysis.insideWindow.shots >= 3, analysis.outsideWindow.shots >= 3 {
            result.append(StatInsight(
                symbol: "chart.bar.xaxis",
                text: "Inside that window you scored \(pct(inside)) (\(analysis.insideWindow.shots) shots) against \(pct(outside)) outside it (\(analysis.outsideWindow.shots) shots).",
                tone: inside > outside ? .positive : .neutral
            ))
        }

        if let perfect = analysis.perfectMedian {
            if let miss = analysis.missMedian {
                result.append(StatInsight(
                    symbol: "target",
                    text: "Your 4s had a median \(name) time of \(secs(perfect)); your 0s and 1s had \(secs(miss)).",
                    tone: .neutral
                ))
            } else {
                result.append(StatInsight(
                    symbol: "target",
                    text: "Your 4s had a median \(name) time of \(secs(perfect)).",
                    tone: .neutral
                ))
            }
        }

        if let range = analysis.goodRange {
            result.append(StatInsight(
                symbol: "arrow.left.and.right",
                text: "The middle half of your 3s and 4s fell between \(secs(range.lowerBound)) and \(secs(range.upperBound)).",
                tone: .neutral
            ))
        }

        if analysis.trend == .sweetSpot, analysis.samples.count >= 8 {
            result.append(StatInsight(
                symbol: "waveform.path.ecg",
                text: "Scores rise and fall around that sweet spot rather than steadily with time, so \"faster\" or \"slower\" alone won't improve them.",
                tone: .neutral
            ))
        } else if let rho = analysis.correlation, analysis.samples.count >= 8 {
            let strength = abs(rho) >= 0.5 ? "strongly" : (abs(rho) >= 0.3 ? "moderately" : (abs(rho) >= 0.15 ? "weakly" : "barely"))
            let direction = rho < 0 ? "Shorter times tended to score higher" : "Longer times tended to score higher"
            let text = abs(rho) >= 0.15
                ? "\(direction) (\(strength) linked, ρ = \(String(format: "%.2f", rho)))."
                : "\(name.capitalized) time and score are \(strength) linked overall (ρ = \(String(format: "%.2f", rho)))."
            result.append(StatInsight(symbol: "waveform.path.ecg", text: text, tone: .neutral))
        }

        if let combined, let both = combined.both.percentage, let other = combined.other.percentage {
            result.append(StatInsight(
                symbol: "checkmark.seal",
                text: "When both the split and hog–hog were in their windows you scored \(pct(both)) (\(combined.both.shots) shots) against \(pct(other)) otherwise (\(combined.other.shots) shots).",
                tone: both > other ? .positive : .neutral
            ))
        }

        if analysis.outliersRemoved > 0 {
            result.append(StatInsight(
                symbol: "minus.circle",
                text: "\(analysis.outliersRemoved) unusual \(analysis.outliersRemoved == 1 ? "time" : "times") (likely a timer slip) \(analysis.outliersRemoved == 1 ? "was" : "were") left out.",
                tone: .neutral
            ))
        }

        if analysis.confidence == .low {
            result.append(StatInsight(
                symbol: "exclamationmark.triangle",
                text: "Based on only \(analysis.samples.count) shots, so the window will move as you capture more.",
                tone: .caution
            ))
        }
        return result
    }

    // MARK: Helpers

    static func secs(_ value: Double) -> String { String(format: "%.2f s", value) }
    static func range(_ lower: Double, _ upper: Double) -> String { String(format: "%.2f–%.2f s", lower, upper) }
    private static func pct(_ value: Double) -> String { String(format: "%.0f%%", value) }

    /// Drops times far outside the bulk of the data (3 × the interquartile range beyond the
    /// quartiles). Only applied with enough data to tell what's normal.
    static func trimOutliers(_ items: [(seconds: Double, points: Int)]) -> [(seconds: Double, points: Int)] {
        guard items.count >= 8 else { return items }
        let sorted = items.map(\.seconds).sorted()
        let q1 = percentile(sorted, 0.25), q3 = percentile(sorted, 0.75)
        let iqr = q3 - q1
        guard iqr > 0 else { return items }
        let lower = q1 - 3 * iqr, upper = q3 + 3 * iqr
        return items.filter { $0.seconds >= lower && $0.seconds <= upper }
    }

    /// Linear-interpolated percentile of an already sorted array (fraction 0...1).
    static func percentile(_ sorted: [Double], _ fraction: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        if sorted.count == 1 { return sorted[0] }
        let position = fraction * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down)), upper = Int(position.rounded(.up))
        return sorted[lower] + (sorted[upper] - sorted[lower]) * (position - Double(lower))
    }

    static func standardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count - 1)
        return variance.squareRoot()
    }

    /// Spearman rank correlation, with tied values sharing their average rank.
    static func spearman(_ x: [Double], _ y: [Double]) -> Double? {
        guard x.count == y.count, x.count >= 3 else { return nil }
        return pearson(ranks(x), ranks(y))
    }

    static func ranks(_ values: [Double]) -> [Double] {
        let order = values.indices.sorted { values[$0] < values[$1] }
        var ranks = [Double](repeating: 0, count: values.count)
        var i = 0
        while i < order.count {
            var j = i
            while j + 1 < order.count, values[order[j + 1]] == values[order[i]] { j += 1 }
            let average = Double(i + j) / 2 + 1
            for k in i...j { ranks[order[k]] = average }
            i = j + 1
        }
        return ranks
    }

    static func pearson(_ x: [Double], _ y: [Double]) -> Double? {
        let n = Double(x.count)
        guard n >= 2 else { return nil }
        let mx = x.reduce(0, +) / n, my = y.reduce(0, +) / n
        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for i in x.indices {
            sxy += (x[i] - mx) * (y[i] - my)
            sxx += (x[i] - mx) * (x[i] - mx)
            syy += (y[i] - my) * (y[i] - my)
        }
        guard sxx > 0, syy > 0 else { return nil }
        return sxy / (sxx * syy).squareRoot()
    }

    /// Equal-width time buckets with "round" widths (0.1, 0.25, 0.5 s…), about six across the range.
    static func makeBuckets(_ samples: [TimingSample], low: Double, high: Double) -> [TimingBucket] {
        let raw = (high - low) / 6
        let candidates = [0.02, 0.05, 0.1, 0.2, 0.25, 0.5, 1, 2, 5, 10]
        let step = candidates.first { $0 >= raw } ?? 10
        let start = (low / step).rounded(.down) * step
        let count = max(1, Int(((high - start) / step + 1e-9).rounded(.down)) + 1)
        var buckets = (0..<count).map { TimingBucket(lower: start + Double($0) * step, upper: start + Double($0 + 1) * step) }
        for sample in samples {
            let index = min(count - 1, max(0, Int(((sample.seconds - start) / step + 1e-9).rounded(.down))))
            buckets[index].tally.add(points: sample.points)
        }
        return buckets
    }
}

/// Small deterministic random source (SplitMix64) so the shuffle test is repeatable.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

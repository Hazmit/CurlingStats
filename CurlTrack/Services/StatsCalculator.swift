import Foundation

struct PlayerStatLine: Identifiable, Hashable {
    var id: UUID { playerID }
    var playerID: UUID
    var playerName: String
    var teamIsHome: Bool
    var teamName: String
    var points: Int
    var gradedShots: Int
    var drawPoints: Int
    var drawShots: Int
    var hitPoints: Int
    var hitShots: Int

    var percentage: Double? {
        guard gradedShots > 0 else { return nil }
        return (Double(points) / Double(gradedShots * 4)) * 100
    }

    var drawPercentage: Double? {
        guard drawShots > 0 else { return nil }
        return (Double(drawPoints) / Double(drawShots * 4)) * 100
    }

    var hitPercentage: Double? {
        guard hitShots > 0 else { return nil }
        return (Double(hitPoints) / Double(hitShots * 4)) * 100
    }

    var percentageLabel: String {
        guard let percentage else { return "—" }
        return String(format: "%.0f%%", percentage)
    }
}

enum StatsCalculator {
    static func playerLines(for game: Game) -> [PlayerStatLine] {
        let charted = game.shots.filter { $0.isCharted && $0.grade?.points != nil }

        var buckets: [UUID: (name: String, home: Bool, points: Int, shots: Int, drawP: Int, drawS: Int, hitP: Int, hitS: Int)] = [:]

        for shot in charted {
            guard let points = shot.grade?.points else { continue }
            let key = shot.playerID ?? UUID()
            var bucket = buckets[key] ?? (
                name: shot.playerName,
                home: shot.teamIsHome,
                points: 0,
                shots: 0,
                drawP: 0,
                drawS: 0,
                hitP: 0,
                hitS: 0
            )
            bucket.points += points
            bucket.shots += 1
            switch shot.shotType?.family {
            case .draw:
                bucket.drawP += points
                bucket.drawS += 1
            case .hit:
                bucket.hitP += points
                bucket.hitS += 1
            default:
                break
            }
            buckets[key] = bucket
        }

        return buckets.map { key, value in
            PlayerStatLine(
                playerID: key,
                playerName: value.name,
                teamIsHome: value.home,
                teamName: game.teamName(isHome: value.home),
                points: value.points,
                gradedShots: value.shots,
                drawPoints: value.drawP,
                drawShots: value.drawS,
                hitPoints: value.hitP,
                hitShots: value.hitS
            )
        }
        .sorted { lhs, rhs in
            if lhs.teamIsHome != rhs.teamIsHome {
                return lhs.teamIsHome && !rhs.teamIsHome
            }
            return (lhs.percentage ?? -1) > (rhs.percentage ?? -1)
        }
    }

    static func teamPercentage(for game: Game, isHome: Bool) -> Double? {
        let lines = playerLines(for: game).filter { $0.teamIsHome == isHome }
        let points = lines.reduce(0) { $0 + $1.points }
        let shots = lines.reduce(0) { $0 + $1.gradedShots }
        guard shots > 0 else { return nil }
        return (Double(points) / Double(shots * 4)) * 100
    }
}

// MARK: - Player detail

/// Shots and points for a slice of a player's stones. Percentage = points ÷ (4 × shots).
struct ScoreTally: Hashable {
    var shots = 0
    var points = 0

    var percentage: Double? {
        guard shots > 0 else { return nil }
        return Double(points) / Double(shots * 4) * 100
    }

    mutating func add(points newPoints: Int) {
        shots += 1
        points += newPoints
    }
}

/// How a player did with one shot type, overall and split by turn.
struct ShotTypeStat: Identifiable, Hashable {
    let type: ShotType
    var overall = ScoreTally()
    var clockwise = ScoreTally()
    var counterClockwise = ScoreTally()

    var id: ShotType { type }

    func tally(for turn: TurnHandle) -> ScoreTally {
        turn == .clockwise ? clockwise : counterClockwise
    }
}

/// Everything shown on a player's page for one game.
struct PlayerDetailStats {
    var playerID: UUID
    var playerName: String
    var teamName: String
    var teamIsHome: Bool

    var overall = ScoreTally()
    var clockwise = ScoreTally()
    var counterClockwise = ScoreTally()
    var draw = ScoreTally()
    var hit = ScoreTally()
    /// Charted stones graded X; not counted in any percentage.
    var excludedShots = 0
    /// One entry per shot type thrown, most-thrown first.
    var byType: [ShotTypeStat] = []

    func tally(for turn: TurnHandle) -> ScoreTally {
        turn == .clockwise ? clockwise : counterClockwise
    }

    /// Fraction (0...1) of this player's graded shots that were `type`.
    func share(of type: ShotType) -> Double {
        guard overall.shots > 0, let stat = byType.first(where: { $0.type == type }) else { return 0 }
        return Double(stat.overall.shots) / Double(overall.shots)
    }
}

struct StatInsight: Identifiable, Hashable {
    enum Tone { case positive, neutral, caution }

    let id = UUID()
    var symbol: String
    var text: String
    var tone: Tone
}

extension StatsCalculator {
    /// Builds a player's breakdown for `game`. Returns `nil` if the player has no stones in it.
    static func playerDetail(for game: Game, playerID: UUID) -> PlayerDetailStats? {
        let stones = game.shots.filter { $0.playerID == playerID && $0.isCharted }
        guard let first = stones.first else { return nil }

        var detail = PlayerDetailStats(
            playerID: playerID,
            playerName: first.playerName,
            teamName: game.teamName(isHome: first.teamIsHome),
            teamIsHome: first.teamIsHome
        )
        var byType: [ShotType: ShotTypeStat] = [:]

        for shot in stones {
            guard let grade = shot.grade, shot.isResolved else { continue }
            guard let points = grade.points else {
                detail.excludedShots += 1
                continue
            }
            guard let type = shot.shotType, let turn = shot.turn else { continue }

            detail.overall.add(points: points)
            switch turn {
            case .clockwise: detail.clockwise.add(points: points)
            case .counterClockwise: detail.counterClockwise.add(points: points)
            }
            switch type.family {
            case .draw: detail.draw.add(points: points)
            case .hit: detail.hit.add(points: points)
            case .other: break
            }

            var stat = byType[type] ?? ShotTypeStat(type: type)
            stat.overall.add(points: points)
            switch turn {
            case .clockwise: stat.clockwise.add(points: points)
            case .counterClockwise: stat.counterClockwise.add(points: points)
            }
            byType[type] = stat
        }

        detail.byType = byType.values.sorted { lhs, rhs in
            if lhs.overall.shots != rhs.overall.shots { return lhs.overall.shots > rhs.overall.shots }
            // Stable order for ties: the order shot types are charted in the app.
            return (ShotType.allCases.firstIndex(of: lhs.type) ?? 0) < (ShotType.allCases.firstIndex(of: rhs.type) ?? 0)
        }
        return detail
    }

    /// Fewest shots needed before a percentage is treated as meaningful in the written analysis.
    static let insightMinimumSample = 3
    /// Smallest gap, in percentage points, that is called out as a real difference.
    static let insightMinimumGap = 8.0

    /// Plain-language observations about a player's game. Only compares slices with enough shots.
    static func insights(for detail: PlayerDetailStats) -> [StatInsight] {
        guard detail.overall.shots > 0, let overallPct = detail.overall.percentage else { return [] }
        let minimum = insightMinimumSample
        var result: [StatInsight] = []

        func pct(_ value: Double?) -> String { String(format: "%.0f%%", value ?? 0) }
        func points(_ value: Double) -> String { String(format: "%.0f", abs(value)) }

        // Overall
        result.append(StatInsight(
            symbol: "chart.bar.fill",
            text: "\(detail.overall.shots) graded \(detail.overall.shots == 1 ? "shot" : "shots") at \(pct(overallPct)) overall.",
            tone: .neutral
        ))
        if detail.overall.shots < 8 {
            result.append(StatInsight(
                symbol: "exclamationmark.triangle",
                text: "Small sample, so treat these numbers as trends rather than conclusions.",
                tone: .caution
            ))
        }

        // Turn, overall
        if let cwPct = detail.clockwise.percentage, let ccwPct = detail.counterClockwise.percentage,
           detail.clockwise.shots >= minimum, detail.counterClockwise.shots >= minimum {
            let gap = cwPct - ccwPct
            if abs(gap) >= insightMinimumGap {
                let stronger = gap > 0 ? "CW" : "CCW"
                result.append(StatInsight(
                    symbol: "arrow.triangle.2.circlepath",
                    text: "Stronger with a \(stronger) turn: \(pct(max(cwPct, ccwPct))) vs \(pct(min(cwPct, ccwPct))) (\(points(gap)) points better).",
                    tone: .positive
                ))
            } else {
                result.append(StatInsight(
                    symbol: "equal.circle",
                    text: "Balanced on both turns: \(pct(cwPct)) CW, \(pct(ccwPct)) CCW.",
                    tone: .positive
                ))
            }
        } else if detail.clockwise.shots == 0 || detail.counterClockwise.shots == 0 {
            let missing = detail.clockwise.shots == 0 ? "CW" : "CCW"
            result.append(StatInsight(
                symbol: "arrow.triangle.2.circlepath",
                text: "No \(missing) shots thrown, so there's nothing to compare turns with yet.",
                tone: .neutral
            ))
        } else {
            result.append(StatInsight(
                symbol: "arrow.triangle.2.circlepath",
                text: "Too few shots on one turn (\(detail.clockwise.shots) CW, \(detail.counterClockwise.shots) CCW) to compare them.",
                tone: .neutral
            ))
        }

        // Shot mix
        if let top = detail.byType.first {
            let share = detail.share(of: top.type) * 100
            result.append(StatInsight(
                symbol: "chart.pie.fill",
                text: "Most thrown: \(top.type.displayName), \(pct(share)) of shots.",
                tone: .neutral
            ))
        }

        // Best / toughest shot types
        let qualified = detail.byType.filter { $0.overall.shots >= minimum && $0.overall.percentage != nil }
        if qualified.count >= 2,
           let best = qualified.max(by: { ($0.overall.percentage ?? 0) < ($1.overall.percentage ?? 0) }),
           let worst = qualified.min(by: { ($0.overall.percentage ?? 0) < ($1.overall.percentage ?? 0) }),
           let bestPct = best.overall.percentage, let worstPct = worst.overall.percentage,
           bestPct - worstPct >= insightMinimumGap {
            result.append(StatInsight(
                symbol: "star.fill",
                text: "Best shot: \(best.type.displayName) at \(pct(bestPct)) (\(best.overall.shots) shots).",
                tone: .positive
            ))
            result.append(StatInsight(
                symbol: "target",
                text: "Lowest-scoring shot: \(worst.type.displayName) at \(pct(worstPct)) (\(worst.overall.shots) shots).",
                tone: .caution
            ))
        }

        // Draws vs hits
        if let drawPct = detail.draw.percentage, let hitPct = detail.hit.percentage,
           detail.draw.shots >= minimum, detail.hit.shots >= minimum {
            let gap = drawPct - hitPct
            if abs(gap) >= insightMinimumGap {
                let stronger = gap > 0 ? "draws" : "hits"
                result.append(StatInsight(
                    symbol: gap > 0 ? "scope" : "bolt.fill",
                    text: "Better on \(stronger): draws \(pct(drawPct)), hits \(pct(hitPct)).",
                    tone: .positive
                ))
            } else {
                result.append(StatInsight(
                    symbol: "equal.circle",
                    text: "Draws and hits are about even: \(pct(drawPct)) and \(pct(hitPct)).",
                    tone: .positive
                ))
            }
        }

        // Biggest turn gap within a single shot type
        let turnGaps: [(stat: ShotTypeStat, gap: Double)] = detail.byType.compactMap { stat in
            guard stat.clockwise.shots >= minimum, stat.counterClockwise.shots >= minimum,
                  let cwPct = stat.clockwise.percentage, let ccwPct = stat.counterClockwise.percentage else { return nil }
            return (stat, cwPct - ccwPct)
        }
        if let biggest = turnGaps.max(by: { abs($0.gap) < abs($1.gap) }), abs(biggest.gap) >= insightMinimumGap,
           let cwPct = biggest.stat.clockwise.percentage, let ccwPct = biggest.stat.counterClockwise.percentage {
            result.append(StatInsight(
                symbol: "arrow.left.arrow.right",
                text: "Biggest turn gap is on \(biggest.stat.type.displayName): \(pct(cwPct)) CW vs \(pct(ccwPct)) CCW.",
                tone: .neutral
            ))
        }

        if detail.excludedShots > 0 {
            result.append(StatInsight(
                symbol: "minus.circle",
                text: "\(detail.excludedShots) excluded \(detail.excludedShots == 1 ? "stone" : "stones") (graded X) not counted in any percentage.",
                tone: .neutral
            ))
        }
        return result
    }
}

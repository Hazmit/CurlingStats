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

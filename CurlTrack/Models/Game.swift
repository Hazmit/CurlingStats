import Foundation
import SwiftData

@Model
final class Game {
    var id: UUID
    var formatRaw: String
    var endsScheduled: Int
    var sheetName: String
    var startedAt: Date
    var completedAt: Date?
    var statusRaw: String
    var chartingScopeRaw: String
    var chartedSideIsHome: Bool
    var homeTeamName: String
    var awayTeamName: String
    var homeColorRed: Double
    var homeColorGreen: Double
    var homeColorBlue: Double
    var awayColorRed: Double
    var awayColorGreen: Double
    var awayColorBlue: Double
    var initialHammerIsHome: Bool
    var homePowerPlayAvailable: Bool
    var awayPowerPlayAvailable: Bool
    /// Mixed doubles: which of the four guard markers (0 = 4'6\", 3 = 10'6\") this sheet uses. Nil = default.
    var mixedGuardPointRaw: Int?
    /// Mixed doubles: whether the guard sits just in front of (true) or just behind its marker. Nil = in front.
    var mixedGuardInFrontRaw: Bool?

    var homeTeam: Team?
    var awayTeam: Team?

    @Relationship(deleteRule: .cascade, inverse: \EndRecord.game)
    var ends: [EndRecord]

    @Relationship(deleteRule: .cascade, inverse: \Shot.game)
    var shots: [Shot]

    @Relationship(deleteRule: .cascade, inverse: \LSDShot.game)
    var lsdShots: [LSDShot]

    /// Snapshot of home lineup names/ids at game start for stable sequencing.
    var homeLineupJSON: Data
    var awayLineupJSON: Data

    init(
        format: GameFormat,
        endsScheduled: Int,
        sheetName: String,
        chartingScope: ChartingScope,
        chartedSideIsHome: Bool,
        homeTeam: Team,
        awayTeamName: String,
        awayTeam: Team?,
        awayColor: TeamColorToken,
        initialHammerIsHome: Bool,
        homeLineup: [LineupPlayer],
        awayLineup: [LineupPlayer]
    ) {
        self.id = UUID()
        self.formatRaw = format.rawValue
        self.endsScheduled = endsScheduled
        self.sheetName = sheetName
        self.startedAt = .now
        self.completedAt = nil
        self.statusRaw = GameStatus.inProgress.rawValue
        self.chartingScopeRaw = chartingScope.rawValue
        self.chartedSideIsHome = chartedSideIsHome
        self.homeTeamName = homeTeam.name
        self.awayTeamName = awayTeamName
        self.homeColorRed = homeTeam.colorRed
        self.homeColorGreen = homeTeam.colorGreen
        self.homeColorBlue = homeTeam.colorBlue
        self.awayColorRed = awayColor.red
        self.awayColorGreen = awayColor.green
        self.awayColorBlue = awayColor.blue
        self.initialHammerIsHome = initialHammerIsHome
        self.homePowerPlayAvailable = format == .mixedDoubles
        self.awayPowerPlayAvailable = format == .mixedDoubles
        self.mixedGuardPointRaw = nil
        self.mixedGuardInFrontRaw = nil
        self.homeTeam = homeTeam
        self.awayTeam = awayTeam
        self.ends = []
        self.shots = []
        self.lsdShots = []
        self.homeLineupJSON = (try? JSONEncoder().encode(homeLineup)) ?? Data()
        self.awayLineupJSON = (try? JSONEncoder().encode(awayLineup)) ?? Data()
    }

    var format: GameFormat {
        get { GameFormat(rawValue: formatRaw) ?? .fours }
        set { formatRaw = newValue.rawValue }
    }

    var status: GameStatus {
        get { GameStatus(rawValue: statusRaw) ?? .inProgress }
        set { statusRaw = newValue.rawValue }
    }

    var chartingScope: ChartingScope {
        get { ChartingScope(rawValue: chartingScopeRaw) ?? .myTeam }
        set { chartingScopeRaw = newValue.rawValue }
    }

    var homeColor: TeamColorToken {
        TeamColorToken(
            name: homeTeamName,
            red: homeColorRed,
            green: homeColorGreen,
            blue: homeColorBlue
        )
    }

    var awayColor: TeamColorToken {
        TeamColorToken(
            name: awayTeamName,
            red: awayColorRed,
            green: awayColorGreen,
            blue: awayColorBlue
        )
    }

    var sortedEnds: [EndRecord] {
        ends.sorted { $0.number < $1.number }
    }

    var currentEnd: EndRecord? {
        sortedEnds.last { !$0.isComplete } ?? sortedEnds.last
    }

    var homeTotal: Int {
        sortedEnds.compactMap(\.homeScore).reduce(0, +)
    }

    var awayTotal: Int {
        sortedEnds.compactMap(\.awayScore).reduce(0, +)
    }

    var homeLineup: [LineupPlayer] {
        (try? JSONDecoder().decode([LineupPlayer].self, from: homeLineupJSON)) ?? []
    }

    var awayLineup: [LineupPlayer] {
        (try? JSONDecoder().decode([LineupPlayer].self, from: awayLineupJSON)) ?? []
    }

    func lineup(isHome: Bool) -> [LineupPlayer] {
        isHome ? homeLineup : awayLineup
    }

    func teamName(isHome: Bool) -> String {
        isHome ? homeTeamName : awayTeamName
    }

    static let maxTeamNameLength = 40

    /// Renames the opponent for this game only. A saved team (if one was used) is not changed.
    /// Blank names are rejected so the scoreboard never shows an empty team.
    @discardableResult
    func renameOpponent(to newName: String) -> Bool {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        awayTeamName = String(trimmed.prefix(Game.maxTeamNameLength))
        return true
    }

    /// Changes a team's colour for this game only. A saved team's own colour is not changed.
    func setColor(isHome: Bool, to token: TeamColorToken) {
        if isHome {
            homeColorRed = token.red
            homeColorGreen = token.green
            homeColorBlue = token.blue
        } else {
            awayColorRed = token.red
            awayColorGreen = token.green
            awayColorBlue = token.blue
        }
    }

    // MARK: Mixed doubles setup

    /// Index into `MixedDoublesSetup.guardDistances`.
    var mixedGuardPoint: Int {
        get {
            let raw = mixedGuardPointRaw ?? MixedDoublesSetup.defaultGuardPoint
            return min(max(raw, 0), MixedDoublesSetup.guardDistances.count - 1)
        }
        set { mixedGuardPointRaw = min(max(newValue, 0), MixedDoublesSetup.guardDistances.count - 1) }
    }

    var mixedGuardInFront: Bool {
        get { mixedGuardInFrontRaw ?? true }
        set { mixedGuardInFrontRaw = newValue }
    }

    /// True once `isHome` has used its one Power Play (optionally ignoring `end`, so it can be re-chosen there).
    func hasUsedPowerPlay(isHome: Bool, excluding end: EndRecord? = nil) -> Bool {
        ends.contains { candidate in
            candidate.id != end?.id && (isHome ? candidate.powerPlayUsedByHome : candidate.powerPlayUsedByAway)
        }
    }

    /// A team may use its Power Play once per game, never in an extra end.
    func canUsePowerPlay(isHome: Bool, in end: EndRecord) -> Bool {
        format == .mixedDoubles && end.number <= endsScheduled && !hasUsedPowerPlay(isHome: isHome, excluding: end)
    }

    func shouldChart(isHome: Bool) -> Bool {
        switch chartingScope {
        case .bothTeams: return true
        case .myTeam: return isHome == chartedSideIsHome
        }
    }
}

struct LineupPlayer: Codable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var positionRaw: String

    var position: PlayerPosition {
        PlayerPosition(rawValue: positionRaw) ?? .lead
    }

    init(id: UUID = UUID(), name: String, position: PlayerPosition) {
        self.id = id
        self.name = name
        self.positionRaw = position.rawValue
    }

    init(player: Player) {
        self.id = player.id
        self.name = player.name
        self.positionRaw = player.preferredPositionRaw
    }
}

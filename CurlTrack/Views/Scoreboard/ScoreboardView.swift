import SwiftUI

struct ScoreboardView: View {
    let game: Game
    /// When set, completed ends become tappable so their score can be corrected.
    var onSelectEnd: ((EndRecord) -> Void)? = nil

    private var ends: [EndRecord] { game.sortedEnds }
    private var hasEditableEnds: Bool { onSelectEnd != nil && ends.contains(where: \.isComplete) }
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

            if hasEditableEnds {
                Label("Tap a finished end to correct its score", systemImage: "hand.tap")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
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
                endCell("\(number)", number: number, emphasis: true)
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
                endCell(value, number: number, hammer: hasHammer)
            }

            cell("\(total)", width: 40, emphasis: true)
        }
        .foregroundStyle(CurlTheme.houseWhite)
    }

    /// A per-end cell; tappable (to edit that end's score) once the end is complete.
    @ViewBuilder
    private func endCell(_ text: String, number: Int, emphasis: Bool = false, hammer: Bool = false) -> some View {
        if let onSelectEnd, let end = ends.first(where: { $0.number == number }), end.isComplete {
            Button {
                onSelectEnd(end)
            } label: {
                cell(text, width: 36, emphasis: emphasis, hammer: hammer)
                    .background(CurlTheme.iceFog.opacity(0.08))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit end \(number) score")
        } else {
            cell(text, width: 36, emphasis: emphasis, hammer: hammer)
        }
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
    /// The end currently being played.
    let end: EndRecord
    /// When set, recorded shots become tappable so they can be corrected.
    var onSelectShot: ((Shot) -> Void)? = nil

    /// An earlier end the user has chosen to look at; `nil` follows the current end.
    @State private var viewedEnd: EndRecord?

    private var shownEnd: EndRecord { viewedEnd ?? end }

    /// Ends that have at least one charted stone recorded, oldest first.
    private var endsWithShots: [EndRecord] {
        game.sortedEnds.filter { record in
            record.shots.contains { $0.isCharted && $0.isResolved }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            // Stones from a team that isn't being charted are auto-delivered and stay out of the log.
            let chartedShots = shownEnd.sortedShots.filter(\.isCharted)
            if chartedShots.isEmpty {
                Text("No shots yet.")
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            } else {
                ForEach(chartedShots) { shot in
                    row(for: shot)
                }
                if onSelectShot != nil, chartedShots.contains(where: \.isResolved) {
                    Label("Tap a shot to correct it", systemImage: "hand.tap")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
                        .padding(.top, 2)
                }
            }
        }
        .padding(16)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onChange(of: end.id) { _, _ in
            // A new end started: go back to following it.
            viewedEnd = nil
        }
    }

    private var header: some View {
        HStack {
            Text("End \(shownEnd.number) shots")
                .font(.system(size: 16, weight: .bold, design: .serif))
                .foregroundStyle(CurlTheme.houseWhite)
            Spacer()
            if endsWithShots.count > 1 || viewedEnd != nil {
                Menu {
                    ForEach(endsWithShots.reversed()) { candidate in
                        Button {
                            viewedEnd = candidate.id == end.id ? nil : candidate
                        } label: {
                            if candidate.id == shownEnd.id {
                                Label(endTitle(candidate), systemImage: "checkmark")
                            } else {
                                Text(endTitle(candidate))
                            }
                        }
                    }
                } label: {
                    Label("Ends", systemImage: "list.bullet")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(CurlTheme.iceDeep.opacity(0.6), in: Capsule())
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.9))
                }
            }
        }
    }

    private func endTitle(_ candidate: EndRecord) -> String {
        candidate.id == end.id ? "End \(candidate.number) (current)" : "End \(candidate.number)"
    }

    @ViewBuilder
    private func row(for shot: Shot) -> some View {
        if let onSelectShot, shot.isResolved {
            Button {
                onSelectShot(shot)
            } label: {
                rowContent(for: shot, showsChevron: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit stone \(shot.stoneNumber), \(shot.playerName)")
        } else {
            rowContent(for: shot, showsChevron: false)
        }
    }

    private func rowContent(for shot: Shot, showsChevron: Bool) -> some View {
        HStack(spacing: 10) {
            Text("\(shot.stoneNumber)")
                .font(.caption.weight(.bold))
                .frame(width: 20)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.6))
            Circle()
                .fill(shot.teamIsHome ? game.homeColor.color : game.awayColor.color)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(shot.playerName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                if let note = shot.notes, !note.isEmpty {
                    Label(note, systemImage: "note.text")
                        .labelStyle(NoteLabelStyle())
                        .font(.caption)
                        .foregroundStyle(CurlTheme.accentGold.opacity(0.85))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer()
            if shot.isResolved {
                Text(shot.shotType?.code ?? "—")
                    .font(.caption.weight(.bold))
                Text(shot.turn?.code ?? "")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                Text(shot.grade?.label ?? "—")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(CurlTheme.gradeColors[shot.grade ?? .excluded] ?? .secondary)
                    .frame(minWidth: 14)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.35))
                }
            } else {
                Text("…")
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.4))
            }
        }
        .padding(.vertical, 3)
        .foregroundStyle(CurlTheme.houseWhite)
    }
}

/// Small leading icon with wrapping text, used for shot notes in the log.
private struct NoteLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            configuration.icon
                .font(.caption2)
            configuration.title
        }
    }
}

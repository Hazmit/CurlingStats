import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \Game.startedAt, order: .reverse) private var games: [Game]
    @Query(sort: \Team.createdAt) private var teams: [Team]

    private var activeGames: [Game] {
        games.filter { $0.status == .inProgress }
    }

    private var recentGames: [Game] {
        Array(games.filter { $0.status == .completed }.prefix(5))
    }

    var body: some View {
        ZStack {
            IceBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    primaryActions
                    if !activeGames.isEmpty {
                        section(title: "In progress") {
                            ForEach(activeGames) { game in
                                NavigationLink(value: game.id) {
                                    GameRowCard(game: game)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    section(title: "Teams") {
                        if teams.isEmpty {
                            Text("Create a team to start charting.")
                                .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                        } else {
                            ForEach(teams) { team in
                                NavigationLink {
                                    TeamDetailView(team: team)
                                } label: {
                                    TeamRowCard(team: team)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !recentGames.isEmpty {
                        section(title: "Recent") {
                            ForEach(recentGames) { game in
                                NavigationLink(value: game.id) {
                                    GameRowCard(game: game)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("CurlTrack")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationDestination(for: UUID.self) { id in
            if let game = games.first(where: { $0.id == id }) {
                LiveGameView(game: game)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CURLTRACK")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .tracking(3)
                .foregroundStyle(CurlTheme.accentGold)
            Text("Chart the sheet.")
                .font(.system(size: 34, weight: .bold, design: .serif))
                .foregroundStyle(CurlTheme.houseWhite)
            Text("Record fours or mixed doubles — shot type, turn, grade, and ice times.")
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundStyle(CurlTheme.iceFog.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var primaryActions: some View {
        VStack(spacing: 12) {
            NavigationLink {
                NewGameView()
            } label: {
                Label("Start game", systemImage: "flag.checkered")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(PrimaryIceButtonStyle())
            .disabled(teams.isEmpty)

            NavigationLink {
                TeamsListView()
            } label: {
                Label("Manage teams", systemImage: "person.3")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(SecondaryIceButtonStyle())

            NavigationLink {
                TimingAnalysisView()
            } label: {
                Label("Timing analysis", systemImage: "stopwatch")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(SecondaryIceButtonStyle())
        }
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.6))
            content()
        }
    }
}

struct GameRowCard: View {
    let game: Game

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(game.homeTeamName) vs \(game.awayTeamName)")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("\(game.format.displayName) · End \(game.currentEnd?.number ?? 1) · \(game.sheetName)")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(game.homeTotal)–\(game.awayTotal)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(CurlTheme.accentGold)
                Text(game.status == .inProgress ? "Live" : "Final")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(game.status == .inProgress ? CurlTheme.success : CurlTheme.iceFog.opacity(0.6))
            }
        }
        .padding(16)
        .background(CurlTheme.iceMid.opacity(0.75), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(CurlTheme.iceFog.opacity(0.12), lineWidth: 1)
        )
    }
}

struct TeamRowCard: View {
    let team: Team

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(team.color)
                .frame(width: 14, height: 14)
                .overlay(Circle().stroke(CurlTheme.houseWhite.opacity(0.4), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(team.name)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("\(team.sortedPlayers.count) players · \(team.formatPreference.displayName)")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(CurlTheme.iceFog.opacity(0.45))
        }
        .padding(14)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct PrimaryIceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(CurlTheme.iceDeep)
            .background(CurlTheme.accentGold.opacity(configuration.isPressed ? 0.85 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SecondaryIceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(CurlTheme.houseWhite)
            .background(CurlTheme.iceMid.opacity(configuration.isPressed ? 0.9 : 0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(CurlTheme.iceFog.opacity(0.2), lineWidth: 1)
            )
    }
}

#Preview {
    NavigationStack { HomeView() }
        .modelContainer(PreviewSupport.container)
        .preferredColorScheme(.dark)
}

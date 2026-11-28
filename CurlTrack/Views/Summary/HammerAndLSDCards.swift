import SwiftData
import SwiftUI

// MARK: - Team colours

/// Lets the user change each team's colour for this game after it was created.
struct TeamColorCard: View {
    @Bindable var game: Game

    private var sameColor: Bool {
        let h = game.homeColor, a = game.awayColor
        return abs(h.red - a.red) + abs(h.green - a.green) + abs(h.blue - a.blue) < 0.02
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Team colors")
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("Changes the colors for this game only. Your saved teams keep theirs.")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
            }

            colorRow(isHome: true)
            colorRow(isHome: false)

            if sameColor {
                Label("Both teams are the same color, which makes the scoreboard harder to read.", systemImage: "exclamationmark.triangle")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(CurlTheme.accentGold.opacity(0.9))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func colorRow(isHome: Bool) -> some View {
        let current = isHome ? game.homeColor : game.awayColor
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(current.color)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(CurlTheme.houseWhite.opacity(0.4), lineWidth: 1))
                Text(game.teamName(isHome: isHome))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CurlTheme.houseWhite)
                    .lineLimit(1)
            }
            HStack(spacing: 10) {
                ForEach(TeamColorToken.presets, id: \.name) { preset in
                    swatch(preset, isHome: isHome, current: current)
                }
                Spacer(minLength: 0)
                ColorPicker(
                    "Custom color for \(game.teamName(isHome: isHome))",
                    selection: Binding(
                        get: { current.color },
                        set: { game.setColor(isHome: isHome, to: Self.token(from: $0)) }
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
                .frame(width: 30, height: 30)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CurlTheme.iceDeep.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func swatch(_ preset: TeamColorToken, isHome: Bool, current: TeamColorToken) -> some View {
        let selected = abs(preset.red - current.red) + abs(preset.green - current.green) + abs(preset.blue - current.blue) < 0.02
        return Button {
            game.setColor(isHome: isHome, to: preset)
        } label: {
            Circle()
                .fill(preset.color)
                .frame(width: 26, height: 26)
                .overlay(Circle().stroke(CurlTheme.houseWhite.opacity(0.35), lineWidth: 1))
                .overlay(
                    Circle()
                        .stroke(CurlTheme.accentGold, lineWidth: 2.5)
                        .padding(-4)
                        .opacity(selected ? 1 : 0)
                )
                .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(preset.name) for \(game.teamName(isHome: isHome))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private static func token(from color: Color) -> TeamColorToken {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return TeamColorToken(name: "Custom", red: Double(r), green: Double(g), blue: Double(b))
    }
}

// MARK: - First-end hammer

/// Lets the user choose (or correct) who had hammer in the first end from the game summary.
struct HammerCard: View {
    @Bindable var game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("First-end hammer")
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(CurlTheme.houseWhite)
                Text("Later ends follow the scores. Anything already charted is kept.")
                    .font(.caption)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
            }

            HStack(spacing: 10) {
                option(isHome: true)
                option(isHome: false)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func option(isHome: Bool) -> some View {
        let selected = game.initialHammerIsHome == isHome
        let color = isHome ? game.homeColor.color : game.awayColor.color
        return Button {
            guard !selected else { return }
            GameEngine.setFirstEndHammer(isHome: isHome, game: game)
        } label: {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 12, height: 12)
                Text(game.teamName(isHome: isHome))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? CurlTheme.accentGold : CurlTheme.iceFog.opacity(0.35))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                selected ? CurlTheme.accentGold.opacity(0.18) : CurlTheme.iceDeep.opacity(0.55),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? CurlTheme.accentGold : Color.clear, lineWidth: 1.5)
            )
            .foregroundStyle(CurlTheme.houseWhite)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(game.teamName(isHome: isHome)) has first-end hammer")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Last shot draw

/// Lists the game's LSD stones and lets the user add, edit and delete them.
struct LSDCard: View {
    @Bindable var game: Game
    @AppStorage("lsdUnit") private var unit: LSDUnit = .centimeters

    @State private var showingAdd = false
    @State private var editing: LSDShot?

    private var entries: [LSDShot] { game.sortedLSDShots }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Last shot draw")
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(CurlTheme.houseWhite)
                    Text("Distance from the button, closest first.")
                        .font(.caption)
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
                }
                Spacer()
                Picker("Units", selection: $unit) {
                    ForEach(LSDUnit.allCases) { Text($0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 100)
            }

            if entries.isEmpty {
                Text("No LSD shots saved for this game.")
                    .font(.subheadline)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        row(entry, isClosest: index == 0)
                    }
                }
                Label("Tap an entry to edit or delete it", systemImage: "hand.tap")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
            }

            hammerSuggestion

            Button {
                showingAdd = true
            } label: {
                Label("Add LSD shot", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(CurlTheme.accentGold, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(CurlTheme.iceDeep)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .sheet(isPresented: $showingAdd) {
            LSDEntrySheet(game: game, entry: nil, unit: unit)
        }
        .sheet(item: $editing) { entry in
            LSDEntrySheet(game: game, entry: entry, unit: unit)
        }
    }

    private func row(_ entry: LSDShot, isClosest: Bool) -> some View {
        Button {
            editing = entry
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(entry.teamIsHome ? game.homeColor.color : game.awayColor.color)
                    .frame(width: 12, height: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.playerName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CurlTheme.houseWhite)
                        .lineLimit(1)
                    Text(game.teamName(isHome: entry.teamIsHome))
                        .font(.caption)
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                        .lineLimit(1)
                }
                Spacer()
                if isClosest && entries.count > 1 {
                    Text("CLOSEST")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(CurlTheme.accentGold.opacity(0.2), in: Capsule())
                        .foregroundStyle(CurlTheme.accentGold)
                }
                Text(unit.format(centimeters: entry.distanceCentimeters))
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(isClosest ? CurlTheme.accentGold : CurlTheme.houseWhite)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.4))
            }
            .padding(12)
            .background(CurlTheme.iceDeep.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// When both teams have an LSD stone, say who is closer and offer to apply it as hammer.
    @ViewBuilder
    private var hammerSuggestion: some View {
        if let winnerIsHome = game.lsdHammerWinnerIsHome {
            let winner = game.teamName(isHome: winnerIsHome)
            if game.initialHammerIsHome == winnerIsHome {
                Label("\(winner) has the closest stone and first-end hammer.", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(CurlTheme.success)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Label("\(winner) has the closest stone.", systemImage: "info.circle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.85))
                    Button("Give \(winner) first-end hammer") {
                        GameEngine.setFirstEndHammer(isHome: winnerIsHome, game: game)
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .tint(CurlTheme.accentGold)
                }
            }
        }
    }
}

// MARK: - Add / edit sheet

struct LSDEntrySheet: View {
    @Bindable var game: Game
    let entry: LSDShot?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private enum PlayerChoice: Hashable {
        case lineup(UUID)
        case other
    }

    @State private var teamIsHome: Bool
    @State private var choice: PlayerChoice
    @State private var customName: String
    @State private var distanceText: String
    @State private var unit: LSDUnit
    @State private var confirmDelete = false
    @FocusState private var distanceFocused: Bool

    init(game: Game, entry: LSDShot?, unit: LSDUnit) {
        self.game = game
        self.entry = entry
        _unit = State(initialValue: unit)

        let side = entry?.teamIsHome ?? true
        _teamIsHome = State(initialValue: side)

        let lineup = game.lineup(isHome: side)
        if let entry {
            if let id = entry.playerID, lineup.contains(where: { $0.id == id }) {
                _choice = State(initialValue: .lineup(id))
                _customName = State(initialValue: "")
            } else {
                _choice = State(initialValue: .other)
                _customName = State(initialValue: entry.playerName)
            }
            _distanceText = State(initialValue: String(format: "%.1f", unit.fromCentimeters(entry.distanceCentimeters)))
        } else {
            _choice = State(initialValue: lineup.first.map { .lineup($0.id) } ?? .other)
            _customName = State(initialValue: "")
            _distanceText = State(initialValue: "")
        }
    }

    private var lineup: [LineupPlayer] { game.lineup(isHome: teamIsHome) }

    private var parsedCentimeters: Double? {
        LSDService.centimeters(fromText: distanceText, unit: unit)
    }

    private var resolvedPlayer: (id: UUID?, name: String)? {
        switch choice {
        case .lineup(let id):
            guard let player = lineup.first(where: { $0.id == id }) else { return nil }
            return (player.id, player.name)
        case .other:
            guard let name = LSDService.normalizedName(customName) else { return nil }
            return (nil, name)
        }
    }

    private var canSave: Bool { parsedCentimeters != nil && resolvedPlayer != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Team") {
                    Picker("Team", selection: $teamIsHome) {
                        Text(game.homeTeamName).tag(true)
                        Text(game.awayTeamName).tag(false)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: teamIsHome) { _, _ in
                        // The old choice belongs to the other team's lineup.
                        choice = lineup.first.map { .lineup($0.id) } ?? .other
                        customName = ""
                    }
                }

                Section("Thrown by") {
                    Picker("Player", selection: $choice) {
                        ForEach(lineup) { player in
                            Text(player.name).tag(PlayerChoice.lineup(player.id))
                        }
                        Text("Someone else…").tag(PlayerChoice.other)
                    }
                    if choice == .other {
                        TextField("Player name", text: $customName)
                            .textInputAutocapitalization(.words)
                    }
                }

                Section {
                    HStack {
                        TextField("0.0", text: $distanceText)
                            .keyboardType(.decimalPad)
                            .focused($distanceFocused)
                            .font(.title3.monospacedDigit())
                        Picker("Units", selection: $unit) {
                            ForEach(LSDUnit.allCases) { Text($0.symbol).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 100)
                    }
                } header: {
                    Text("Distance from the button")
                } footer: {
                    if !distanceText.isEmpty, parsedCentimeters == nil {
                        Text("Enter a distance of 0 or more (up to \(Int(unit.fromCentimeters(LSDService.maxDistanceCentimeters))) \(unit.symbol)).")
                            .foregroundStyle(.red)
                    } else {
                        Text("Measured from the centre of the button to the stone.")
                    }
                }

                if entry != nil {
                    Section {
                        Button("Delete LSD shot", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(entry == nil ? "Add LSD shot" : "Edit LSD shot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { distanceFocused = false }
                }
            }
            .confirmationDialog("Delete this LSD shot?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let entry {
                        LSDService.delete(entry, from: game, context: modelContext)
                    }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        guard let cm = parsedCentimeters, let player = resolvedPlayer else { return }
        if let entry {
            LSDService.update(entry, distanceCentimeters: cm, teamIsHome: teamIsHome, playerID: player.id, playerName: player.name)
        } else {
            LSDService.add(
                to: game,
                distanceCentimeters: cm,
                teamIsHome: teamIsHome,
                playerID: player.id,
                playerName: player.name,
                context: modelContext
            )
        }
        dismiss()
    }
}

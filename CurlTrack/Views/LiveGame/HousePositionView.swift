import SwiftUI

// MARK: - Tabs

enum GameTab: String, CaseIterable, Identifiable {
    case status = "Game status"
    case house = "House position"

    var id: String { rawValue }
}

/// Switches the lower part of the live game screen between the game status and the house position.
struct GameTabsPanel<Status: View, House: View>: View {
    @Binding var selection: GameTab
    @ViewBuilder var status: () -> Status
    @ViewBuilder var house: () -> House

    var body: some View {
        VStack(spacing: 14) {
            Picker("View", selection: $selection) {
                ForEach(GameTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)

            switch selection {
            case .status:
                status()
            case .house:
                house()
            }
        }
    }
}

// MARK: - House position

/// Editable overhead view of the house for one shot. It starts from the position the last saved
/// shot left behind; rocks can be added, moved or removed (takeouts) and the broom position marked.
struct HousePositionView: View {
    let game: Game
    let end: EndRecord
    /// The stone waiting to be charted, if any.
    let currentShot: Shot?
    var draft: HouseDraft

    private enum Tool: String, CaseIterable, Identifiable {
        case rocks = "Rocks"
        case broom = "Broom"
        var id: String { rawValue }
    }

    @State private var selectedShotID: UUID?
    @State private var tool: Tool = .rocks
    @State private var armed: StoneRef?
    @State private var selectedRockID: String?
    @State private var showingSetup = false
    @State private var chosenCaller: Bool?

    private var chartedShots: [Shot] { HouseLogic.chartedShots(in: end) }

    /// The shot the position belongs to when the user hasn't picked another one.
    private var followedShot: Shot? {
        currentShot ?? chartedShots.last(where: \.isResolved) ?? chartedShots.last
    }

    private var target: Shot? {
        if let selectedShotID, let picked = chartedShots.first(where: { $0.id == selectedShotID }) {
            return picked
        }
        return followedShot
    }

    private var targetIndex: Int? {
        guard let target else { return nil }
        return chartedShots.firstIndex(where: { $0.id == target.id })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if HouseLogic.isMixedDoubles(end) {
                setupCard
            }

            if let target {
                shotPicker(for: target)

                HouseBoardView(
                    homeColor: game.homeColor.color,
                    awayColor: game.awayColor.color,
                    rocks: draft.rocks,
                    broom: draft.broom,
                    selectedRockID: selectedRockID,
                    flipped: HouseLogic.isHouseAtTop(end),
                    label: { rock in HouseLogic.label(forStone: rock.stoneNumber, teamIsHome: rock.teamIsHome, in: end) },
                    onTapBoard: { x, y in handleBoardTap(x: x, y: y) },
                    onSelectRock: { id in
                        selectedRockID = id
                        armed = nil
                    },
                    onMoveRock: { id, x, y in draft.moveRock(id: id, x: x, y: y) },
                    onMoveBroom: { x, y in draft.setBroom(x: x, y: y) }
                )
                .frame(maxWidth: 320)
                .frame(maxWidth: .infinity)

                Picker("Tool", selection: $tool) {
                    ForEach(Tool.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                switch tool {
                case .rocks:
                    rockTools(target: target)
                case .broom:
                    broomTools
                }

                actions(for: target)
            } else {
                Text("No shots to place yet.")
                    .font(.subheadline)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CurlTheme.iceMid.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onAppear { syncDraft() }
        .onChange(of: target?.id) { _, _ in syncDraft() }
        .onChange(of: currentShot?.id) { _, _ in selectedShotID = nil }
        .onChange(of: tool) { _, _ in
            armed = nil
            selectedRockID = nil
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("End \(end.number) house")
                .font(.system(size: 16, weight: .bold, design: .serif))
                .foregroundStyle(CurlTheme.houseWhite)
            Text("Starts from the last saved position. Add or remove rocks, then save.")
                .font(.caption)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.65))
        }
    }

    private func shotPicker(for target: Shot) -> some View {
        let index = targetIndex ?? 0
        let isCurrent = target.id == currentShot?.id
        return HStack(spacing: 8) {
            Button {
                step(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 32, height: 32)
            }
            .disabled(index <= 0)
            .accessibilityLabel("Previous shot")

            VStack(spacing: 2) {
                Text("After stone \(target.stoneNumber) · \(game.teamName(isHome: target.teamIsHome))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CurlTheme.houseWhite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subtitle(for: target, isCurrent: isCurrent))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(isCurrent ? CurlTheme.accentGold : CurlTheme.iceFog.opacity(0.6))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)

            Button {
                step(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 32, height: 32)
            }
            .disabled(index >= chartedShots.count - 1)
            .accessibilityLabel("Next shot")
        }
        .buttonStyle(.plain)
        .foregroundStyle(CurlTheme.iceFog)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(CurlTheme.iceDeep.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func subtitle(for target: Shot, isCurrent: Bool) -> String {
        var parts = [target.playerName]
        if isCurrent {
            parts.append("current shot")
        } else if target.housePositionJSON != nil {
            parts.append("saved")
        }
        return parts.joined(separator: " · ")
    }

    private func step(by offset: Int) {
        guard let index = targetIndex else { return }
        let next = index + offset
        guard chartedShots.indices.contains(next) else { return }
        let picked = chartedShots[next]
        selectedShotID = picked.id == followedShot?.id ? nil : picked.id
    }

    // MARK: - Rocks

    private func rockTools(target: Shot) -> some View {
        let thrown = HouseLogic.thrownStones(by: target, in: end)
        let onBoard = Set(draft.rocks.map(\.id))

        return VStack(alignment: .leading, spacing: 10) {
            trayRow(isHome: true, thrown: thrown, onBoard: onBoard)
            trayRow(isHome: false, thrown: thrown, onBoard: onBoard)

            if let selectedRockID, let rock = draft.rocks.first(where: { $0.id == selectedRockID }) {
                Button(role: .destructive) {
                    draft.removeRock(id: rock.id)
                    self.selectedRockID = nil
                } label: {
                    Label(
                        "Remove \(game.teamName(isHome: rock.teamIsHome)) \(stoneDescription(teamIsHome: rock.teamIsHome, number: rock.stoneNumber))",
                        systemImage: "xmark.circle"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(CurlTheme.ringRed.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(Color(red: 1.0, green: 0.62, blue: 0.62))
                }
                .buttonStyle(.plain)
            } else if let armed {
                Label(
                    "Tap the sheet to place \(game.teamName(isHome: armed.teamIsHome)) \(stoneDescription(teamIsHome: armed.teamIsHome, number: armed.number))",
                    systemImage: "hand.tap"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(CurlTheme.accentGold)
            } else {
                Label("Pick a stone to place it. Tap a rock to remove it after a takeout, or drag it to move it.", systemImage: "info.circle")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
            }
        }
    }

    private func trayRow(isHome: Bool, thrown: Set<StoneRef>, onBoard: Set<String>) -> some View {
        let color = isHome ? game.homeColor.color : game.awayColor.color
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 10, height: 10)
                Text(game.teamName(isHome: isHome))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.85))
                    .lineLimit(1)
            }
            HStack(spacing: 8) {
                ForEach(trayNumbers, id: \.self) { number in
                    chip(StoneRef(teamIsHome: isHome, number: number), color: color, thrown: thrown, onBoard: onBoard)
                }
            }
        }
    }

    private func chip(_ stone: StoneRef, color: Color, thrown: Set<StoneRef>, onBoard: Set<String>) -> some View {
        let isThrown = thrown.contains(stone)
        let placed = onBoard.contains(stone.id)
        let isArmed = armed == stone
        let isSelected = selectedRockID == stone.id

        return Button {
            if placed {
                selectedRockID = isSelected ? nil : stone.id
                armed = nil
            } else {
                armed = isArmed ? nil : stone
                selectedRockID = nil
            }
        } label: {
            Text(HouseLogic.label(forStone: stone.number, teamIsHome: stone.teamIsHome, in: end))
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .frame(width: 32, height: 32)
                .foregroundStyle(placed ? Color.white : color)
                .background(Circle().fill(placed ? color : color.opacity(0.18)))
                .overlay(
                    Circle().stroke(
                        isArmed || isSelected ? CurlTheme.accentGold : color.opacity(placed ? 0.9 : 0.7),
                        lineWidth: isArmed || isSelected ? 3 : 1.5
                    )
                )
                .opacity(isThrown ? 1 : 0.28)
        }
        .buttonStyle(.plain)
        .disabled(!isThrown)
        .accessibilityLabel("\(game.teamName(isHome: stone.teamIsHome)) \(stoneDescription(teamIsHome: stone.teamIsHome, number: stone.number))")
        .accessibilityValue(placed ? "On the sheet" : (isThrown ? "Available" : "Not thrown yet"))
        .accessibilityAddTraits(isArmed || isSelected ? .isSelected : [])
    }

    /// Mixed doubles ends also have each team's positioned stone, shown as chip 0 (A or B).
    private var trayNumbers: [Int] {
        let first = HouseLogic.isMixedDoubles(end) ? 0 : 1
        return Array(first...game.format.stonesPerTeamPerEnd)
    }

    private func stoneDescription(teamIsHome: Bool, number: Int) -> String {
        number == 0
            ? "setup stone \(HouseLogic.label(forStone: 0, teamIsHome: teamIsHome, in: end))"
            : "stone \(number)"
    }

    // MARK: - Mixed doubles setup

    private var currentPlacement: MixedPlacement {
        end.mixedPlacement ?? .positionA
    }

    private var endHasSavedPositions: Bool {
        end.shots.contains { $0.housePositionJSON != nil }
    }

    private var anyPowerPlayAvailable: Bool {
        game.canUsePowerPlay(isHome: true, in: end) || game.canUsePowerPlay(isHome: false, in: end)
    }

    private var setupSummary: String {
        let guardTeam = game.teamName(isHome: !end.hammerIsHome)
        let houseTeam = game.teamName(isHome: end.hammerIsHome)
        return "Guard (A): \(guardTeam) · House (B): \(houseTeam)"
    }

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Setup stones · \(currentPlacement.displayName)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CurlTheme.houseWhite)
                    Text(setupSummary)
                        .font(.caption)
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.7))
                    if !showingSetup, !endHasSavedPositions, anyPowerPlayAvailable {
                        Text("New end: tap Change to use a Power Play.")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(CurlTheme.accentGold)
                    }
                }
                Spacer(minLength: 8)
                Button(showingSetup ? "Done" : "Change") {
                    withAnimation(.snappy(duration: 0.2)) { showingSetup.toggle() }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(CurlTheme.iceDeep.opacity(0.7), in: Capsule())
                .foregroundStyle(CurlTheme.iceFog)
                .buttonStyle(.plain)
            }

            if showingSetup {
                setupControls
            }
        }
        .padding(12)
        .background(CurlTheme.iceDeep.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var setupControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach(MixedPlacement.setupChoices) { choice in
                    placementButton(choice)
                }
            }

            if currentPlacement.isPowerPlay {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Power Play called by")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.75))
                    HStack(spacing: 8) {
                        callerButton(isHome: true)
                        callerButton(isHome: false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Power Play (once per game)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.75))
                HStack(spacing: 8) {
                    powerPlayStatus(isHome: true)
                    powerPlayStatus(isHome: false)
                }
            }

            HStack(spacing: 10) {
                Text("Guard marker")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.75))
                Spacer(minLength: 4)
                Picker("Guard marker", selection: Binding(
                    get: { game.mixedGuardPoint },
                    set: { applyGuard(point: $0, inFront: game.mixedGuardInFront) }
                )) {
                    ForEach(MixedDoublesSetup.guardLabels.indices, id: \.self) { index in
                        Text(MixedDoublesSetup.guardLabels[index]).tag(index)
                    }
                }
                .pickerStyle(.menu)
                Picker("Guard side", selection: Binding(
                    get: { game.mixedGuardInFront },
                    set: { applyGuard(point: game.mixedGuardPoint, inFront: $0) }
                )) {
                    Text("In front").tag(true)
                    Text("Behind").tag(false)
                }
                .pickerStyle(.menu)
            }

            Button {
                draft.restoreSetup(for: end)
                selectedRockID = nil
                armed = nil
            } label: {
                Label("Put setup stones back", systemImage: "arrow.counterclockwise")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(CurlTheme.iceDeep.opacity(0.7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(CurlTheme.iceFog)
            }
            .buttonStyle(.plain)

            Text(setupFootnote)
                .font(.caption2.weight(.medium))
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
        }
    }

    private var setupFootnote: String {
        var text = "Guard (A) belongs to the team throwing first and sits on the centre line by one of the sheet's four markers, the same one all game. House stone (B) belongs to the team with the last stone. A Power Play moves both to one side of the house (left or right as shown on the board) and can be used once per game, not in an extra end. Positions are approximate; drag a stone to fine-tune it."
        if end.number > game.endsScheduled {
            text += " Power Play isn't allowed in an extra end."
        }
        return text
    }

    private func placementButton(_ choice: MixedPlacement) -> some View {
        let selected = choice.isPowerPlay ? currentPlacement == choice : !currentPlacement.isPowerPlay
        let enabled = !choice.isPowerPlay || selected || anyPowerPlayAvailable
        return Button {
            applyPlacement(choice)
        } label: {
            Text(choice == .positionA ? "Standard" : (choice == .powerPlayLeft ? "Power Play left" : "Power Play right"))
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 38)
                .padding(.horizontal, 4)
                .background(
                    selected ? CurlTheme.accentGold.opacity(0.22) : CurlTheme.iceDeep.opacity(0.7),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(selected ? CurlTheme.accentGold : Color.clear, lineWidth: 1.5)
                )
                .foregroundStyle(CurlTheme.houseWhite)
                .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func callerButton(isHome: Bool) -> some View {
        let isCaller = (isHome ? end.powerPlayUsedByHome : end.powerPlayUsedByAway)
        let enabled = isCaller || game.canUsePowerPlay(isHome: isHome, in: end)
        let color = isHome ? game.homeColor.color : game.awayColor.color
        return Button {
            chosenCaller = isHome
            applyPlacement(currentPlacement, caller: isHome)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 10, height: 10)
                Text(game.teamName(isHome: isHome))
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(
                isCaller ? CurlTheme.accentGold.opacity(0.22) : CurlTheme.iceDeep.opacity(0.7),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isCaller ? CurlTheme.accentGold : Color.clear, lineWidth: 1.5)
            )
            .foregroundStyle(CurlTheme.houseWhite)
            .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityAddTraits(isCaller ? .isSelected : [])
    }

    private func powerPlayStatus(isHome: Bool) -> some View {
        let used = game.hasUsedPowerPlay(isHome: isHome) 
        return Label(
            "\(game.teamName(isHome: isHome)): \(used ? "used" : "available")",
            systemImage: used ? "checkmark.circle.fill" : "circle"
        )
        .font(.caption2.weight(.medium))
        .foregroundStyle(used ? CurlTheme.iceFog.opacity(0.55) : CurlTheme.accentGold.opacity(0.9))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The team that should be spending the Power Play, preferring the team with the decision.
    private func defaultCaller() -> Bool? {
        let preferred = chosenCaller ?? HouseLogic.placementDecisionIsHome(for: end) ?? end.hammerIsHome
        if game.canUsePowerPlay(isHome: preferred, in: end) { return preferred }
        if game.canUsePowerPlay(isHome: !preferred, in: end) { return !preferred }
        return nil
    }

    private func applyPlacement(_ choice: MixedPlacement, caller: Bool? = nil) {
        let old = HouseLogic.setupRocks(for: end)
        let applied: Bool
        if choice.isPowerPlay {
            guard let who = caller ?? defaultCaller() else { return }
            applied = GameEngine.setMixedSetup(choice, calledByHome: who, for: end, game: game)
            if applied { chosenCaller = who }
        } else {
            applied = GameEngine.setMixedSetup(.positionA, calledByHome: nil, for: end, game: game)
        }
        if applied {
            draft.remapSetup(from: old, to: HouseLogic.setupRocks(for: end))
        }
    }

    private func applyGuard(point: Int, inFront: Bool) {
        let old = HouseLogic.setupRocks(for: end)
        GameEngine.setGuardPlacement(point: point, inFront: inFront, for: end, game: game)
        draft.remapSetup(from: old, to: HouseLogic.setupRocks(for: end))
    }

    // MARK: - Broom

    private var broomTools: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(
                draft.broom == nil
                    ? "Tap the sheet where the broom was held for this shot."
                    : "Tap or drag the marker to adjust where the broom was held.",
                systemImage: "scope"
            )
            .font(.caption.weight(.medium))
            .foregroundStyle(CurlTheme.accentGold)

            if draft.broom != nil {
                Button {
                    draft.clearBroom()
                } label: {
                    Label("Clear broom position", systemImage: "xmark.circle")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(CurlTheme.iceDeep.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(CurlTheme.iceFog)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Save / reset

    private func actions(for target: Shot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    draft.reset()
                    selectedRockID = nil
                    armed = nil
                } label: {
                    Text("Reset")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(SecondaryIceButtonStyle())
                .disabled(!draft.isDirty)
                .opacity(draft.isDirty ? 1 : 0.5)

                Button {
                    draft.commit(to: target)
                } label: {
                    Label("Save position", systemImage: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(PrimaryIceButtonStyle())
                .disabled(!draft.isDirty)
                .opacity(draft.isDirty ? 1 : 0.5)
            }

            Text(statusText(for: target))
                .font(.caption2.weight(.medium))
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
        }
    }

    private func statusText(for target: Shot) -> String {
        if draft.isDirty {
            return target.isResolved
                ? "Unsaved changes. Switching shots saves them."
                : "Unsaved changes. They are saved when you grade this shot."
        }
        return target.housePositionJSON != nil
            ? "Saved for this shot."
            : "Nothing changed yet. The next shot starts from this position."
    }

    // MARK: - Helpers

    private func handleBoardTap(x: Double, y: Double) {
        switch tool {
        case .rocks:
            if let armed {
                draft.place(armed, x: x, y: y)
                selectedRockID = armed.id
                self.armed = nil
            } else {
                selectedRockID = nil
            }
        case .broom:
            draft.setBroom(x: x, y: y)
        }
    }

    private func syncDraft() {
        guard let target else {
            draft.clear()
            return
        }
        guard draft.shotID != target.id else { return }
        draft.switchTo(target, in: end)
        armed = nil
        selectedRockID = nil
    }
}

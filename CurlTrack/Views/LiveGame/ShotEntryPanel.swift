import SwiftUI

struct ShotEntryPanel: View {
    let game: Game
    let end: EndRecord
    let shot: Shot?
    var onSave: (ShotType, TurnHandle, ShotGrade, Double?, Double?, String?) -> Void
    var onUndo: () -> Void
    var onEnterScore: () -> Void
    var onRepair: () -> Void = {}

    @State private var shotType: ShotType = .draw
    @State private var turn: TurnHandle = .clockwise
    @State private var timer = ShotTimerModel()
    @State private var didLoadShot = false
    @State private var note = ""
    @FocusState private var noteFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if let shot {
                chartingControls(for: shot)
            } else if end.sortedShots.allSatisfy(\.isResolved) {
                endCompleteCard
            } else {
                // No stone is actionable although some are unresolved. Settle them right away
                // rather than showing an indefinite spinner.
                Color.clear.frame(height: 1)
                    .task { onRepair() }
            }
        }
        .padding(16)
        .background(CurlTheme.iceMid.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(CurlTheme.iceFog.opacity(0.12), lineWidth: 1)
        )
        .onChange(of: shot?.id) { _, _ in
            timer.resetResults()
            shotType = .draw
            turn = .clockwise
            note = ""
            noteFocused = false
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("End \(end.number)")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(CurlTheme.accentGold)
                if let shot {
                    Text(shot.playerName)
                        .font(.system(size: 24, weight: .bold, design: .serif))
                        .foregroundStyle(CurlTheme.houseWhite)
                    Text(subtitle(for: shot))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(CurlTheme.iceFog.opacity(0.75))
                } else {
                    Text("End complete")
                        .font(.system(size: 24, weight: .bold, design: .serif))
                        .foregroundStyle(CurlTheme.houseWhite)
                }
            }
            Spacer()
            Button(action: onUndo) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.body.weight(.semibold))
                    .padding(10)
                    .background(CurlTheme.iceDeep.opacity(0.55), in: Circle())
            }
            .accessibilityLabel("Undo last shot")
        }
    }

    private func subtitle(for shot: Shot) -> String {
        let side = game.teamName(isHome: shot.teamIsHome)
        let hammer = end.hammerIsHome == shot.teamIsHome ? " · Hammer side" : ""
        return "\(side) · Stone \(shot.stoneNumber)\(hammer)"
    }

    private var endCompleteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All stones recorded")
                .font(.headline)
                .foregroundStyle(CurlTheme.houseWhite)
            Text("Enter the end score to update the board and start the next end.")
                .font(.subheadline)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.8))
            Button(action: onEnterScore) {
                Label("Enter end score", systemImage: "list.number")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(PrimaryIceButtonStyle())
        }
    }

    private func chartingControls(for shot: Shot) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            typePicker
            turnPicker
            timerBlock
            gradePad
            noteBlock
        }
    }

    private var typePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SHOT TYPE")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ShotType.chartable) { type in
                        Button {
                            shotType = type
                        } label: {
                            VStack(spacing: 2) {
                                Text(type.code)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                Text(type.displayName)
                                    .font(.system(size: 10, weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(shotType == type ? CurlTheme.iceDeep : CurlTheme.houseWhite)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                (shotType == type ? CurlTheme.iceFog : CurlTheme.iceDeep.opacity(0.55)),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var turnPicker: some View {
        HStack(spacing: 10) {
            ForEach(TurnHandle.allCases) { handle in
                Button {
                    turn = handle
                } label: {
                    VStack(spacing: 2) {
                        Text(handle.code)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                        Text(handle.displayName)
                            .font(.caption2.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(turn == handle ? CurlTheme.iceDeep : CurlTheme.houseWhite)
                    .background(
                        (turn == handle ? CurlTheme.accentGold : CurlTheme.iceDeep.opacity(0.5)),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var timerBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TIMING")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
            HStack(spacing: 10) {
                timerButton(.split, value: timer.splitResult)
                timerButton(.hogToHog, value: timer.hogToHogResult)
            }
            if timer.isRunning {
                Text(timer.displayElapsed + "s")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(CurlTheme.accentGold)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func timerButton(_ kind: TimerKind, value: TimeInterval?) -> some View {
        Button {
            timer.toggle(kind)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.displayName)
                    .font(.caption.weight(.bold))
                Text(activeText(for: kind) ?? (value.map { timer.format($0) + "s" } ?? kind.hint))
                    .font(.caption2)
                    .foregroundStyle(CurlTheme.iceFog.opacity(0.75))
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(
                CurlTheme.iceDeep.opacity(timer.activeKind == kind ? 0.85 : 0.45),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(timer.activeKind == kind ? CurlTheme.accentGold : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(CurlTheme.houseWhite)
    }

    private var noteBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NOTE")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
            TextField("Optional note (type before grading)", text: $note, axis: .vertical)
                .lineLimit(1...4)
                .focused($noteFocused)
                .textInputAutocapitalization(.sentences)
                .font(.subheadline)
                .foregroundStyle(CurlTheme.houseWhite)
                .padding(12)
                .background(CurlTheme.iceDeep.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(noteFocused ? CurlTheme.accentGold : Color.clear, lineWidth: 1.5)
                )
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { noteFocused = false }
                    }
                }
        }
    }

    private func activeText(for kind: TimerKind) -> String? {
        guard timer.activeKind == kind else { return nil }
        switch kind {
        case .split: return "Tap at near hog · starts Hog–Hog"
        case .hogToHog: return "Tap to stop"
        }
    }

    private var gradePad: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("GRADE")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(CurlTheme.iceFog.opacity(0.55))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(ShotGrade.numeric + [.excluded]) { grade in
                    Button {
                        commit(grade)
                    } label: {
                        VStack(spacing: 2) {
                            Text(grade.label)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                            Text(grade.detail)
                                .font(.caption2.weight(.medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(CurlTheme.houseWhite)
                        .background(
                            (CurlTheme.gradeColors[grade] ?? .gray).opacity(0.85),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func commit(_ grade: ShotGrade) {
        if timer.isRunning {
            timer.stop(save: true)
        }
        let type = grade == .excluded ? .throwThrough : shotType
        onSave(type, turn, grade, timer.splitResult, timer.hogToHogResult, note)
        timer.resetResults()
        note = ""
        noteFocused = false
    }
}

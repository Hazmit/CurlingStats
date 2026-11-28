import SwiftUI

/// Corrects a stone that was already charted: shot type, turn, grade and the two ice times.
struct ShotEditSheet: View {
    let game: Game
    let shot: Shot
    var onSave: (ShotType, TurnHandle, ShotGrade, Double?, Double?, String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var shotType: ShotType
    @State private var turn: TurnHandle
    @State private var grade: ShotGrade
    @State private var splitText: String
    @State private var hogText: String
    @State private var note: String

    init(game: Game, shot: Shot, onSave: @escaping (ShotType, TurnHandle, ShotGrade, Double?, Double?, String?) -> Void) {
        self.game = game
        self.shot = shot
        self.onSave = onSave

        // An excluded stone is stored as a throw-through; offer a sensible type if it gets re-graded.
        let existingType = shot.shotType.flatMap { $0 == .throwThrough ? nil : $0 }
        _shotType = State(initialValue: existingType ?? .draw)
        _turn = State(initialValue: shot.turn ?? .clockwise)
        _grade = State(initialValue: shot.grade ?? .excluded)
        _splitText = State(initialValue: Self.text(for: shot.splitSeconds))
        _hogText = State(initialValue: Self.text(for: shot.hogToHogSeconds))
        _note = State(initialValue: shot.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Player", value: shot.playerName)
                    LabeledContent("Team", value: game.teamName(isHome: shot.teamIsHome))
                    LabeledContent("Stone", value: "\(shot.stoneNumber)")
                } header: {
                    Text("End \(shot.end?.number ?? 1)")
                }

                Section {
                    Picker("Shot type", selection: $shotType) {
                        ForEach(ShotType.chartable) { type in
                            Text("\(type.code) · \(type.displayName)").tag(type)
                        }
                    }
                    .disabled(grade == .excluded)

                    Picker("Turn", selection: $turn) {
                        ForEach(TurnHandle.allCases) { handle in
                            Text(handle.code).tag(handle)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Shot")
                } footer: {
                    if grade == .excluded {
                        Text("Excluded stones are stored as throw-throughs, so the shot type doesn't apply.")
                    }
                }

                Section {
                    Picker("Grade", selection: $grade) {
                        ForEach(ShotGrade.numeric + [.excluded]) { grade in
                            Text(grade.label).tag(grade)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Grade")
                } footer: {
                    Text(grade == .excluded
                         ? "Excluded stones don't count toward percentages."
                         : "\(grade.label) · \(grade.detail)")
                }

                Section {
                    timeField("Split (back → near hog)", text: $splitText)
                    timeField("Hog–Hog (near → far hog)", text: $hogText)
                } header: {
                    Text("Timing (seconds)")
                } footer: {
                    Text("Tap ✕ or leave blank for no time.")
                }

                Section {
                    TextField("Add a note about this shot", text: $note, axis: .vertical)
                        .lineLimit(3...8)
                } header: {
                    Text("Note")
                } footer: {
                    Text("Leave blank to remove the note.")
                }
            }
            .navigationTitle("Edit shot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(shotType, turn, grade, Self.seconds(from: splitText), Self.seconds(from: hogText), note)
                        dismiss()
                    }
                }
            }
        }
    }

    private func timeField(_ title: String, text: Binding<String>) -> some View {
        let hasTime = !text.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty
        return HStack {
            Text(title)
            Spacer()
            TextField("—", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 90)
            // Always occupies its space so the field doesn't shift when a time is added or cleared.
            Button {
                text.wrappedValue = ""
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .opacity(hasTime ? 1 : 0)
            .disabled(!hasTime)
            .accessibilityLabel("Clear \(title)")
            .accessibilityHidden(!hasTime)
        }
    }

    private static func text(for seconds: Double?) -> String {
        guard let seconds else { return "" }
        return String(format: "%.2f", seconds)
    }

    /// Parses a time field; empty or invalid text means "no time".
    private static func seconds(from text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value >= 0 else { return nil }
        return value
    }
}

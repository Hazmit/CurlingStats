import SwiftUI

/// Enters the score for an end, or corrects it when the end already has one.
struct EndScoreSheet: View {
    let game: Game
    let end: EndRecord
    var onSave: (Int, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scoringSideIsHome: Bool
    @State private var points: Int
    @State private var isBlank: Bool

    private let isEditing: Bool

    init(game: Game, end: EndRecord, onSave: @escaping (Int, Int) -> Void) {
        self.game = game
        self.end = end
        self.onSave = onSave
        self.isEditing = end.isComplete

        // Start from the existing score so a correction is one or two taps.
        let home = end.displayHomeScore
        let away = end.displayAwayScore
        _isBlank = State(initialValue: end.hasScoreEntered && home == 0 && away == 0)
        _scoringSideIsHome = State(initialValue: away > home ? false : true)
        _points = State(initialValue: max(1, min(8, max(home, away))))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Blank end", isOn: $isBlank)
                    if !isBlank {
                        Picker("Scoring team", selection: $scoringSideIsHome) {
                            Text(game.homeTeamName).tag(true)
                            Text(game.awayTeamName).tag(false)
                        }
                        Stepper("Points: \(points)", value: $points, in: 1...8)
                    }
                } header: {
                    Text(isEditing ? "Correct end \(end.number)" : "End \(end.number)")
                } footer: {
                    if isEditing {
                        Text("Totals update right away. Hammer for the next ends follows the corrected score; charted shots are kept.")
                    }
                }

                Section {
                    Button(isEditing ? "Update end score" : "Save end score") {
                        if isBlank {
                            onSave(0, 0)
                        } else if scoringSideIsHome {
                            onSave(points, 0)
                        } else {
                            onSave(0, points)
                        }
                        dismiss()
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit score" : "End score")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

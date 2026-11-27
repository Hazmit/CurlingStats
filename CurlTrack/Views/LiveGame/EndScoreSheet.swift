import SwiftUI

struct EndScoreSheet: View {
    let game: Game
    let end: EndRecord
    var onSave: (Int, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scoringSideIsHome = true
    @State private var points = 1
    @State private var isBlank = false

    var body: some View {
        NavigationStack {
            Form {
                Section("End \(end.number)") {
                    Toggle("Blank end", isOn: $isBlank)
                    if !isBlank {
                        Picker("Scoring team", selection: $scoringSideIsHome) {
                            Text(game.homeTeamName).tag(true)
                            Text(game.awayTeamName).tag(false)
                        }
                        Stepper("Points: \(points)", value: $points, in: 1...8)
                    }
                }

                Section {
                    Button("Save end score") {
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
            .navigationTitle("End score")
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

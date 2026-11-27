import SwiftUI
import SwiftData

struct TeamDetailView: View {
    @Bindable var team: Team
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showingEdit = false
    @State private var confirmDelete = false

    var body: some View {
        ZStack {
            IceBackground()
            List {
                Section {
                    HStack(spacing: 14) {
                        Circle()
                            .fill(team.color)
                            .frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(team.name)
                                .font(.title2.weight(.bold))
                            Text(team.formatPreference.displayName)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(CurlTheme.iceMid.opacity(0.55))
                }

                Section("Roster") {
                    ForEach(team.sortedPlayers) { player in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(player.name)
                                    .font(.body.weight(.semibold))
                                Text(player.preferredPosition.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .listRowBackground(CurlTheme.iceMid.opacity(0.4))
                    }
                }

                Section {
                    Button("Edit team", systemImage: "pencil") {
                        showingEdit = true
                    }
                    Button("Delete team", systemImage: "trash", role: .destructive) {
                        confirmDelete = true
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(team.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingEdit) {
            NavigationStack {
                TeamEditorView(mode: .edit(team))
            }
        }
        .confirmationDialog("Delete this team?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                modelContext.delete(team)
                dismiss()
            }
        }
    }
}

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var didSeed = false

    var body: some View {
        NavigationStack {
            HomeView()
        }
        .tint(CurlTheme.iceFog)
        .preferredColorScheme(.dark)
        .onAppear {
            guard !didSeed else { return }
            SampleData.seedIfNeeded(context: modelContext)
            didSeed = true
        }
    }
}

#Preview {
    RootView()
        .modelContainer(PreviewSupport.container)
}

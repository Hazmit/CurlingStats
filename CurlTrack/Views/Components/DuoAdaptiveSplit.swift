import SwiftUI

/// Primary/secondary layout tuned for iPhone Duo poses.
///
/// - Small flat windows (Duo front screen, regular iPhones): one scrolling column with
///   primary stacked above secondary, so the two sections can never overlap.
/// - Larger windows (book / tabletop): `ArrangementView` on iOS 27.1+, otherwise side by side.
///   Each section scrolls on its own so a tall section can't spill into its neighbor.
///
/// This view owns scrolling and padding; don't wrap it in a `ScrollView`.
struct DuoAdaptiveSplit<Primary: View, Secondary: View>: View {
    var spacing: CGFloat = 16
    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var secondary: () -> Secondary

    /// A window narrower and shorter than this is treated as a single flat screen.
    private let compactMaxWidth: CGFloat = 600
    private let compactMaxHeight: CGFloat = 900

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.width < compactMaxWidth && proxy.size.height < compactMaxHeight {
                stackedLayout
            } else if #available(iOS 27.1, *) {
                ArrangementView {
                    pane { primary() }
                } secondary: {
                    pane { secondary() }
                }
                .arrangementViewStyle(.split)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    pane { primary() }
                    pane { secondary() }
                }
            }
        }
    }

    private var stackedLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                primary()
                secondary()
            }
            .padding(spacing)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func pane<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            content()
                .padding(spacing)
                .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

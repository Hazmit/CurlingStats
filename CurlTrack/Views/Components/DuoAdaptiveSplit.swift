import SwiftUI

/// Primary/secondary split tuned for iPhone Duo poses.
/// Uses ArrangementView on iOS 27.1+ (book/tabletop fold), with ViewThatFits fallback.
struct DuoAdaptiveSplit<Primary: View, Secondary: View>: View {
    var spacing: CGFloat = 16
    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var secondary: () -> Secondary

    var body: some View {
        if #available(iOS 27.1, *) {
            DuoArrangementSplit(spacing: spacing, primary: primary, secondary: secondary)
        } else {
            fallbackSplit
        }
    }

    private var fallbackSplit: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: spacing) {
                primary()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                secondary()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            VStack(alignment: .leading, spacing: spacing) {
                primary()
                secondary()
            }
        }
    }
}

@available(iOS 27.1, *)
struct DuoArrangementSplit<Primary: View, Secondary: View>: View {
    var spacing: CGFloat = 16
    @ViewBuilder var primary: () -> Primary
    @ViewBuilder var secondary: () -> Secondary

    var body: some View {
        ArrangementView {
            primary()
        } secondary: {
            secondary()
        }
        .arrangementViewStyle(.split)
    }
}

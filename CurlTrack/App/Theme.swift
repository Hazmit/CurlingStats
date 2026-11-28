import SwiftUI

enum CurlTheme {
    static let iceDeep = Color(red: 0.07, green: 0.12, blue: 0.18)
    static let iceMid = Color(red: 0.11, green: 0.18, blue: 0.26)
    static let iceFog = Color(red: 0.78, green: 0.86, blue: 0.92)
    static let ringBlue = Color(red: 0.20, green: 0.45, blue: 0.78)
    static let ringRed = Color(red: 0.78, green: 0.22, blue: 0.22)
    static let houseWhite = Color(red: 0.94, green: 0.96, blue: 0.98)
    static let accentGold = Color(red: 0.86, green: 0.68, blue: 0.22)
    static let success = Color(red: 0.30, green: 0.72, blue: 0.48)

    static let gradeColors: [ShotGrade: Color] = [
        .four: success,
        .three: Color(red: 0.45, green: 0.75, blue: 0.40),
        .two: accentGold,
        .one: Color(red: 0.90, green: 0.55, blue: 0.20),
        .zero: ringRed,
        .excluded: Color.secondary,
    ]
}

extension CurlTheme {
    /// Draw-family shots use cool colors and hit-family shots use warm ones, so the pie chart
    /// shows the draw/hit mix at a glance.
    static func shotTypeColor(_ type: ShotType) -> Color {
        switch type {
        case .draw: return Color(red: 0.25, green: 0.55, blue: 0.90)
        case .guardShot: return Color(red: 0.35, green: 0.76, blue: 0.84)
        case .front: return Color(red: 0.55, green: 0.66, blue: 0.96)
        case .freeze: return Color(red: 0.42, green: 0.80, blue: 0.64)
        case .raise: return Color(red: 0.64, green: 0.56, blue: 0.90)
        case .wick: return Color(red: 0.30, green: 0.40, blue: 0.75)
        case .takeout: return Color(red: 0.86, green: 0.30, blue: 0.30)
        case .hitAndRoll: return Color(red: 0.93, green: 0.50, blue: 0.30)
        case .clear: return Color(red: 0.88, green: 0.62, blue: 0.30)
        case .doubleTakeout: return accentGold
        case .promotion: return Color(red: 0.82, green: 0.42, blue: 0.58)
        case .inOff: return Color(red: 0.68, green: 0.32, blue: 0.32)
        case .throwThrough: return Color.secondary
        }
    }
}

struct IceBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [CurlTheme.iceDeep, CurlTheme.iceMid, CurlTheme.iceDeep.opacity(0.95)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            HouseRingsWatermark()
                .opacity(0.14)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

struct HouseRingsWatermark: View {
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) * 0.85
            ZStack {
                Circle().stroke(CurlTheme.ringBlue, lineWidth: 18)
                    .frame(width: side, height: side)
                Circle().stroke(CurlTheme.houseWhite, lineWidth: 14)
                    .frame(width: side * 0.72, height: side * 0.72)
                Circle().stroke(CurlTheme.ringRed, lineWidth: 14)
                    .frame(width: side * 0.48, height: side * 0.48)
                Circle().fill(CurlTheme.houseWhite.opacity(0.35))
                    .frame(width: side * 0.18, height: side * 0.18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .offset(y: geo.size.height * 0.12)
        }
    }
}

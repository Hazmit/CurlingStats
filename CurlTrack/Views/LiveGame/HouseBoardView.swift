import SwiftUI

/// Overhead view of the house and guard zone: back line at the bottom, hog line at the top.
/// Stones are team-colored and numbered; the broom is a gold crosshair.
struct HouseBoardView: View {
    let homeColor: Color
    let awayColor: Color
    let rocks: [PlacedRock]
    let broom: BroomMark?
    let selectedRockID: String?
    /// Odd ends: the board is turned half way round so the house is at the top.
    var flipped = false
    /// Text shown on a rock: its throw number, or A/B for a mixed doubles positioned stone.
    var label: (PlacedRock) -> String = { "\($0.stoneNumber)" }
    var onTapBoard: (_ x: Double, _ y: Double) -> Void = { _, _ in }
    var onSelectRock: (String) -> Void = { _ in }
    var onMoveRock: (_ id: String, _ x: Double, _ y: Double) -> Void = { _, _, _ in }
    var onMoveBroom: (_ x: Double, _ y: Double) -> Void = { _, _ in }

    private static let ice = Color(red: 0.90, green: 0.95, blue: 0.98)

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / SheetGeometry.width
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    drawSheet(in: &context, size: size, scale: scale)
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { point in
                    let feet = feet(from: point, scale: scale)
                    onTapBoard(feet.x, feet.y)
                }
                .accessibilityHidden(true)

                ForEach(rocks) { rock in
                    rockView(rock, scale: scale)
                }

                if let broom {
                    broomView(broom, scale: scale)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(CurlTheme.iceFog.opacity(0.35), lineWidth: 1)
            )
            .coordinateSpace(name: "board")
        }
        .aspectRatio(SheetGeometry.width / SheetGeometry.height, contentMode: .fit)
    }

    // MARK: - Coordinates

    private func point(x: Double, y: Double, scale: CGFloat) -> CGPoint {
        if flipped {
            return CGPoint(
                x: (SheetGeometry.halfWidth - x) * scale,
                y: (y - SheetGeometry.backLineY) * scale
            )
        }
        return CGPoint(
            x: (SheetGeometry.halfWidth + x) * scale,
            y: (SheetGeometry.hogLineY - y) * scale
        )
    }

    private func feet(from point: CGPoint, scale: CGFloat) -> (x: Double, y: Double) {
        if flipped {
            return (
                SheetGeometry.halfWidth - Double(point.x / scale),
                Double(point.y / scale) + SheetGeometry.backLineY
            )
        }
        return (
            Double(point.x / scale) - SheetGeometry.halfWidth,
            SheetGeometry.hogLineY - Double(point.y / scale)
        )
    }

    // MARK: - Stones and broom

    private func rockView(_ rock: PlacedRock, scale: CGFloat) -> some View {
        let color = rock.teamIsHome ? homeColor : awayColor
        let diameter = CGFloat(SheetGeometry.rockRadius * 2) * scale
        let selected = rock.id == selectedRockID
        let center = point(x: rock.x, y: rock.y, scale: scale)

        return ZStack {
            if selected {
                Circle()
                    .stroke(CurlTheme.accentGold, lineWidth: 3)
                    .frame(width: diameter + 9, height: diameter + 9)
            }
            Circle()
                .fill(color)
                .frame(width: diameter, height: diameter)
                .overlay(Circle().stroke(Color.black.opacity(0.55), lineWidth: 1.2))
                .background(Circle().fill(Color.white.opacity(0.9)).frame(width: diameter + 3, height: diameter + 3))
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.35), lineWidth: 1)
                        .frame(width: diameter * 0.66, height: diameter * 0.66)
                )
                .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
            Text(label(rock))
                .font(.system(size: max(10, diameter * 0.5), weight: .heavy, design: .rounded))
                .foregroundStyle(Self.labelColor(on: color))
        }
        .frame(width: max(diameter, 34), height: max(diameter, 34))
        .contentShape(Circle())
        .position(center)
        .onTapGesture { onSelectRock(rock.id) }
        .highPriorityGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .named("board"))
                .onChanged { value in
                    onSelectRock(rock.id)
                    let feet = feet(from: value.location, scale: scale)
                    onMoveRock(rock.id, feet.x, feet.y)
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rock.teamIsHome ? "Home" : "Away") stone \(label(rock))")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func broomView(_ broom: BroomMark, scale: CGFloat) -> some View {
        let size: CGFloat = 26
        let center = point(x: broom.x, y: broom.y, scale: scale)
        return ZStack {
            Circle()
                .stroke(Color.black.opacity(0.55), lineWidth: 4.5)
                .frame(width: size, height: size)
            Circle()
                .stroke(CurlTheme.accentGold, lineWidth: 2.5)
                .frame(width: size, height: size)
            Path { path in
                path.move(to: CGPoint(x: size / 2 - 8, y: size / 2))
                path.addLine(to: CGPoint(x: size / 2 + 8, y: size / 2))
                path.move(to: CGPoint(x: size / 2, y: size / 2 - 8))
                path.addLine(to: CGPoint(x: size / 2, y: size / 2 + 8))
            }
            .stroke(CurlTheme.accentGold, lineWidth: 2)
            .frame(width: size, height: size)
        }
        .frame(width: 38, height: 38)
        .contentShape(Circle())
        .position(center)
        .highPriorityGesture(
            DragGesture(minimumDistance: 2, coordinateSpace: .named("board"))
                .onChanged { value in
                    let feet = feet(from: value.location, scale: scale)
                    onMoveBroom(feet.x, feet.y)
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Broom position")
    }

    private static func labelColor(on color: Color) -> Color {
        let resolved = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        let luminance = 0.299 * r + 0.587 * g + 0.114 * b
        return luminance > 0.62 ? Color.black.opacity(0.85) : .white
    }

    // MARK: - Sheet drawing

    private func drawSheet(in context: inout GraphicsContext, size: CGSize, scale: CGFloat) {
        let width = size.width
        let centerX = width / 2
        // Everything below is laid out with the house at the bottom; odd ends mirror it top to bottom
        // (the sheet is symmetric about its centre line, so turning it round only swaps top and bottom).
        let fy: (CGFloat) -> CGFloat = { flipped ? size.height - $0 : $0 }
        let teeY = fy(CGFloat(SheetGeometry.hogLineY) * scale)

        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Self.ice))

        // Rings, outside in.
        let ringColors: [Color] = [CurlTheme.ringBlue, .white, CurlTheme.ringRed, .white]
        for (radius, color) in zip(SheetGeometry.ringRadii, ringColors) {
            let r = CGFloat(radius) * scale
            let rect = CGRect(x: centerX - r, y: teeY - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(color))
        }
        let outer = CGFloat(SheetGeometry.ringRadii[0]) * scale
        context.stroke(
            Path(ellipseIn: CGRect(x: centerX - outer, y: teeY - outer, width: outer * 2, height: outer * 2)),
            with: .color(Color.black.opacity(0.12)),
            lineWidth: 1
        )

        // Centre line and tee line.
        let lineColor = Color(red: 0.30, green: 0.38, blue: 0.46).opacity(0.55)
        var centre = Path()
        centre.move(to: CGPoint(x: centerX, y: 0))
        centre.addLine(to: CGPoint(x: centerX, y: size.height))
        context.stroke(centre, with: .color(lineColor), lineWidth: 1)
        var tee = Path()
        tee.move(to: CGPoint(x: 0, y: teeY))
        tee.addLine(to: CGPoint(x: width, y: teeY))
        context.stroke(tee, with: .color(lineColor), lineWidth: 1)

        // Hog line (far from the house) and back line (behind it).
        let hogHeight = max(5, scale * 0.45)
        let hogY = flipped ? size.height - hogHeight : 0
        context.fill(
            Path(CGRect(x: 0, y: hogY, width: width, height: hogHeight)),
            with: .color(CurlTheme.ringRed)
        )
        let backY = flipped ? 0 : size.height - 4
        context.fill(
            Path(CGRect(x: 0, y: backY, width: width, height: 4)),
            with: .color(Color(red: 0.20, green: 0.26, blue: 0.33))
        )

        let label = { (text: String) in
            Text(text)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.30, green: 0.38, blue: 0.46))
        }
        // Labels stay upright, whichever way round the sheet is drawn.
        context.draw(label("HOG LINE"), at: CGPoint(x: 38, y: flipped ? size.height - (hogHeight + 10) : hogHeight + 10))
        context.draw(label("BACK LINE"), at: CGPoint(x: 40, y: flipped ? 12 : size.height - 12))
        context.draw(label("TEE LINE"), at: CGPoint(x: width - 34, y: teeY - 8))
    }
}

#!/usr/bin/env swift
// Renders the CurlTrack app icon (1024x1024, opaque) using the app's theme colors
// from CurlTrack/App/Theme.swift.
//
// Usage:  swift Tools/make_app_icon.swift [output.png]
// Default output: CurlTrack/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let outputPath = CommandLine.arguments.dropFirst().first
    ?? "CurlTrack/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

// MARK: - Theme (mirrors CurlTheme)

func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

let iceDeep = rgb(0.07, 0.12, 0.18)
let iceMid = rgb(0.11, 0.18, 0.26)
let iceFog = rgb(0.78, 0.86, 0.92)
let ringBlue = rgb(0.20, 0.45, 0.78)
let ringRed = rgb(0.78, 0.22, 0.22)
let houseWhite = rgb(0.94, 0.96, 0.98)
let accentGold = rgb(0.86, 0.68, 0.22)

// MARK: - Context (top-left origin, opaque)

let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else { fatalError("Could not create context") }

ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)
ctx.interpolationQuality = .high
ctx.setAllowsAntialiasing(true)

let S = CGFloat(size)

func gradient(_ colors: [CGColor], _ locations: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
}

func disc(center: CGPoint, radius: CGFloat) -> CGRect {
    CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
}

// MARK: - Background: ice gradient, like IceBackground

ctx.drawLinearGradient(
    gradient([rgb(0.15, 0.25, 0.36), iceMid, iceDeep]),
    start: CGPoint(x: 0, y: 0),
    end: CGPoint(x: S, y: S),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Soft glow behind the house so it lifts off the ice.
let houseCenter = CGPoint(x: 512, y: 512)
ctx.drawRadialGradient(
    gradient([rgb(0.32, 0.52, 0.72, 0.55), rgb(0.32, 0.52, 0.72, 0)]),
    startCenter: houseCenter, startRadius: 0,
    endCenter: houseCenter, endRadius: 560,
    options: []
)

// MARK: - House rings (blue / white / red / button)

func filledDisc(_ radius: CGFloat, _ color: CGColor, edge: CGColor? = nil) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: rgb(0, 0, 0, 0.28))
    ctx.setFillColor(color)
    ctx.fillEllipse(in: disc(center: houseCenter, radius: radius))
    ctx.restoreGState()
    if let edge {
        ctx.setStrokeColor(edge)
        ctx.setLineWidth(5)
        ctx.strokeEllipse(in: disc(center: houseCenter, radius: radius - 2.5))
    }
}

let edgeShade = rgb(0.03, 0.07, 0.12, 0.30)
filledDisc(430, ringBlue, edge: edgeShade)
filledDisc(318, houseWhite, edge: edgeShade)
filledDisc(206, ringRed, edge: edgeShade)
filledDisc(98, houseWhite, edge: edgeShade)

// Light sheen across the top-left of the house.
ctx.saveGState()
ctx.addEllipse(in: disc(center: houseCenter, radius: 430))
ctx.clip()
ctx.drawLinearGradient(
    gradient([rgb(1, 1, 1, 0.22), rgb(1, 1, 1, 0)]),
    start: CGPoint(x: houseCenter.x - 300, y: houseCenter.y - 380),
    end: CGPoint(x: houseCenter.x + 40, y: houseCenter.y + 80),
    options: []
)
ctx.restoreGState()

// MARK: - Curl trail (gold comet tail curving into the stone)

let stoneCenter = houseCenter
let stoneRadius: CGFloat = 168

func bezier(_ t: CGFloat, _ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint) -> CGPoint {
    let u = 1 - t
    let x = u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x
    let y = u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y
    return CGPoint(x: x, y: y)
}

let trailStart = CGPoint(x: 150, y: 890)
let trailEnd = CGPoint(x: stoneCenter.x - 90, y: stoneCenter.y + 70)
let c1 = CGPoint(x: 140, y: 730)
let c2 = CGPoint(x: 260, y: 700)

// Build one smooth tapered ribbon along the curve (thin tail -> full width at the stone).
let samples = 120
var leftEdge: [CGPoint] = []
var rightEdge: [CGPoint] = []
for i in 0...samples {
    let t = CGFloat(i) / CGFloat(samples)
    let p = bezier(t, trailStart, c1, c2, trailEnd)
    let ahead = bezier(min(t + 0.005, 1), trailStart, c1, c2, trailEnd)
    let behind = bezier(max(t - 0.005, 0), trailStart, c1, c2, trailEnd)
    var dx = ahead.x - behind.x, dy = ahead.y - behind.y
    let length = max(hypot(dx, dy), 0.0001)
    dx /= length; dy /= length
    let halfWidth = 2 + 20 * pow(t, 1.2)
    leftEdge.append(CGPoint(x: p.x - dy * halfWidth, y: p.y + dx * halfWidth))
    rightEdge.append(CGPoint(x: p.x + dy * halfWidth, y: p.y - dx * halfWidth))
}
let ribbon = CGMutablePath()
ribbon.move(to: leftEdge[0])
for point in leftEdge.dropFirst() { ribbon.addLine(to: point) }
for point in rightEdge.reversed() { ribbon.addLine(to: point) }
ribbon.closeSubpath()

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 3, height: -7), blur: 12, color: rgb(0, 0, 0, 0.4))
ctx.setFillColor(accentGold)
ctx.addPath(ribbon)
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(ribbon)
ctx.clip()
ctx.drawLinearGradient(
    gradient([rgb(0.80, 0.60, 0.15), rgb(0.93, 0.76, 0.30), rgb(1.0, 0.90, 0.58)]),
    start: trailStart,
    end: trailEnd,
    options: []
)
ctx.restoreGState()

// MARK: - Curling stone (top view) with gold handle

// Ground shadow
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 12, height: -26), blur: 38, color: rgb(0, 0, 0, 0.55))
ctx.setFillColor(rgb(0.2, 0.24, 0.3))
ctx.fillEllipse(in: disc(center: stoneCenter, radius: stoneRadius))
ctx.restoreGState()

// Granite body
ctx.saveGState()
ctx.addEllipse(in: disc(center: stoneCenter, radius: stoneRadius))
ctx.clip()
ctx.drawRadialGradient(
    gradient([rgb(0.82, 0.86, 0.90), rgb(0.55, 0.60, 0.67), rgb(0.24, 0.29, 0.36)], [0, 0.55, 1]),
    startCenter: CGPoint(x: stoneCenter.x - 60, y: stoneCenter.y - 70), startRadius: 8,
    endCenter: stoneCenter, endRadius: stoneRadius,
    options: [.drawsAfterEndLocation]
)
ctx.restoreGState()

// Rim line
ctx.setStrokeColor(rgb(0.08, 0.12, 0.18, 0.60))
ctx.setLineWidth(6)
ctx.strokeEllipse(in: disc(center: stoneCenter, radius: stoneRadius - 3))
ctx.setStrokeColor(rgb(1, 1, 1, 0.22))
ctx.setLineWidth(3)
ctx.strokeEllipse(in: disc(center: stoneCenter, radius: stoneRadius - 9))

// Handle housing: slightly darker, recessed granite
let housingRadius = stoneRadius * 0.64
ctx.saveGState()
ctx.addEllipse(in: disc(center: stoneCenter, radius: housingRadius))
ctx.clip()
ctx.drawRadialGradient(
    gradient([rgb(0.30, 0.35, 0.43), rgb(0.40, 0.46, 0.54)]),
    startCenter: CGPoint(x: stoneCenter.x + 30, y: stoneCenter.y + 40), startRadius: 0,
    endCenter: stoneCenter, endRadius: housingRadius * 1.2,
    options: [.drawsAfterEndLocation]
)
ctx.restoreGState()
ctx.setStrokeColor(rgb(0.06, 0.10, 0.16, 0.55))
ctx.setLineWidth(5)
ctx.strokeEllipse(in: disc(center: stoneCenter, radius: housingRadius))
ctx.setStrokeColor(rgb(1, 1, 1, 0.20))
ctx.setLineWidth(3)
ctx.strokeEllipse(in: disc(center: stoneCenter, radius: housingRadius - 5))

// Gold handle bar, angled to match the trail's direction of travel.
let angle: CGFloat = -.pi / 4.2
let barWidth = stoneRadius * 1.20
let barHeight = stoneRadius * 0.34
let barRect = CGRect(x: -barWidth / 2, y: -barHeight / 2, width: barWidth, height: barHeight)
let barPath = CGPath(roundedRect: barRect, cornerWidth: barHeight / 2, cornerHeight: barHeight / 2, transform: nil)

ctx.saveGState()
ctx.translateBy(x: stoneCenter.x, y: stoneCenter.y)
ctx.rotate(by: angle)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 4, height: -9), blur: 12, color: rgb(0, 0, 0, 0.5))
ctx.setFillColor(accentGold)
ctx.addPath(barPath)
ctx.fillPath()
ctx.restoreGState()
ctx.addPath(barPath)
ctx.clip()
ctx.drawLinearGradient(
    gradient([rgb(1.0, 0.93, 0.64), rgb(0.93, 0.74, 0.28), rgb(0.68, 0.48, 0.10)]),
    start: CGPoint(x: 0, y: barRect.minY),
    end: CGPoint(x: 0, y: barRect.maxY),
    options: []
)
ctx.restoreGState()

// Highlight along the top edge of the bar
ctx.saveGState()
ctx.translateBy(x: stoneCenter.x, y: stoneCenter.y)
ctx.rotate(by: angle)
ctx.setStrokeColor(rgb(1, 1, 1, 0.5))
ctx.setLineWidth(5)
ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: -barWidth * 0.34, y: barRect.minY + 11))
ctx.addLine(to: CGPoint(x: barWidth * 0.34, y: barRect.minY + 11))
ctx.strokePath()
ctx.restoreGState()

// MARK: - Write PNG

guard let image = ctx.makeImage() else { fatalError("Could not render image") }
let url = URL(fileURLWithPath: outputPath)
try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("Could not create image destination")
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("Could not write PNG") }
print("Wrote \(outputPath) (\(size)x\(size))")

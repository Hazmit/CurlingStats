import Foundation
import SwiftData

// MARK: - Sheet geometry

/// The part of the sheet shown in the House position view, in feet.
/// The origin is where the tee line meets the centre line; +x is to the right and +y is toward
/// the hog line (up the screen). Positions are stored in these units so they don't depend on screen size.
enum SheetGeometry {
    static let width: Double = 14
    static let halfWidth: Double = width / 2
    /// The back line is 6 ft behind the tee line.
    static let backLineY: Double = -6
    /// The hog line is 21 ft in front of the tee line.
    static let hogLineY: Double = 21
    static let height: Double = hogLineY - backLineY
    /// A stone is about 11 inches across.
    static let rockRadius: Double = 0.48
    /// Blue (12 ft), white (8 ft), red (4 ft) and the button.
    static let ringRadii: [Double] = [6, 4, 2, 0.5]
    /// The outermost edge of the top of the house.
    static let houseTopY: Double = 6

    /// Keeps a stone's centre on the sheet and fully past the hog line.
    static func clamp(x: Double, y: Double) -> (x: Double, y: Double) {
        (
            min(max(x, -halfWidth + rockRadius), halfWidth - rockRadius),
            min(max(y, backLineY), hogLineY - rockRadius)
        )
    }
}

// MARK: - Mixed doubles setup stones

/// The two "positioned" stones placed before every mixed doubles end (World Curling rule R17):
///
/// - Position A, the guard: on the centre line, just in front of or just behind one of four markers
///   4'6", 6'6", 8'6" or 10'6" from the outermost edge of the top of the house. The same marker is
///   used for the whole game. The team that throws first owns this stone.
/// - Position B, in the house: on the centre line at the back of the four-foot circle, with its back
///   edge level with the back edge of that circle. The team with the last stone owns this stone.
/// - Power Play (once per game per team, never in an extra end): B moves to the tee line where the
///   eight-foot circle crosses it, on either side of the house, and A moves to the same side at the
///   same guard distance.
enum MixedDoublesSetup {
    /// Feet from the top of the house to each guard marker.
    static let guardDistances: [Double] = [4.5, 6.5, 8.5, 10.5]
    static let guardLabels: [String] = ["4'6\"", "6'6\"", "8'6\"", "10'6\""]
    static let defaultGuardPoint = 1
    /// Distance from the target tee line to the delivery hack: tee-to-tee (114 ft) plus the hack's 12 ft.
    static let hackDistance: Double = 126
    /// Where the eight-foot circle crosses the tee line.
    static let powerPlayHouseX: Double = 4

    struct Spot: Equatable {
        var x: Double
        var y: Double
    }

    struct Layout: Equatable {
        /// Position A: the guard.
        var guardStone: Spot
        /// Position B: the stone in the house.
        var houseStone: Spot
    }

    static func layout(guardPoint: Int, inFront: Bool, powerPlaySide: Int?) -> Layout {
        let index = min(max(guardPoint, 0), guardDistances.count - 1)
        let radius = SheetGeometry.rockRadius
        let markerY = SheetGeometry.houseTopY + guardDistances[index]
        // "In front" is toward the hog line (up the board); the stone touches its marker.
        let guardY = markerY + (inFront ? radius : -radius)

        guard let side = powerPlaySide else {
            return Layout(
                guardStone: Spot(x: 0, y: guardY),
                houseStone: Spot(x: 0, y: -2 + radius)
            )
        }
        let houseX = Double(side) * powerPlayHouseX
        // The Power Play guard sits on the sight line from the hack to the house stone, so it stays
        // on the same side and only drifts slightly toward the centre line.
        let guardX = houseX * (1 - guardY / hackDistance)
        return Layout(
            guardStone: Spot(x: guardX, y: guardY),
            houseStone: Spot(x: houseX, y: radius)
        )
    }
}

// MARK: - Position

struct PlacedRock: Codable, Hashable, Identifiable {
    var teamIsHome: Bool
    var stoneNumber: Int
    var x: Double
    var y: Double

    var id: String { Self.id(teamIsHome: teamIsHome, stoneNumber: stoneNumber) }

    static func id(teamIsHome: Bool, stoneNumber: Int) -> String {
        "\(teamIsHome ? "H" : "A")\(stoneNumber)"
    }
}

/// Where the broom was held for a delivery.
struct BroomMark: Codable, Hashable {
    var x: Double
    var y: Double
}

/// The state of the house after a shot, plus where the broom was held for that shot.
struct HousePosition: Codable, Equatable {
    var rocks: [PlacedRock] = []
    var broom: BroomMark?

    /// Ordering-independent form so position comparisons ignore the order rocks were placed in.
    var normalized: HousePosition {
        HousePosition(rocks: rocks.sorted { $0.id < $1.id }, broom: broom)
    }
}

/// One stone of one team, e.g. "Home 3".
struct StoneRef: Hashable {
    var teamIsHome: Bool
    var number: Int

    var id: String { PlacedRock.id(teamIsHome: teamIsHome, stoneNumber: number) }
}

extension Shot {
    /// The house after this shot, if the user saved one.
    var housePosition: HousePosition? {
        get {
            guard let housePositionJSON else { return nil }
            return try? JSONDecoder().decode(HousePosition.self, from: housePositionJSON)
        }
        set {
            housePositionJSON = newValue.flatMap { try? JSONEncoder().encode($0) }
        }
    }
}

// MARK: - Logic

enum HouseLogic {
    /// The stones being charted in this end, in delivery order.
    static func chartedShots(in end: EndRecord) -> [Shot] {
        end.sortedShots.filter(\.isCharted)
    }

    /// Stones that have been thrown by (and including) `target`.
    static func thrownStones(by target: Shot, in end: EndRecord) -> Set<StoneRef> {
        var stones = Set(
            end.shots
                .filter { $0.deliveryIndex <= target.deliveryIndex }
                .map { StoneRef(teamIsHome: $0.teamIsHome, number: $0.stoneNumber) }
        )
        // Mixed doubles: both positioned stones (stone 0) are on the sheet before the first delivery.
        if isMixedDoubles(end) {
            stones.insert(StoneRef(teamIsHome: true, number: 0))
            stones.insert(StoneRef(teamIsHome: false, number: 0))
        }
        return stones
    }

    /// Ends alternate direction down the sheet. Even ends are drawn with the house at the bottom;
    /// odd ends are turned around so the house is at the top, like the ice itself.
    static func isHouseAtTop(_ end: EndRecord) -> Bool {
        end.number % 2 == 1
    }

    static func isMixedDoubles(_ end: EndRecord) -> Bool {
        end.game?.format == .mixedDoubles
    }

    /// The two positioned stones for a mixed doubles end (stone number 0), in their setup places.
    /// The team with the last stone (hammer) owns the house stone; the other team owns the guard.
    static func setupRocks(for end: EndRecord) -> [PlacedRock] {
        guard let game = end.game, game.format == .mixedDoubles else { return [] }
        // "Left" and "right" are as the board is drawn, and the board is turned around on odd ends,
        // so the sheet side is reversed there.
        let side = end.mixedPlacement?.powerPlaySide.map { isHouseAtTop(end) ? -$0 : $0 }
        let layout = MixedDoublesSetup.layout(
            guardPoint: game.mixedGuardPoint,
            inFront: game.mixedGuardInFront,
            powerPlaySide: side
        )
        return [
            PlacedRock(teamIsHome: end.hammerIsHome, stoneNumber: 0, x: layout.houseStone.x, y: layout.houseStone.y),
            PlacedRock(teamIsHome: !end.hammerIsHome, stoneNumber: 0, x: layout.guardStone.x, y: layout.guardStone.y),
        ]
    }

    /// "A" (guard) or "B" (house) for a positioned stone; the throw number for a delivered one.
    static func label(forStone number: Int, teamIsHome: Bool, in end: EndRecord) -> String {
        guard number == 0 else { return "\(number)" }
        return teamIsHome == end.hammerIsHome ? "B" : "A"
    }

    /// Moves positioned stones that are still sitting at their old setup place to the new one.
    /// Stones the user has since moved or removed are left alone.
    static func remapped(_ rocks: [PlacedRock], from old: [PlacedRock], to new: [PlacedRock]) -> [PlacedRock] {
        rocks.map { rock in
            guard rock.stoneNumber == 0,
                  let was = old.first(where: { $0.teamIsHome == rock.teamIsHome }),
                  let now = new.first(where: { $0.teamIsHome == rock.teamIsHome }),
                  abs(rock.x - was.x) < 0.05, abs(rock.y - was.y) < 0.05 else { return rock }
            var moved = rock
            moved.x = now.x
            moved.y = now.y
            return moved
        }
    }

    /// Applies a setup change to every position already saved in this end.
    static func remapSavedPositions(in end: EndRecord, from old: [PlacedRock], to new: [PlacedRock]) {
        guard !old.isEmpty else { return }
        for shot in end.shots {
            guard var saved = shot.housePosition else { continue }
            saved.rocks = remapped(saved.rocks, from: old, to: new)
            shot.housePosition = saved
        }
    }

    /// Who has the decision on where the positioned stones go (rule R17 g), when it can be worked out.
    static func placementDecisionIsHome(for end: EndRecord) -> Bool? {
        guard let game = end.game else { return nil }
        if end.number == 1 { return game.lsdHammerWinnerIsHome }
        guard let previous = game.sortedEnds.first(where: { $0.number == end.number - 1 }),
              previous.isComplete else { return nil }
        if previous.displayHomeScore == 0 && previous.displayAwayScore == 0 {
            // Blank end: whoever threw first (the team without the last stone) decides next time.
            return !previous.hammerIsHome
        }
        // Otherwise the team that did not score decides.
        return previous.displayHomeScore == 0
    }

    /// Drops rocks for stones that haven't been thrown yet at `target`, and duplicates.
    static func sanitized(_ rocks: [PlacedRock], by target: Shot, in end: EndRecord) -> [PlacedRock] {
        let thrown = thrownStones(by: target, in: end)
        var seen = Set<String>()
        return rocks.filter { rock in
            guard thrown.contains(StoneRef(teamIsHome: rock.teamIsHome, number: rock.stoneNumber)) else { return false }
            return seen.insert(rock.id).inserted
        }
    }

    /// The rocks carried into `target`: the most recent position saved by an earlier shot in this end,
    /// or an empty sheet at the start of an end.
    static func baselineRocks(before target: Shot, in end: EndRecord) -> [PlacedRock] {
        let previous = end.sortedShots.last {
            $0.deliveryIndex < target.deliveryIndex && $0.housePositionJSON != nil
        }
        // Nothing saved yet in this end: a mixed doubles end starts with its positioned stones in place.
        let carried = previous?.housePosition?.rocks ?? setupRocks(for: end)
        return sanitized(carried, by: target, in: end)
    }

    /// What the house looks like after `shot`: its saved position, otherwise the carried-over one.
    static func position(for shot: Shot, in end: EndRecord) -> HousePosition {
        if let saved = shot.housePosition {
            return HousePosition(rocks: sanitized(saved.rocks, by: shot, in: end), broom: saved.broom)
        }
        return HousePosition(rocks: baselineRocks(before: shot, in: end), broom: nil)
    }
}

// MARK: - Editing draft

/// The position being edited on the House position tab. It lives on the live game screen so unsaved
/// edits can be saved with the shot when it is graded, even while another tab is showing.
@MainActor
@Observable
final class HouseDraft {
    private(set) var shotID: UUID?
    private var shot: Shot?
    private var loaded = HousePosition()

    var rocks: [PlacedRock] = []
    var broom: BroomMark?

    var position: HousePosition { HousePosition(rocks: rocks, broom: broom) }
    var isDirty: Bool { shot != nil && position.normalized != loaded.normalized }

    /// Starts editing the position after `target`. Edits to the previous shot are saved first if that
    /// shot has been graded; edits to a shot that was never graded are dropped.
    func switchTo(_ target: Shot, in end: EndRecord) {
        if isDirty, let old = shot, old.isResolved {
            commit(to: old)
        }
        let start = HouseLogic.position(for: target, in: end)
        shot = target
        shotID = target.id
        loaded = start
        rocks = start.rocks
        broom = start.broom
    }

    func clear() {
        shot = nil
        shotID = nil
        loaded = HousePosition()
        rocks = []
        broom = nil
    }

    /// Goes back to what the shot started with (its saved position, or the carried-over one).
    func reset() {
        rocks = loaded.rocks
        broom = loaded.broom
    }

    /// Saves the draft onto `target`.
    func commit(to target: Shot) {
        target.housePosition = position.normalized
        if target.id == shotID {
            loaded = position
        }
    }

    /// Called when a shot is graded: keeps any unsaved edits made for that shot.
    func commitIfEditing(_ target: Shot) {
        guard target.id == shotID, isDirty else { return }
        commit(to: target)
    }

    // MARK: Editing

    func place(_ stone: StoneRef, x: Double, y: Double) {
        let spot = SheetGeometry.clamp(x: x, y: y)
        rocks.removeAll { $0.id == stone.id }
        rocks.append(PlacedRock(teamIsHome: stone.teamIsHome, stoneNumber: stone.number, x: spot.x, y: spot.y))
    }

    func moveRock(id: String, x: Double, y: Double) {
        guard let index = rocks.firstIndex(where: { $0.id == id }) else { return }
        let spot = SheetGeometry.clamp(x: x, y: y)
        rocks[index].x = spot.x
        rocks[index].y = spot.y
    }

    func removeRock(id: String) {
        rocks.removeAll { $0.id == id }
    }

    func setBroom(x: Double, y: Double) {
        let spot = SheetGeometry.clamp(x: x, y: y)
        broom = BroomMark(x: spot.x, y: spot.y)
    }

    func clearBroom() {
        broom = nil
    }

    /// Follows a change to the mixed doubles setup stones (Power Play or guard marker).
    func remapSetup(from old: [PlacedRock], to new: [PlacedRock]) {
        rocks = HouseLogic.remapped(rocks, from: old, to: new)
        loaded.rocks = HouseLogic.remapped(loaded.rocks, from: old, to: new)
    }

    /// Puts both positioned stones back in their setup places.
    func restoreSetup(for end: EndRecord) {
        for rock in HouseLogic.setupRocks(for: end) {
            place(StoneRef(teamIsHome: rock.teamIsHome, number: 0), x: rock.x, y: rock.y)
        }
    }
}

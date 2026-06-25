//
//  LevelManager.swift
//  MahjongPhysicsArena
//
//  Defines the original physics-puzzle levels and evaluates win/lose.
//  There is deliberately NO traditional mahjong ruleset here — tiles are
//  physics objects and every objective is structural / spatial / strategic.
//
//  Evaluation here is *real*: tower goals require genuinely stacked tiles
//  held stable for a duration; balance goals track the centre of mass;
//  structure goals match tiles to target slots; the mechanism goal needs a
//  physical chain reaction to launch a token. Each level also constrains
//  which materials are supplied, forcing the player to exploit the jade /
//  ivory / obsidian mass-friction-restitution differences.
//

import SceneKit

/// The kind of objective a level asks the player to satisfy.
enum LevelGoal {
    /// Stack `count` tiles genuinely on top of each other, reach `height`,
    /// and keep the structure stable for `holdSeconds`.
    case buildTower(height: Float, minStacked: Int, holdSeconds: Double)
    /// Place all tiles so the combined centre of mass stays within
    /// `maxOffset` of the narrow support, held stable for `holdSeconds`.
    case centerOfGravity(support: SCNVector3, maxOffset: Float, holdSeconds: Double)
    /// Fill every translucent target slot with a correctly-placed tile.
    case geometricStructure
    /// Topple a domino chain whose final impact launches the seesaw token
    /// above `tokenAbove`.
    case dominoMechanism(tokenAbove: Float)
}

struct Level {
    let index: Int
    let title: String
    let subtitle: String
    let goal: LevelGoal
    let tileBudget: Int
    let supply: [TileSpec]
    let slots: [StructureSlot]          // for geometricStructure
    let seesawBase: SCNVector3?         // for dominoMechanism
    let hint: String
}

enum LevelOutcome {
    case playing
    case won
    case lost(reason: String)
}

/// Live progress numbers surfaced to the HUD each frame.
struct LevelProgress {
    var headline: String = ""       // e.g. "Height 2.4 / 3.0"
    var fraction: Double = 0        // 0...1 for a progress ring/bar
    var holdFraction: Double = 0    // 0...1 stability hold timer
    var balanceOffset: Float? = nil // for the tilt bubble (nil = hide)
    var balanceMax: Float = 1
}

final class LevelManager {

    private(set) var levels: [Level] = []
    private(set) var currentIndex: Int = 0

    var current: Level { levels[currentIndex] }
    var isLastLevel: Bool { currentIndex >= levels.count - 1 }

    // Stability-hold bookkeeping (seconds the success condition has held).
    private var heldSeconds: Double = 0
    // Fail bookkeeping: seconds the build has stayed *settled but short* of
    // the goal. A structure is only declared failed once this passes
    // `failGrace`, so the brief zero-velocity instants while a freshly
    // dropped tile bounces / the tower wobbles aren't mis-read as a final
    // failed state.
    private var failSeconds: Double = 0
    private let failGrace: Double = 0.8
    private var lastTick: Double = 0

    init() { buildLevels() }

    func select(index: Int) { currentIndex = max(0, min(levels.count - 1, index)) }
    func advance() { if !isLastLevel { currentIndex += 1 } }
    func reset() { currentIndex = 0 }

    func resetTimers(now: Double) {
        heldSeconds = 0
        failSeconds = 0
        lastTick = now
    }

    // MARK: - Level catalogue

    private func buildLevels() {
        levels = [
            // ── Act I: Stacking & stability ───────────────────────────────
            Level(
                index: 0,
                title: "First Stack",
                subtitle: "Tutorial · Stacking",
                goal: .buildTower(height: 1.6, minStacked: 2, holdSeconds: 1.5),
                tileBudget: 3,
                supply: [
                    TileSpec(suit: .characters, value: 9, material: .ivory),
                    TileSpec(suit: .bamboo, value: 2, material: .ivory),
                    TileSpec(suit: .dot, value: 3, material: .ivory)
                ],
                slots: [],
                seesawBase: nil,
                hint: "Drag a tile onto another to stack it. Reach 1.6 and hold steady."
            ),
            Level(
                index: 1,
                title: "Balance Tower",
                subtitle: "Structural · Stability",
                goal: .buildTower(height: 3.2, minStacked: 3, holdSeconds: 3.0),
                tileBudget: 5,
                supply: [
                    TileSpec(suit: .characters, value: 9, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 2, material: .ivory),
                    TileSpec(suit: .dot, value: 3, material: .ivory),
                    TileSpec(suit: .characters, value: 5, material: .ivory),
                    TileSpec(suit: .honor, value: 5, material: .jade)
                ],
                slots: [],
                seesawBase: nil,
                hint: "Heavy obsidian base, grippy ivory on top. Reach 3.2 and hold 3s."
            ),
            Level(
                index: 2,
                title: "Spire",
                subtitle: "Structural · Stability",
                goal: .buildTower(height: 4.6, minStacked: 4, holdSeconds: 3.0),
                tileBudget: 6,
                supply: [
                    TileSpec(suit: .characters, value: 9, material: .obsidian),
                    TileSpec(suit: .dot, value: 8, material: .ivory),
                    TileSpec(suit: .bamboo, value: 6, material: .ivory),
                    TileSpec(suit: .characters, value: 4, material: .ivory),
                    TileSpec(suit: .dot, value: 2, material: .ivory),
                    TileSpec(suit: .honor, value: 1, material: .jade)
                ],
                slots: [],
                seesawBase: nil,
                hint: "Go higher — 4 tiles stacked, reach 4.6 and keep it standing."
            ),

            // ── Act II: Balance / centre of gravity ───────────────────────
            Level(
                index: 3,
                title: "Center of Gravity",
                subtitle: "Strategy · Balance",
                goal: .centerOfGravity(support: SCNVector3(0, 0, 0), maxOffset: 1.2, holdSeconds: 2.5),
                tileBudget: 4,
                supply: [
                    TileSpec(suit: .dot, value: 4, material: .jade),
                    TileSpec(suit: .dot, value: 5, material: .jade),
                    TileSpec(suit: .bamboo, value: 6, material: .ivory),
                    TileSpec(suit: .bamboo, value: 7, material: .ivory)
                ],
                slots: [],
                seesawBase: nil,
                hint: "Place tiles symmetrically on the pedestal. Keep the balance bubble centred."
            ),
            Level(
                index: 4,
                title: "Tightrope",
                subtitle: "Strategy · Balance",
                goal: .centerOfGravity(support: SCNVector3(0, 0, 0), maxOffset: 0.9, holdSeconds: 3.0),
                tileBudget: 5,
                supply: [
                    TileSpec(suit: .characters, value: 3, material: .jade),
                    TileSpec(suit: .characters, value: 4, material: .jade),
                    TileSpec(suit: .dot, value: 6, material: .jade),
                    TileSpec(suit: .dot, value: 7, material: .jade),
                    TileSpec(suit: .honor, value: 2, material: .ivory)
                ],
                slots: [],
                seesawBase: nil,
                hint: "Tighter tolerance. Counterweight each side so the centre of mass barely moves."
            ),
            Level(
                index: 5,
                title: "Cantilever",
                subtitle: "Strategy · Balance",
                goal: .centerOfGravity(support: SCNVector3(0, 0, 0), maxOffset: 1.0, holdSeconds: 3.0),
                tileBudget: 6,
                supply: [
                    TileSpec(suit: .bamboo, value: 1, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 9, material: .obsidian),
                    TileSpec(suit: .dot, value: 3, material: .ivory),
                    TileSpec(suit: .dot, value: 5, material: .ivory),
                    TileSpec(suit: .characters, value: 6, material: .jade),
                    TileSpec(suit: .characters, value: 7, material: .jade)
                ],
                slots: [],
                seesawBase: nil,
                hint: "Use the heavy obsidian pair as counterweights on opposite sides."
            ),

            // ── Act III: Geometric structures ─────────────────────────────
            Level(
                index: 6,
                title: "Gateway",
                subtitle: "Structural · Geometry",
                goal: .geometricStructure,
                tileBudget: 3,
                supply: [
                    TileSpec(suit: .characters, value: 1, material: .ivory),
                    TileSpec(suit: .characters, value: 2, material: .ivory),
                    TileSpec(suit: .dot, value: 5, material: .jade)
                ],
                slots: [
                    StructureSlot(position: SCNVector3(-1.4, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 1.4, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 0.0, 1.6, 0), orientation: .flat)
                ],
                seesawBase: nil,
                hint: "Two upright posts, one flat lintel across the top. Match each glowing ghost."
            ),
            Level(
                index: 7,
                title: "Arch of Jade",
                subtitle: "Structural · Geometry",
                goal: .geometricStructure,
                tileBudget: 5,
                supply: [
                    TileSpec(suit: .characters, value: 1, material: .ivory),
                    TileSpec(suit: .characters, value: 2, material: .ivory),
                    TileSpec(suit: .bamboo, value: 3, material: .jade),
                    TileSpec(suit: .bamboo, value: 4, material: .jade),
                    TileSpec(suit: .dot, value: 5, material: .jade)
                ],
                slots: [
                    StructureSlot(position: SCNVector3(-2.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 2.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-1.0, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 1.0, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 0.0, 2.1, 0), orientation: .edge)
                ],
                seesawBase: nil,
                hint: "Upright legs, flat shoulders, an edge keystone on top."
            ),
            Level(
                index: 8,
                title: "Twin Towers",
                subtitle: "Structural · Geometry",
                goal: .geometricStructure,
                tileBudget: 6,
                supply: [
                    TileSpec(suit: .dot, value: 1, material: .ivory),
                    TileSpec(suit: .dot, value: 2, material: .ivory),
                    TileSpec(suit: .dot, value: 3, material: .ivory),
                    TileSpec(suit: .dot, value: 4, material: .ivory),
                    TileSpec(suit: .bamboo, value: 5, material: .jade),
                    TileSpec(suit: .bamboo, value: 6, material: .jade)
                ],
                slots: [
                    StructureSlot(position: SCNVector3(-2.2, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-2.2, 2.1, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 2.2, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 2.2, 2.1, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-2.2, 3.0, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 2.2, 3.0, 0), orientation: .flat)
                ],
                seesawBase: nil,
                hint: "Build two matching towers — upright bodies, flat caps."
            ),

            // ── Act IV: Chain reactions & mechanisms ──────────────────────
            Level(
                index: 9,
                title: "Tipping Point",
                subtitle: "Physics · Chain",
                goal: .dominoMechanism(tokenAbove: 2.4),
                tileBudget: 4,
                supply: [
                    TileSpec(suit: .bamboo, value: 1, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 2, material: .obsidian),
                    TileSpec(suit: .dot, value: 3, material: .obsidian),
                    TileSpec(suit: .dot, value: 4, material: .obsidian)
                ],
                slots: [],
                seesawBase: SCNVector3(3.2, 0, 0),
                hint: "Line a few upright dominoes toward the seesaw and topple the first."
            ),
            Level(
                index: 10,
                title: "Domino Engine",
                subtitle: "Physics · Chain · Mechanism",
                goal: .dominoMechanism(tokenAbove: 3.0),
                tileBudget: 6,
                supply: [
                    TileSpec(suit: .bamboo, value: 1, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 2, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 3, material: .obsidian),
                    TileSpec(suit: .dot, value: 4, material: .obsidian),
                    TileSpec(suit: .dot, value: 6, material: .obsidian),
                    TileSpec(suit: .characters, value: 8, material: .obsidian)
                ],
                slots: [],
                seesawBase: SCNVector3(3.2, 0, 0),
                hint: "Longer chain, higher launch. Space the upright dominoes evenly."
            ),
            Level(
                index: 11,
                title: "Catapult",
                subtitle: "Physics · Mechanism",
                goal: .dominoMechanism(tokenAbove: 3.8),
                tileBudget: 6,
                supply: [
                    TileSpec(suit: .characters, value: 9, material: .obsidian),
                    TileSpec(suit: .characters, value: 8, material: .obsidian),
                    TileSpec(suit: .dot, value: 7, material: .obsidian),
                    TileSpec(suit: .dot, value: 6, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 5, material: .obsidian),
                    TileSpec(suit: .bamboo, value: 4, material: .obsidian)
                ],
                slots: [],
                seesawBase: SCNVector3(3.2, 0, 0),
                hint: "Drop heavy tiles hard onto the near end to launch the token highest."
            ),

            // ── Act V: Mixed mastery ──────────────────────────────────────
            Level(
                index: 12,
                title: "Grand Stack",
                subtitle: "Structural · Mastery",
                goal: .buildTower(height: 5.6, minStacked: 5, holdSeconds: 3.5),
                tileBudget: 7,
                supply: [
                    TileSpec(suit: .characters, value: 9, material: .obsidian),
                    TileSpec(suit: .characters, value: 8, material: .obsidian),
                    TileSpec(suit: .dot, value: 6, material: .ivory),
                    TileSpec(suit: .dot, value: 5, material: .ivory),
                    TileSpec(suit: .bamboo, value: 4, material: .ivory),
                    TileSpec(suit: .bamboo, value: 3, material: .ivory),
                    TileSpec(suit: .honor, value: 1, material: .jade)
                ],
                slots: [],
                seesawBase: nil,
                hint: "The tallest tower yet. Wide heavy base, taper upward, keep it dead steady."
            ),
            Level(
                index: 13,
                title: "Keystone Bridge",
                subtitle: "Geometry · Mastery",
                goal: .geometricStructure,
                tileBudget: 7,
                supply: [
                    TileSpec(suit: .characters, value: 1, material: .ivory),
                    TileSpec(suit: .characters, value: 2, material: .ivory),
                    TileSpec(suit: .bamboo, value: 3, material: .ivory),
                    TileSpec(suit: .bamboo, value: 4, material: .jade),
                    TileSpec(suit: .dot, value: 5, material: .jade),
                    TileSpec(suit: .dot, value: 6, material: .jade),
                    TileSpec(suit: .honor, value: 5, material: .obsidian)
                ],
                slots: [
                    StructureSlot(position: SCNVector3(-3.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 3.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-1.8, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 1.8, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3(-0.9, 2.0, 0), orientation: .edge),
                    StructureSlot(position: SCNVector3( 0.9, 2.0, 0), orientation: .edge),
                    StructureSlot(position: SCNVector3( 0.0, 2.4, 0), orientation: .flat)
                ],
                seesawBase: nil,
                hint: "The masterwork: two piers, flat spans, edge approaches, a flat keystone crowning the bridge."
            )
        ]
        // Extend the hand-built catalogue with a long procedurally-generated
        // ladder so there are 50+ levels total. Every generated level is
        // tuned to stay physically achievable (see makeProceduralLevels).
        levels.append(contentsOf: makeProceduralLevels(from: levels.count))
    }

    // MARK: - Procedural level ladder

    /// Builds the extended ladder (index `start`...) by interleaving the four
    /// goal families at a steadily rising difficulty. Returns 40 levels, so
    /// combined with the 14 hand-built ones the game ships 54 levels.
    private func makeProceduralLevels(from start: Int) -> [Level] {
        // Per-family difficulty rows (10 each), easiest → hardest.
        // Tower: (height, minStacked, hold, budget). height stays ≤ ~80% of
        // budget·0.62 so a clean flat stack can always reach it.
        let tower: [(Float, Int, Double, Int)] = [
            (1.8, 3, 2.0, 4), (2.1, 3, 2.5, 5), (2.4, 4, 2.5, 5), (2.6, 4, 3.0, 6),
            (2.9, 5, 3.0, 6), (3.1, 5, 3.0, 7), (3.3, 5, 3.5, 7), (3.5, 6, 3.5, 8),
            (3.7, 6, 3.5, 8), (3.9, 6, 4.0, 8)
        ]
        // Balance: (maxOffset, hold, budget). Tolerance tightens, hold grows.
        let balance: [(Float, Double, Int)] = [
            (1.4, 2.0, 3), (1.3, 2.0, 3), (1.2, 2.5, 4), (1.1, 2.5, 4),
            (1.05, 3.0, 5), (1.0, 3.0, 5), (0.95, 3.0, 5), (0.9, 3.5, 6),
            (0.85, 3.5, 6), (0.8, 4.0, 6)
        ]
        // Geometry: which validated slot template (= budget) to use.
        let geometry: [GeoTemplate] = [
            .gate, .gate, .arch, .arch, .twin, .twin, .gate, .arch, .twin, .bridge
        ]
        // Domino: (tokenAbove, budget). Higher launch target each row.
        let domino: [(Float, Int)] = [
            (2.0, 4), (2.2, 4), (2.4, 5), (2.6, 5), (2.8, 6),
            (3.0, 6), (3.2, 6), (3.4, 6), (3.6, 6), (3.8, 6)
        ]

        var out: [Level] = []
        var i = start
        for r in 0..<10 {
            let t = tower[r]
            out.append(towerLevel(i, n: r + 1, height: t.0, stack: t.1, hold: t.2, budget: t.3)); i += 1
            let b = balance[r]
            out.append(balanceLevel(i, n: r + 1, maxOffset: b.0, hold: b.1, budget: b.2)); i += 1
            out.append(geometryLevel(i, n: r + 1, template: geometry[r])); i += 1
            let d = domino[r]
            out.append(dominoLevel(i, n: r + 1, tokenAbove: d.0, budget: d.1)); i += 1
        }
        return out
    }

    // MARK: Generated-level builders

    private func towerLevel(_ index: Int, n: Int, height: Float, stack: Int,
                            hold: Double, budget: Int) -> Level {
        Level(index: index,
              title: "Stacker \(roman(n))",
              subtitle: "Structural · Stability",
              goal: .buildTower(height: height, minStacked: stack, holdSeconds: hold),
              tileBudget: budget,
              supply: towerSupply(budget),
              slots: [], seesawBase: nil,
              hint: String(format: "Heavy base, grippy ivory on top. Reach %.1f, stack %d, hold %.0fs.", height, stack, hold))
    }

    private func balanceLevel(_ index: Int, n: Int, maxOffset: Float,
                              hold: Double, budget: Int) -> Level {
        Level(index: index,
              title: "Equilibrium \(roman(n))",
              subtitle: "Strategy · Balance",
              goal: .centerOfGravity(support: SCNVector3(0, 0, 0), maxOffset: maxOffset, holdSeconds: hold),
              tileBudget: budget,
              supply: balanceSupply(budget),
              slots: [], seesawBase: nil,
              hint: String(format: "Place symmetrically — keep the centre of mass within %.2f for %.0fs.", maxOffset, hold))
    }

    private func geometryLevel(_ index: Int, n: Int, template: GeoTemplate) -> Level {
        let slots = template.slots
        return Level(index: index,
                     title: "Architect \(roman(n))",
                     subtitle: "Structural · Geometry",
                     goal: .geometricStructure,
                     tileBudget: slots.count,
                     supply: geometrySupply(count: slots.count),
                     slots: slots, seesawBase: nil,
                     hint: "Match every glowing ghost — get position and orientation right.")
    }

    private func dominoLevel(_ index: Int, n: Int, tokenAbove: Float, budget: Int) -> Level {
        Level(index: index,
              title: "Chain \(roman(n))",
              subtitle: "Physics · Chain",
              goal: .dominoMechanism(tokenAbove: tokenAbove),
              tileBudget: budget,
              supply: dominoSupply(budget),
              slots: [], seesawBase: SCNVector3(3.2, 0, 0),
              hint: String(format: "Line upright dominoes toward the seesaw; launch the token past %.1f.", tokenAbove))
    }

    // MARK: Generated supply / slot helpers

    private let suitCycle: [TileSuit] = [.characters, .bamboo, .dot, .honor]

    private func spec(_ k: TileMaterialKind, _ i: Int) -> TileSpec {
        TileSpec(suit: suitCycle[i % suitCycle.count], value: (i % 9) + 1, material: k)
    }

    /// Heavy obsidian base, grippy ivory middle, a light jade crown.
    private func towerSupply(_ budget: Int) -> [TileSpec] {
        var out: [TileSpec] = []
        for i in 0..<budget {
            let k: TileMaterialKind = (i == 0) ? .obsidian : (i == budget - 1 ? .jade : .ivory)
            out.append(spec(k, i))
        }
        return out
    }

    /// Alternating jade / ivory pairs for counter-weighting.
    private func balanceSupply(_ budget: Int) -> [TileSpec] {
        (0..<budget).map { spec($0 % 2 == 0 ? .jade : .ivory, $0) }
    }

    /// Ivory legs, jade spans — one tile per slot.
    private func geometrySupply(count: Int) -> [TileSpec] {
        (0..<count).map { spec($0 < count / 2 ? .ivory : .jade, $0) }
    }

    /// Uniform heavy obsidian dominoes for reliable chains.
    private func dominoSupply(_ budget: Int) -> [TileSpec] {
        (0..<budget).map { spec(.obsidian, $0) }
    }

    private func roman(_ n: Int) -> String {
        let map: [(Int, String)] = [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var v = n, s = ""
        for (val, sym) in map { while v >= val { s += sym; v -= val } }
        return s
    }

    /// Validated, physically-buildable slot templates reused from the
    /// hand-authored geometry levels.
    private enum GeoTemplate {
        case gate, arch, twin, bridge
        var slots: [StructureSlot] {
            switch self {
            case .gate:
                return [
                    StructureSlot(position: SCNVector3(-1.4, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 1.4, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 0.0, 1.6, 0), orientation: .flat)
                ]
            case .arch:
                return [
                    StructureSlot(position: SCNVector3(-2.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 2.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-1.0, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 1.0, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 0.0, 2.1, 0), orientation: .edge)
                ]
            case .twin:
                return [
                    StructureSlot(position: SCNVector3(-2.2, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-2.2, 2.1, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 2.2, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 2.2, 2.1, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-2.2, 3.0, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 2.2, 3.0, 0), orientation: .flat)
                ]
            case .bridge:
                return [
                    StructureSlot(position: SCNVector3(-3.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3( 3.0, 0.7, 0), orientation: .upright),
                    StructureSlot(position: SCNVector3(-1.8, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3( 1.8, 1.6, 0), orientation: .flat),
                    StructureSlot(position: SCNVector3(-0.9, 2.0, 0), orientation: .edge),
                    StructureSlot(position: SCNVector3( 0.9, 2.0, 0), orientation: .edge),
                    StructureSlot(position: SCNVector3( 0.0, 2.4, 0), orientation: .flat)
                ]
            }
        }
    }

    // MARK: - Evaluation

    /// Evaluates the current level against the live physics state, advancing
    /// the stability-hold timer. `now` is a monotonically increasing time
    /// (the SceneKit render time). Returns outcome + HUD progress.
    func evaluate(engine: PhysicsEngine,
                  placedCount: Int,
                  goalTriggered: Bool,
                  now: Double) -> (LevelOutcome, LevelProgress) {
        // Clamp dt so the first frame (when `now` jumps from 0 to the live
        // render clock) or any hitch can't make a timer leap forward.
        let dt = min(1.0 / 30.0, max(0, now - lastTick))
        lastTick = now
        var progress = LevelProgress()

        // Shared fail gate: only declare a loss once the build has been
        // *settled and short of the goal* continuously for `failGrace`, so
        // the momentary zero-velocity instants while a dropped tile bounces
        // or the tower wobbles aren't read as a final failed state.
        func failGate(_ settledAndShort: Bool, reason: String) -> LevelOutcome? {
            failSeconds = settledAndShort ? failSeconds + dt : 0
            return failSeconds >= failGrace ? .lost(reason: reason) : nil
        }

        switch current.goal {

        case .buildTower(let height, let minStacked, let hold):
            let h = engine.stackHeight
            let stacked = engine.stackedCount()
            progress.headline = String(format: "Height %.1f / %.1f  ·  stacked %d/%d", h, height, stacked, minStacked)
            progress.fraction = Double(min(1, h / height))
            let conditionMet = h >= height && stacked >= minStacked && engine.allTilesAtRest
            heldSeconds = conditionMet ? heldSeconds + dt : 0
            progress.holdFraction = min(1, heldSeconds / hold)
            if heldSeconds >= hold { return (.won, progress) }
            let short = placedCount >= current.tileBudget && engine.allTilesAtRest && !conditionMet
            if let loss = failGate(short, reason: "Structure didn't reach \(String(format: "%.1f", height)) or wasn't stacked. Build taller & steadier.") {
                return (loss, progress)
            }
            return (.playing, progress)

        case .centerOfGravity(let support, let maxOffset, let hold):
            let offset = engine.balanceOffset(support: support)
            progress.balanceOffset = offset
            progress.balanceMax = maxOffset
            progress.headline = String(format: "Balance offset %.2f / %.2f", offset, maxOffset)
            progress.fraction = Double(max(0, 1 - offset / maxOffset))
            let standing = engine.standingCount(minY: 0.3)
            let conditionMet = placedCount >= 3 && offset <= maxOffset && engine.allTilesAtRest && standing >= 3
            heldSeconds = conditionMet ? heldSeconds + dt : 0
            progress.holdFraction = min(1, heldSeconds / hold)
            if heldSeconds >= hold { return (.won, progress) }
            let short = placedCount >= current.tileBudget && engine.allTilesAtRest && !conditionMet
            if let loss = failGate(short, reason: "Off balance — the centre of mass drifted too far. Place more symmetrically.") {
                return (loss, progress)
            }
            return (.playing, progress)

        case .geometricStructure:
            let filled = engine.filledSlots()
            let total = max(1, engine.slotCount)
            progress.headline = "Slots filled \(filled) / \(total)"
            progress.fraction = Double(filled) / Double(total)
            if filled >= total && engine.allTilesAtRest { return (.won, progress) }
            let short = placedCount >= current.tileBudget && engine.allTilesAtRest && filled < total
            if let loss = failGate(short, reason: "Not every slot is filled correctly. Match position and orientation to each ghost.") {
                return (loss, progress)
            }
            return (.playing, progress)

        case .dominoMechanism(let tokenAbove):
            let th = engine.tokenHeight() ?? 0
            progress.headline = String(format: "Launch token to %.1f (now %.1f)", tokenAbove, th)
            progress.fraction = Double(min(1, th / tokenAbove))
            if th >= tokenAbove { return (.won, progress) }
            let short = placedCount >= current.tileBudget && engine.allTilesAtRest && th < tokenAbove
            if let loss = failGate(short, reason: "The chain didn't launch the token. Line dominoes upright toward the seesaw.") {
                return (loss, progress)
            }
            return (.playing, progress)
        }
    }
}

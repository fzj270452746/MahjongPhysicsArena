//
//  TileModels.swift
//  MahjongPhysicsArena
//
//  Value types describing a mahjong tile as a *physics object*, not a
//  game piece in any traditional mahjong ruleset. Suit/value only drive
//  the engraved face; material drives mass, friction and restitution.
//

import UIKit
import SceneKit

/// The four classic tile families. Used only to pick a face glyph — there
/// is no melding, no winning hand, no scoring by suit. Purely cosmetic.
enum TileSuit: CaseIterable {
    case characters   // 萬
    case bamboo       // 條
    case dot          // 筒
    case honor        // dragons / winds

    /// The engraved face text for a given value (1...9). Numbered suits
    /// show the Chinese numeral over the suit character (e.g. 五 / 萬), just
    /// like a real tile. Honor tiles show a single wind/dragon glyph.
    func glyph(for value: Int) -> String {
        let numerals = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
        let n = numerals[max(0, min(8, value - 1))]
        switch self {
        case .characters: return "\(n)\n萬"
        case .bamboo:     return "\(n)\n索"
        case .dot:        return "\(n)\n筒"
        case .honor:
            let honors = ["東", "南", "西", "北", "中", "發", "白"]
            return honors[max(0, min(6, value - 1))]
        }
    }

    /// Whether this suit's face is a single (honor) glyph vs. a stacked
    /// numeral+suit layout. Drives the face font sizing.
    var isSingleGlyph: Bool { self == .honor }

    var accent: UIColor {
        switch self {
        case .characters: return UIColor(red: 0.80, green: 0.12, blue: 0.16, alpha: 1) // cinnabar
        case .bamboo:     return UIColor(red: 0.10, green: 0.55, blue: 0.32, alpha: 1) // jade green
        case .dot:        return UIColor(red: 0.10, green: 0.35, blue: 0.70, alpha: 1) // cobalt
        case .honor:      return UIColor(red: 0.72, green: 0.55, blue: 0.12, alpha: 1) // gold
        }
    }
}

/// Physical substance of the tile. This is the gameplay-relevant axis:
/// it changes how the tile behaves under gravity and collision.
enum TileMaterialKind: CaseIterable {
    case jade
    case ivory
    case obsidian

    /// Base body color of the tile.
    var bodyColor: UIColor {
        switch self {
        case .jade:     return UIColor(red: 0.78, green: 0.93, blue: 0.82, alpha: 1)
        case .ivory:    return UIColor(red: 0.96, green: 0.94, blue: 0.86, alpha: 1)
        case .obsidian: return UIColor(red: 0.16, green: 0.17, blue: 0.21, alpha: 1)
        }
    }

    /// Face engraving color, chosen for contrast against the body.
    var faceColor: UIColor {
        switch self {
        case .jade, .ivory: return UIColor(white: 0.12, alpha: 1)
        case .obsidian:     return UIColor(red: 0.95, green: 0.85, blue: 0.55, alpha: 1)
        }
    }

    /// Mass in kg-ish units. Heavier substances drop faster into stacks
    /// and are harder to topple — central to the structural puzzles.
    var mass: CGFloat {
        switch self {
        case .jade:     return 1.6
        case .ivory:    return 1.0
        case .obsidian: return 2.4
        }
    }

    var friction: CGFloat {
        switch self {
        case .jade:     return 0.45
        case .ivory:    return 0.65
        case .obsidian: return 0.30
        }
    }

    var restitution: CGFloat {
        switch self {
        case .jade:     return 0.25
        case .ivory:    return 0.12
        case .obsidian: return 0.42
        }
    }

    /// Specular sharpness for the rendered material.
    var roughness: CGFloat {
        switch self {
        case .jade:     return 0.25
        case .ivory:    return 0.45
        case .obsidian: return 0.10
        }
    }

    var displayName: String {
        switch self {
        case .jade:     return "Jade"
        case .ivory:    return "Ivory"
        case .obsidian: return "Obsidian"
        }
    }

    /// A one-line strategic hint shown when the tile is selected, so the
    /// player understands *why* they'd pick this substance for a puzzle.
    var strategyNote: String {
        switch self {
        case .jade:     return "Balanced — medium weight, decent grip."
        case .ivory:    return "Light & grippy — best for tall stable stacks."
        case .obsidian: return "Heavy & slick — drives chains & triggers."
        }
    }
}

/// How a tile is oriented when placed. This is central to construction:
/// flat tiles stack into towers, upright tiles line up as dominoes, edge
/// tiles bridge gaps. Each orientation maps to a rotation of the box body.
enum TileOrientation: CaseIterable {
    case flat       // lying face-up, most stable — stacking
    case upright    // standing tall on its short edge — dominoes / walls
    case edge       // resting on a long edge — spanning / bridging

    /// Euler angles applied to the tile node for this orientation.
    var eulerAngles: SCNVector3 {
        switch self {
        case .flat:    return SCNVector3(-Float.pi / 2, 0, 0)  // face up
        case .upright: return SCNVector3(0, 0, 0)              // standing
        case .edge:    return SCNVector3(0, 0, Float.pi / 2)   // on side
        }
    }

    var label: String {
        switch self {
        case .flat:    return "Flat"
        case .upright: return "Upright"
        case .edge:    return "Edge"
        }
    }

    /// SF Symbol-ish text glyph for the orientation toggle button.
    var glyph: String {
        switch self {
        case .flat:    return "▭"
        case .upright: return "▯"
        case .edge:    return "◣"
        }
    }

    func next() -> TileOrientation {
        let all = TileOrientation.allCases
        let i = all.firstIndex(of: self)!
        return all[(i + 1) % all.count]
    }
}

/// Immutable description of a single tile. The factory turns this into a
/// renderable, physics-enabled node.
struct TileSpec {
    let suit: TileSuit
    let value: Int            // 1...9
    let material: TileMaterialKind

    static func random() -> TileSpec {
        TileSpec(suit: TileSuit.allCases.randomElement()!,
                 value: Int.random(in: 1...9),
                 material: TileMaterialKind.allCases.randomElement()!)
    }

    var faceText: String { suit.glyph(for: value) }
}

/// A target slot for geometric-structure levels: the player must place a
/// tile here, in (roughly) the required orientation, to light it up.
struct StructureSlot {
    let position: SCNVector3
    let orientation: TileOrientation
}

/// Physics category bitmasks. Kept here so engine, factory and level code
/// all agree on the same numbering.
struct PhysicsCategory {
    static let none:    Int = 0
    static let tile:    Int = 1 << 0
    static let floor:   Int = 1 << 1
    static let goal:    Int = 1 << 2   // target drop zone sensor
    static let wall:    Int = 1 << 3
    static let mechanism: Int = 1 << 4 // seesaw / lever parts
    static let trigger: Int = 1 << 5   // pressure-plate / target sensor
}

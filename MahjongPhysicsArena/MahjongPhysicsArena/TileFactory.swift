//
//  TileFactory.swift
//  MahjongPhysicsArena
//
//  Procedurally builds realistic 3D mahjong tiles entirely in code — no
//  external art assets. A tile is a rounded SCNBox with a layered PBR
//  material set. The face texture is drawn with Core Graphics and shows
//  AUTHENTIC suit artwork:
//
//    • Dots (筒)  — arrays of concentric "coin" circles, 1...9
//    • Bamboo (索) — columns of green bamboo sticks with nodes
//    • Characters (萬) — the numeral above the 萬 character, in red
//    • Honors      — a single wind/dragon glyph (東南西北中發白)
//
//  Faces are bone-white with a carved recess, like real ivory/bone tiles,
//  so the coloured artwork reads clearly regardless of tile substance.
//

import SceneKit
import UIKit

enum TileFactory {

    /// Standard tile dimensions (SceneKit units ≈ centimetres).
    static let size = SCNVector3(1.0, 1.4, 0.62)

    /// Builds a fully configured, physics-ready tile node from a spec,
    /// oriented as requested. The orientation rotates the visible body; the
    /// physics shape is local to the node so it rotates with it.
    static func makeTile(from spec: TileSpec,
                         orientation: TileOrientation = .flat) -> SCNNode {
        let w = CGFloat(size.x), h = CGFloat(size.y), l = CGFloat(size.z)

        let box = SCNBox(width: w, height: h, length: l,
                         chamferRadius: min(w, h) * 0.12)

        let face = faceMaterial(for: spec)
        let body = bodyMaterial(for: spec.material)
        let edge = edgeMaterial(for: spec.material)
        // SCNBox material order: front, right, back, left, top, bottom.
        box.materials = [face, edge, body, edge, edge, edge]

        let node = SCNNode(geometry: box)
        node.name = "tile"
        node.castsShadow = true
        node.eulerAngles = orientation.eulerAngles
        node.attachTilePhysics(material: spec.material, size: size)

        node.setValue(spec.material.displayName, forKey: "materialName")
        node.setValue(spec.faceText, forKey: "faceText")
        node.setValue(spec.material.mass, forKey: "tileMass")
        return node
    }

    /// A translucent "ghost" tile used to preview placement and to mark
    /// target slots in geometric-structure levels. No physics body.
    static func makeGhost(from spec: TileSpec,
                          orientation: TileOrientation = .flat,
                          opacity: CGFloat = 0.4) -> SCNNode {
        let w = CGFloat(size.x), h = CGFloat(size.y), l = CGFloat(size.z)
        let box = SCNBox(width: w, height: h, length: l, chamferRadius: min(w, h) * 0.12)
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 0.5)
        m.emission.contents = UIColor(red: 1.0, green: 0.8, blue: 0.4, alpha: 1)
        m.isDoubleSided = true
        box.materials = [m]
        let node = SCNNode(geometry: box)
        node.eulerAngles = orientation.eulerAngles
        node.opacity = opacity
        node.castsShadow = false
        return node
    }

    /// Renders just the 2D face artwork for a spec — used by the supply
    /// panel chips so they match the 3D tiles exactly.
    static func faceImage(for spec: TileSpec) -> UIImage {
        return faceTexture(for: spec)
    }

    // MARK: - Materials

    /// The back/body substance: jade, ivory or obsidian, glossy PBR.
    private static func bodyMaterial(for kind: TileMaterialKind) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = kind.bodyColor
        m.roughness.contents = kind.roughness
        m.metalness.contents = (kind == .obsidian) ? 0.35 : 0.0
        m.clearCoat.contents = 0.6
        m.clearCoatRoughness.contents = 0.15
        if kind == .jade {
            m.emission.contents = UIColor(red: 0.06, green: 0.22, blue: 0.13, alpha: 1)
            m.emission.intensity = 0.15
        }
        return m
    }

    /// Bevelled side faces — a tad darker so edges catch a highlight.
    private static func edgeMaterial(for kind: TileMaterialKind) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = kind.bodyColor.darkened(by: 0.12)
        m.roughness.contents = min(1.0, kind.roughness + 0.15)
        m.metalness.contents = (kind == .obsidian) ? 0.3 : 0.0
        m.clearCoat.contents = 0.4
        return m
    }

    /// The artwork face. Always a polished bone-white plate with the suit
    /// art carved in, plus a normal map faking the engraving depth.
    private static func faceMaterial(for spec: TileSpec) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = faceTexture(for: spec)
        m.roughness.contents = 0.32
        m.metalness.contents = 0.0
        m.clearCoat.contents = 0.8
        m.clearCoatRoughness.contents = 0.08
        m.normal.contents = faceNormalTexture(for: spec)
        m.normal.intensity = 0.7
        return m
    }

    // MARK: - Face texture

    // Aspect matches the tile face (w:h ≈ 1:1.4).
    private static let texSize = CGSize(width: 720, height: 1008)

    private static let boneTop    = UIColor(red: 0.99, green: 0.97, blue: 0.90, alpha: 1)
    private static let boneBottom = UIColor(red: 0.93, green: 0.89, blue: 0.78, alpha: 1)
    private static let cinnabar   = UIColor(red: 0.78, green: 0.10, blue: 0.13, alpha: 1)
    private static let jadeGreen  = UIColor(red: 0.06, green: 0.50, blue: 0.30, alpha: 1)
    private static let inkBlue    = UIColor(red: 0.10, green: 0.22, blue: 0.55, alpha: 1)

    private static func faceTexture(for spec: TileSpec) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: texSize)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let full = CGRect(origin: .zero, size: texSize)

            // Bone plate with a soft vertical gradient.
            let space = CGColorSpaceCreateDeviceRGB()
            if let grad = CGGradient(colorsSpace: space,
                                     colors: [boneTop.cgColor, boneBottom.cgColor] as CFArray,
                                     locations: [0, 1]) {
                cg.drawLinearGradient(grad, start: .zero,
                                      end: CGPoint(x: 0, y: texSize.height), options: [])
            }

            // Carved recessed panel (slightly inset, soft inner shadow look).
            let panel = full.insetBy(dx: 46, dy: 56)
            let panelPath = UIBezierPath(roundedRect: panel, cornerRadius: 56)
            UIColor(red: 0.965, green: 0.94, blue: 0.84, alpha: 1).setFill()
            panelPath.fill()
            // Inner edge shadow.
            cg.saveGState()
            panelPath.addClip()
            cg.setShadow(offset: CGSize(width: 0, height: 6), blur: 18,
                         color: UIColor(white: 0.45, alpha: 0.35).cgColor)
            UIColor(white: 1, alpha: 0).setStroke()
            let rim = UIBezierPath(roundedRect: panel.insetBy(dx: -2, dy: -2), cornerRadius: 56)
            rim.lineWidth = 8
            UIColor(white: 0.4, alpha: 0.25).setStroke()
            rim.stroke()
            cg.restoreGState()

            // Suit artwork inside the panel.
            let art = panel.insetBy(dx: 40, dy: 48)
            switch spec.suit {
            case .dot:        drawDots(count: spec.value, in: art, ctx: cg)
            case .bamboo:     drawBamboo(count: spec.value, in: art, ctx: cg)
            case .characters: drawCharacters(value: spec.value, in: art)
            case .honor:      drawHonor(value: spec.value, in: art)
            }
        }
    }

    // MARK: Dots (筒)

    /// Layout of dot centres (normalised 0...1 within the art rect) per count.
    private static func dotLayout(_ n: Int) -> [(CGFloat, CGFloat)] {
        switch max(1, min(9, n)) {
        case 1: return [(0.5, 0.5)]
        case 2: return [(0.5, 0.2), (0.5, 0.8)]
        case 3: return [(0.2, 0.2), (0.5, 0.5), (0.8, 0.8)]
        case 4: return [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)]
        case 5: return [(0.22, 0.22), (0.78, 0.22), (0.5, 0.5), (0.22, 0.78), (0.78, 0.78)]
        case 6: return [(0.25, 0.18), (0.75, 0.18), (0.25, 0.5), (0.75, 0.5), (0.25, 0.82), (0.75, 0.82)]
        case 7: return [(0.25, 0.16), (0.75, 0.16), (0.5, 0.38),
                        (0.25, 0.6), (0.75, 0.6), (0.25, 0.86), (0.75, 0.86)]
        case 8: return [(0.27, 0.13), (0.73, 0.13), (0.27, 0.38), (0.73, 0.38),
                        (0.27, 0.62), (0.73, 0.62), (0.27, 0.87), (0.73, 0.87)]
        default: return [(0.22, 0.13), (0.5, 0.13), (0.78, 0.13),
                         (0.22, 0.5), (0.5, 0.5), (0.78, 0.5),
                         (0.22, 0.87), (0.5, 0.87), (0.78, 0.87)]
        }
    }

    private static func drawDots(count: Int, in rect: CGRect, ctx: CGContext) {
        let pts = dotLayout(count)
        // Dot radius shrinks as the grid gets denser.
        let cols: CGFloat = count >= 9 ? 3 : (count >= 4 ? 2 : 1)
        let radius = min(rect.width / (cols * 2.4), rect.height / 7.5)
        // Coin colour cycles for visual richness, like real dot tiles.
        let palette = [cinnabar, jadeGreen, inkBlue]
        for (i, p) in pts.enumerated() {
            let c = CGPoint(x: rect.minX + p.0 * rect.width,
                            y: rect.minY + p.1 * rect.height)
            drawCoin(at: c, radius: radius, color: palette[i % palette.count], ctx: ctx)
        }
    }

    /// A single "circle" pip: outer ring, white gap, filled centre.
    private static func drawCoin(at c: CGPoint, radius r: CGFloat, color: UIColor, ctx: CGContext) {
        let outer = UIBezierPath(arcCenter: c, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        color.setFill(); outer.fill()
        let gap = UIBezierPath(arcCenter: c, radius: r * 0.62, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        UIColor(red: 0.96, green: 0.94, blue: 0.86, alpha: 1).setFill(); gap.fill()
        let inner = UIBezierPath(arcCenter: c, radius: r * 0.34, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        color.setFill(); inner.fill()
        // Tiny highlight for a glazed-ceramic look.
        let hi = UIBezierPath(arcCenter: CGPoint(x: c.x - r*0.25, y: c.y - r*0.25),
                              radius: r * 0.12, startAngle: 0, endAngle: .pi*2, clockwise: true)
        UIColor(white: 1, alpha: 0.6).setFill(); hi.fill()
    }

    // MARK: Bamboo (索)

    private static func drawBamboo(count: Int, in rect: CGRect, ctx: CGContext) {
        let n = max(1, min(9, count))
        // 1 bamboo is traditionally a bird; we render a stylised single
        // ornate stick to keep it readable and original.
        // Arrange sticks in up-to-3 columns.
        let positions = bambooLayout(n)
        let stickH = rect.height / 3.4
        let stickW = min(rect.width / 6.5, stickH * 0.26)
        for p in positions {
            let cx = rect.minX + p.0 * rect.width
            let cy = rect.minY + p.1 * rect.height
            drawBambooStick(centre: CGPoint(x: cx, y: cy), width: stickW, height: stickH, ctx: ctx)
        }
    }

    private static func bambooLayout(_ n: Int) -> [(CGFloat, CGFloat)] {
        switch n {
        case 1: return [(0.5, 0.5)]
        case 2: return [(0.5, 0.27), (0.5, 0.73)]
        case 3: return [(0.5, 0.18), (0.28, 0.74), (0.72, 0.74)]
        case 4: return [(0.3, 0.27), (0.7, 0.27), (0.3, 0.73), (0.7, 0.73)]
        case 5: return [(0.28, 0.25), (0.72, 0.25), (0.5, 0.5), (0.28, 0.75), (0.72, 0.75)]
        case 6: return [(0.28, 0.2), (0.5, 0.2), (0.72, 0.2), (0.28, 0.8), (0.5, 0.8), (0.72, 0.8)]
        case 7: return [(0.5, 0.14), (0.28, 0.45), (0.5, 0.45), (0.72, 0.45),
                        (0.28, 0.82), (0.5, 0.82), (0.72, 0.82)]
        case 8: return [(0.28, 0.18), (0.5, 0.18), (0.72, 0.18), (0.39, 0.5), (0.61, 0.5),
                        (0.28, 0.82), (0.5, 0.82), (0.72, 0.82)]
        default: return [(0.26, 0.16), (0.5, 0.16), (0.74, 0.16),
                         (0.26, 0.5), (0.5, 0.5), (0.74, 0.5),
                         (0.26, 0.84), (0.5, 0.84), (0.74, 0.84)]
        }
    }

    private static func drawBambooStick(centre: CGPoint, width w: CGFloat, height h: CGFloat, ctx: CGContext) {
        let rect = CGRect(x: centre.x - w/2, y: centre.y - h/2, width: w, height: h)
        // Body — green rounded bar with a vertical gradient.
        let body = UIBezierPath(roundedRect: rect, cornerRadius: w * 0.4)
        ctx.saveGState(); body.addClip()
        let space = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(colorsSpace: space,
                                 colors: [jadeGreen.lightened(by: 0.12).cgColor,
                                          jadeGreen.darkened(by: 0.10).cgColor] as CFArray,
                                 locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: 0),
                                   end: CGPoint(x: rect.maxX, y: 0), options: [])
        }
        ctx.restoreGState()
        // Node lines (bamboo segments) + red caps.
        cinnabar.setStroke()
        let seg = UIBezierPath()
        seg.lineWidth = max(2, w * 0.18)
        let y1 = rect.minY + h * 0.34, y2 = rect.minY + h * 0.66
        seg.move(to: CGPoint(x: rect.minX, y: y1)); seg.addLine(to: CGPoint(x: rect.maxX, y: y1))
        seg.move(to: CGPoint(x: rect.minX, y: y2)); seg.addLine(to: CGPoint(x: rect.maxX, y: y2))
        seg.stroke()
        // End caps.
        cinnabar.setFill()
        UIBezierPath(ovalIn: CGRect(x: rect.minX, y: rect.minY - w*0.1, width: w, height: w*0.5)).fill()
        UIBezierPath(ovalIn: CGRect(x: rect.minX, y: rect.maxY - w*0.4, width: w, height: w*0.5)).fill()
    }

    // MARK: Characters (萬)

    private static func drawCharacters(value: Int, in rect: CGRect) {
        let numerals = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
        let n = numerals[max(0, min(8, value - 1))] as NSString
        let wan = "萬" as NSString

        // Numeral on top (ink blue), 萬 below (cinnabar) — classic style.
        let topRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.42)
        let botRect = CGRect(x: rect.minX, y: rect.minY + rect.height * 0.42,
                             width: rect.width, height: rect.height * 0.58)

        drawGlyph(n, in: topRect, color: inkBlue, weight: .bold, fillRatio: 0.85)
        drawGlyph(wan, in: botRect, color: cinnabar, weight: .heavy, fillRatio: 0.95)
    }

    // MARK: Honors

    private static func drawHonor(value: Int, in rect: CGRect) {
        let honors = ["東", "南", "西", "北", "中", "發", "白"]
        let g = honors[max(0, min(6, value - 1))] as NSString
        // 中 red, 發 green, others ink blue.
        let color: UIColor
        switch g as String {
        case "中": color = cinnabar
        case "發": color = jadeGreen
        default:   color = inkBlue
        }
        drawGlyph(g, in: rect, color: color, weight: .heavy, fillRatio: 0.92)
    }

    /// Draws a single CJK glyph centred in `rect`, scaled to fill it.
    private static func drawGlyph(_ s: NSString, in rect: CGRect, color: UIColor,
                                  weight: UIFont.Weight, fillRatio: CGFloat) {
        // Binary-free sizing: pick a font size from the rect height, then
        // centre by measured bounds.
        let target = rect.height * fillRatio
        let font = UIFont.systemFont(ofSize: target, weight: weight)
        let para = NSMutableParagraphStyle(); para.alignment = .center
        var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: para]
        var measured = s.size(withAttributes: attrs)
        // Shrink if too wide for the rect.
        if measured.width > rect.width {
            let scaled = font.withSize(target * (rect.width / measured.width) * 0.96)
            attrs[.font] = scaled
            measured = s.size(withAttributes: attrs)
        }
        let origin = CGPoint(x: rect.midX - measured.width / 2,
                             y: rect.midY - measured.height / 2)
        s.draw(at: origin, withAttributes: attrs)
    }

    // MARK: Normal map (engraving depth)

    /// A neutral-blue field with the artwork stamped slightly darker so the
    /// face catches light along the carved edges. We reuse the face image
    /// at low contrast as a cheap bump approximation.
    private static func faceNormalTexture(for spec: TileSpec) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: texSize)
        return renderer.image { ctx in
            UIColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: texSize))
            // Stamp a faint dark version of the art so engraving reads.
            let art = faceTexture(for: spec)
            art.draw(in: CGRect(origin: .zero, size: texSize), blendMode: .multiply, alpha: 0.25)
        }
    }
}

// MARK: - Colour helpers

extension UIColor {
    func lightened(by amount: CGFloat) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: s, brightness: min(1, b + amount), alpha: a)
    }

    func darkened(by amount: CGFloat) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: s, brightness: max(0, b - amount), alpha: a)
    }
}

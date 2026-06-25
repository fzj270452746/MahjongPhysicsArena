//
//  UIView+FX.swift
//  MahjongPhysicsArena
//
//  Reusable UIKit visual-effect helpers: glassmorphism panels, glow,
//  gradient backgrounds and pulsing animations used across the UI.
//

import UIKit

extension UIView {

    /// Adds a frosted-glass blur card with a hairline border.
    @discardableResult
    func applyGlass(cornerRadius: CGFloat = 20,
                    style: UIBlurEffect.Style = .systemUltraThinMaterialDark) -> UIVisualEffectView {
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: style))
        blur.frame = bounds
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // The blur card is purely decorative. Without this it sits on top of
        // the host view's content and swallows touches, so buttons that call
        // applyGlass (Menu, orientation toggle) never fire touchUpInside.
        blur.isUserInteractionEnabled = false
        blur.layer.cornerRadius = cornerRadius
        blur.layer.cornerCurve = .continuous
        blur.clipsToBounds = true
        blur.layer.borderWidth = 1
        blur.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
        insertSubview(blur, at: 0)
        backgroundColor = .clear
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        return blur
    }

    /// Soft outer glow in the given colour.
    func applyGlow(color: UIColor, radius: CGFloat = 16, opacity: Float = 0.9) {
        layer.shadowColor = color.cgColor
        layer.shadowRadius = radius
        layer.shadowOpacity = opacity
        layer.shadowOffset = .zero
        layer.masksToBounds = false
    }

    /// A slow breathing scale+glow loop (title / hero elements).
    func startBreathing(scale: CGFloat = 1.04, duration: TimeInterval = 2.2) {
        let anim = CABasicAnimation(keyPath: "transform.scale")
        anim.fromValue = 1.0
        anim.toValue = scale
        anim.duration = duration
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "breathe")
    }

    /// Energy pulse loop for call-to-action buttons.
    func startPulseGlow(color: UIColor) {
        applyGlow(color: color, radius: 12, opacity: 0.6)
        let anim = CABasicAnimation(keyPath: "shadowRadius")
        anim.fromValue = 10
        anim.toValue = 26
        anim.duration = 1.1
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "pulse")
    }

    func popIn(delay: TimeInterval = 0) {
        alpha = 0
        transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        UIView.animate(withDuration: 0.5, delay: delay,
                       usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5,
                       options: [.allowUserInteraction]) {
            self.alpha = 1
            self.transform = .identity
        }
    }
}

extension CAGradientLayer {
    /// The signature black-gold + jade dark backdrop. Kept dark for drama
    /// but lifted enough that UI and 3D content read clearly.
    static func arenaBackdrop(bounds: CGRect) -> CAGradientLayer {
        let g = CAGradientLayer()
        g.frame = bounds
        g.colors = [
            UIColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1).cgColor,
            UIColor(red: 0.09, green: 0.20, blue: 0.17, alpha: 1).cgColor,
            UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1).cgColor
        ]
        g.locations = [0, 0.55, 1]
        g.startPoint = CGPoint(x: 0, y: 0)
        g.endPoint = CGPoint(x: 1, y: 1)
        return g
    }
}

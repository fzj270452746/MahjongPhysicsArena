//
//  HUDView.swift
//  MahjongPhysicsArena
//
//  Glassmorphism heads-up display for the gameplay scene: objective text,
//  tiles-remaining counter, and transient win/lose banners.
//

import UIKit

protocol HUDViewDelegate: AnyObject {
    func hudDidTapRetry()
    func hudDidTapNext()
    func hudDidTapMenu()
}

final class HUDView: UIView {

    weak var delegate: HUDViewDelegate?

    private let objectivePanel = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let hintLabel = UILabel()
    private let counterPanel = UIView()
    private let counterLabel = UILabel()
    private let menuButton = UIButton(type: .system)

    private let scrim = UIView()
    private let banner = UIView()
    private let bannerLabel = UILabel()
    private let bannerDetail = UILabel()
    private let actionButton = UIButton(type: .system)

    // Progress panel (top-centre): objective progress + stability ring +
    // balance bubble.
    private let progressPanel = UIView()
    private let progressLabel = UILabel()
    private let progressBar = UIView()
    private let progressFill = UIView()
    private var progressFillWidth: NSLayoutConstraint!
    private let holdRing = CAShapeLayer()
    private let holdTrack = CAShapeLayer()
    private let balanceBubble = UIView()
    private let balanceWell = UIView()
    private var bubbleCenterX: NSLayoutConstraint!

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = true
        setupProgress()
        setupObjective()
        setupCounter()
        setupMenu()
        setupBanner()
    }

    required init?(coder: NSCoder) { fatalError() }

    /// The HUD spans the whole screen but is mostly empty. Only let touches
    /// that land on an actual interactive control be captured; everything
    /// else passes through to the scene / supply panel below.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // When the win/lose banner is up it's modal — capture everything so
        // stray taps don't fall through to the scene.
        if !banner.isHidden {
            return super.hitTest(point, with: event)
        }
        guard let hit = super.hitTest(point, with: event) else { return nil }
        // Pass through taps on the HUD's own empty backdrop.
        if hit == self { return nil }
        return hit
    }

    // MARK: Objective panel (top-left)

    private func setupObjective() {
        objectivePanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(objectivePanel)
        let objWidth = objectivePanel.widthAnchor.constraint(equalToConstant: 320)
        objWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            objectivePanel.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 16),
            objectivePanel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
            objWidth,
            // Never let the left panel reach the centre progress panel.
            objectivePanel.trailingAnchor.constraint(lessThanOrEqualTo: progressPanel.leadingAnchor, constant: -12)
        ])

        titleLabel.font = .systemFont(ofSize: 22, weight: .heavy)
        titleLabel.textColor = UIColor(red: 1.0, green: 0.85, blue: 0.5, alpha: 1)
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.6)
        hintLabel.font = .systemFont(ofSize: 13, weight: .regular)
        hintLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        hintLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, hintLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        objectivePanel.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: objectivePanel.topAnchor),
            stack.bottomAnchor.constraint(equalTo: objectivePanel.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: objectivePanel.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: objectivePanel.trailingAnchor)
        ])
        objectivePanel.layoutIfNeeded()
        objectivePanel.applyGlass(cornerRadius: 18)
    }

    // MARK: Counter (top-right)

    private func setupCounter() {
        // Wrap the label in a container: glass goes on the container (behind),
        // the label is a subview on top — otherwise the blur covers the text.
        let panel = counterPanel
        panel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -16),
            panel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 18),
            panel.widthAnchor.constraint(equalToConstant: 150),
            panel.heightAnchor.constraint(equalToConstant: 44),
            // Never let the centre progress panel reach the counter.
            progressPanel.trailingAnchor.constraint(lessThanOrEqualTo: panel.leadingAnchor, constant: -12)
        ])
        panel.layoutIfNeeded()
        panel.applyGlass(cornerRadius: 14)

        counterLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .bold)
        counterLabel.textColor = .white
        counterLabel.textAlignment = .center
        counterLabel.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(counterLabel)
        NSLayoutConstraint.activate([
            counterLabel.leadingAnchor.constraint(equalTo: panel.leadingAnchor),
            counterLabel.trailingAnchor.constraint(equalTo: panel.trailingAnchor),
            counterLabel.topAnchor.constraint(equalTo: panel.topAnchor),
            counterLabel.bottomAnchor.constraint(equalTo: panel.bottomAnchor)
        ])
    }

    private func setupMenu() {
        menuButton.setTitle("☰  Menu", for: .normal)
        menuButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        menuButton.setTitleColor(.white, for: .normal)
        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.addTarget(self, action: #selector(tapMenu), for: .touchUpInside)
        addSubview(menuButton)
        NSLayoutConstraint.activate([
            menuButton.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -16),
            menuButton.topAnchor.constraint(equalTo: counterLabel.bottomAnchor, constant: 10),
            menuButton.widthAnchor.constraint(equalToConstant: 110),
            menuButton.heightAnchor.constraint(equalToConstant: 36)
        ])
        menuButton.layoutIfNeeded()
        menuButton.applyGlass(cornerRadius: 12)
    }

    // MARK: Progress panel (top-centre)

    private func setupProgress() {
        progressPanel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(progressPanel)
        let progWidth = progressPanel.widthAnchor.constraint(equalToConstant: 300)
        progWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            progressPanel.centerXAnchor.constraint(equalTo: centerXAnchor),
            progressPanel.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
            progWidth,
            progressPanel.widthAnchor.constraint(greaterThanOrEqualToConstant: 160)
        ])

        progressLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        progressLabel.textColor = .white
        progressLabel.textAlignment = .center
        progressLabel.translatesAutoresizingMaskIntoConstraints = false

        // Thin progress bar.
        progressBar.backgroundColor = UIColor.white.withAlphaComponent(0.15)
        progressBar.layer.cornerRadius = 3
        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressFill.backgroundColor = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)
        progressFill.layer.cornerRadius = 3
        progressFill.translatesAutoresizingMaskIntoConstraints = false
        progressBar.addSubview(progressFill)

        let stack = UIStackView(arrangedSubviews: [progressLabel, progressBar])
        stack.axis = .vertical
        stack.spacing = 6
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        progressPanel.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: progressPanel.topAnchor),
            stack.bottomAnchor.constraint(equalTo: progressPanel.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: progressPanel.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: progressPanel.trailingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 6),
            progressFill.leadingAnchor.constraint(equalTo: progressBar.leadingAnchor),
            progressFill.topAnchor.constraint(equalTo: progressBar.topAnchor),
            progressFill.bottomAnchor.constraint(equalTo: progressBar.bottomAnchor)
        ])
        progressFillWidth = progressFill.widthAnchor.constraint(equalToConstant: 0)
        progressFillWidth.isActive = true
        progressPanel.layoutIfNeeded()
        progressPanel.applyGlass(cornerRadius: 16)

        setupHoldRing()
        setupBalanceBubble()
    }

    /// A circular stability-hold timer ring to the right of the counter.
    private func setupHoldRing() {
        let ringView = UIView()
        ringView.translatesAutoresizingMaskIntoConstraints = false
        ringView.backgroundColor = .clear
        addSubview(ringView)
        NSLayoutConstraint.activate([
            ringView.widthAnchor.constraint(equalToConstant: 44),
            ringView.heightAnchor.constraint(equalToConstant: 44),
            ringView.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -16),
            ringView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 70)
        ])
        let path = UIBezierPath(arcCenter: CGPoint(x: 22, y: 22), radius: 18,
                                startAngle: -.pi/2, endAngle: 1.5 * .pi, clockwise: true).cgPath
        holdTrack.path = path
        holdTrack.strokeColor = UIColor.white.withAlphaComponent(0.18).cgColor
        holdTrack.fillColor = UIColor.clear.cgColor
        holdTrack.lineWidth = 4
        ringView.layer.addSublayer(holdTrack)
        holdRing.path = path
        holdRing.strokeColor = UIColor(red: 0.4, green: 0.95, blue: 0.6, alpha: 1).cgColor
        holdRing.fillColor = UIColor.clear.cgColor
        holdRing.lineWidth = 4
        holdRing.lineCap = .round
        holdRing.strokeEnd = 0
        ringView.layer.addSublayer(holdRing)
    }

    /// A "spirit-level" bubble: a well with a bubble that drifts off-centre
    /// as the centre of mass moves away from the support.
    private func setupBalanceBubble() {
        balanceWell.translatesAutoresizingMaskIntoConstraints = false
        balanceWell.backgroundColor = UIColor.black.withAlphaComponent(0.3)
        balanceWell.layer.cornerRadius = 14
        balanceWell.layer.borderWidth = 1
        balanceWell.layer.borderColor = UIColor.white.withAlphaComponent(0.25).cgColor
        balanceWell.isHidden = true
        addSubview(balanceWell)
        NSLayoutConstraint.activate([
            balanceWell.centerXAnchor.constraint(equalTo: centerXAnchor),
            balanceWell.topAnchor.constraint(equalTo: progressPanel.bottomAnchor, constant: 10),
            balanceWell.widthAnchor.constraint(equalToConstant: 180),
            balanceWell.heightAnchor.constraint(equalToConstant: 28)
        ])
        balanceBubble.translatesAutoresizingMaskIntoConstraints = false
        balanceBubble.backgroundColor = UIColor(red: 0.4, green: 0.95, blue: 0.6, alpha: 1)
        balanceBubble.layer.cornerRadius = 9
        balanceWell.addSubview(balanceBubble)
        bubbleCenterX = balanceBubble.centerXAnchor.constraint(equalTo: balanceWell.centerXAnchor)
        NSLayoutConstraint.activate([
            balanceBubble.centerYAnchor.constraint(equalTo: balanceWell.centerYAnchor),
            balanceBubble.widthAnchor.constraint(equalToConstant: 18),
            balanceBubble.heightAnchor.constraint(equalToConstant: 18),
            bubbleCenterX
        ])
    }

    // MARK: Win/Lose banner (centre)

    private func setupBanner() {
        // Full-screen dimming scrim that separates the modal banner from the
        // live game view behind it. Added before the banner so it sits below.
        scrim.translatesAutoresizingMaskIntoConstraints = false
        scrim.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        scrim.isHidden = true
        addSubview(scrim)
        NSLayoutConstraint.activate([
            scrim.topAnchor.constraint(equalTo: topAnchor),
            scrim.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrim.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrim.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.isHidden = true
        addSubview(banner)
        let bannerWidth = banner.widthAnchor.constraint(equalToConstant: 360)
        bannerWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: centerXAnchor),
            banner.centerYAnchor.constraint(equalTo: centerYAnchor),
            bannerWidth,
            // Stay inside the screen on narrow / compatibility-mode layouts.
            banner.leadingAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.leadingAnchor, constant: 24),
            banner.trailingAnchor.constraint(lessThanOrEqualTo: safeAreaLayoutGuide.trailingAnchor, constant: -24)
        ])

        bannerLabel.font = .systemFont(ofSize: 34, weight: .black)
        bannerLabel.textAlignment = .center
        bannerDetail.font = .systemFont(ofSize: 15, weight: .regular)
        bannerDetail.textColor = UIColor.white.withAlphaComponent(0.85)
        bannerDetail.textAlignment = .center
        bannerDetail.numberOfLines = 0

        actionButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        actionButton.setTitleColor(.black, for: .normal)
        actionButton.backgroundColor = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)
        actionButton.layer.cornerRadius = 14
        actionButton.layer.cornerCurve = .continuous
        actionButton.translatesAutoresizingMaskIntoConstraints = false
        actionButton.heightAnchor.constraint(equalToConstant: 52).isActive = true
        actionButton.addTarget(self, action: #selector(tapAction), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [bannerLabel, bannerDetail, actionButton])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 28, left: 28, bottom: 28, right: 28)
        banner.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: banner.topAnchor),
            stack.bottomAnchor.constraint(equalTo: banner.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: banner.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: banner.trailingAnchor)
        ])
        banner.layoutIfNeeded()
        banner.applyGlass(cornerRadius: 24)
    }

    // MARK: Public API

    private var advanceOnAction = false

    func configure(level: Level) {
        titleLabel.text = level.title
        subtitleLabel.text = level.subtitle.uppercased()
        hintLabel.text = level.hint
        banner.isHidden = true
        scrim.isHidden = true
    }

    func updateCounter(remaining: Int, budget: Int) {
        counterLabel.text = "TILES  \(remaining)/\(budget)"
    }

    /// Pushes live level progress into the bar / ring / balance bubble.
    func updateProgress(_ p: LevelProgress) {
        progressLabel.text = p.headline
        let maxW = progressBar.bounds.width
        progressFillWidth.constant = maxW * CGFloat(max(0, min(1, p.fraction)))

        holdRing.strokeEnd = CGFloat(max(0, min(1, p.holdFraction)))

        if let offset = p.balanceOffset {
            balanceWell.isHidden = false
            // Map offset∈[0, max] to bubble x∈[0, ±halfTravel].
            let halfTravel: CGFloat = 72
            let norm = CGFloat(max(-1, min(1, offset / p.balanceMax)))
            bubbleCenterX.constant = norm * halfTravel
            let good = offset <= p.balanceMax
            balanceBubble.backgroundColor = good
                ? UIColor(red: 0.4, green: 0.95, blue: 0.6, alpha: 1)
                : UIColor(red: 0.95, green: 0.5, blue: 0.4, alpha: 1)
        } else {
            balanceWell.isHidden = true
        }
    }

    func showWin(canAdvance: Bool, stars: Int) {
        advanceOnAction = canAdvance
        bannerLabel.text = "VICTORY"
        bannerLabel.textColor = UIColor(red: 1.0, green: 0.85, blue: 0.4, alpha: 1)
        let filled = String(repeating: "★", count: max(0, min(3, stars)))
        let empty = String(repeating: "☆", count: 3 - max(0, min(3, stars)))
        bannerDetail.text = "\(filled)\(empty)\nObjective complete."
        bannerDetail.numberOfLines = 0
        actionButton.setTitle(canAdvance ? "Next Level" : "Play Again", for: .normal)
        presentBanner()
    }

    func showLose(reason: String) {
        advanceOnAction = false
        bannerLabel.text = "FAILED"
        bannerLabel.textColor = UIColor(red: 0.5, green: 0.9, blue: 0.6, alpha: 1)
        bannerDetail.text = reason
        actionButton.setTitle("Retry", for: .normal)
        presentBanner()
    }

    private func presentBanner() {
        // The HUD sits *below* the supply panel / instruction label /
        // orientation button in the game view. Lift the whole HUD above its
        // siblings so the scrim covers them and the banner isn't occluded.
        superview?.bringSubviewToFront(self)
        // Bring scrim + banner to the very front inside the HUD too.
        bringSubviewToFront(scrim)
        bringSubviewToFront(banner)
        scrim.isHidden = false
        scrim.alpha = 0
        UIView.animate(withDuration: 0.25) { self.scrim.alpha = 1 }
        banner.isHidden = false
        banner.popIn()
    }

    // MARK: Actions

    @objc private func tapMenu() { delegate?.hudDidTapMenu() }

    @objc private func tapAction() {
        if bannerLabel.text == "VICTORY" && advanceOnAction {
            delegate?.hudDidTapNext()
        } else {
            delegate?.hudDidTapRetry()
        }
    }
}

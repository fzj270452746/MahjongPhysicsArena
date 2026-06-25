//
//  LevelSelectViewController.swift
//  MahjongPhysicsArena
//
//  Portrait level map. Shows a grid of level cards with their title, goal
//  type, star rating and lock state, read from ProgressStore. Tapping an
//  unlocked level launches the landscape game on that index.
//

import UIKit

final class LevelSelectViewController: UIViewController {

    private var backdrop: CAGradientLayer!
    private let scroll = UIScrollView()
    private let grid = UIStackView()
    private let titleLabel = UILabel()
    private let starsLabel = UILabel()

    private let levels = LevelManager()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupBackdrop()
        setupHeader()
        setupGrid()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        OrientationManager.shared.lock(.portrait)
        rebuildCards()   // refresh stars/locks after returning from a level
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        backdrop.frame = view.bounds
    }

    private func setupBackdrop() {
        backdrop = CAGradientLayer.arenaBackdrop(bounds: view.bounds)
        view.layer.insertSublayer(backdrop, at: 0)
    }

    private func setupHeader() {
        titleLabel.text = "SELECT LEVEL"
        titleLabel.font = .systemFont(ofSize: 28, weight: .black)
        titleLabel.textColor = UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        starsLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        starsLabel.textColor = UIColor(red: 0.6, green: 0.95, blue: 0.7, alpha: 1)
        starsLabel.textAlignment = .center
        starsLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(starsLabel)

        let back = UIButton(type: .system)
        back.setTitle("‹ Home", for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        back.setTitleColor(.white, for: .normal)
        back.translatesAutoresizingMaskIntoConstraints = false
        back.addTarget(self, action: #selector(goHome), for: .touchUpInside)
        view.addSubview(back)

        NSLayoutConstraint.activate([
            back.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            back.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 40),
            starsLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            starsLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4)
        ])
    }

    private func setupGrid() {
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: starsLabel.bottomAnchor, constant: 16),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        grid.axis = .vertical
        grid.spacing = 14
        grid.alignment = .fill
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.isLayoutMarginsRelativeArrangement = true
        grid.layoutMargins = UIEdgeInsets(top: 8, left: 20, bottom: 40, right: 20)
        scroll.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: scroll.topAnchor),
            grid.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            grid.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])
    }

    private func rebuildCards() {
        grid.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let store = ProgressStore.shared
        starsLabel.text = "★ \(store.totalStars) / \(levels.levels.count * 3)"

        // Pair levels two-per-row for a compact map.
        var row: UIStackView? = nil
        for level in levels.levels {
            if row == nil || row!.arrangedSubviews.count == 2 {
                let r = UIStackView()
                r.axis = .horizontal
                r.spacing = 14
                r.distribution = .fillEqually
                grid.addArrangedSubview(r)
                row = r
            }
            row?.addArrangedSubview(makeCard(for: level, unlocked: store.isUnlocked(level.index),
                                             stars: store.stars(for: level.index)))
        }
    }

    private func makeCard(for level: Level, unlocked: Bool, stars: Int) -> UIView {
        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.heightAnchor.constraint(equalToConstant: 110).isActive = true
        card.backgroundColor = unlocked
            ? UIColor(white: 1, alpha: 0.06)
            : UIColor(white: 0, alpha: 0.25)
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 1
        card.layer.borderColor = (unlocked
            ? UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 0.4)
            : UIColor.white.withAlphaComponent(0.1)).cgColor

        let num = UILabel()
        num.text = "\(level.index + 1)"
        num.font = .systemFont(ofSize: 30, weight: .black)
        num.textColor = unlocked ? .white : UIColor.white.withAlphaComponent(0.3)

        let name = UILabel()
        name.text = unlocked ? level.title : "Locked"
        name.font = .systemFont(ofSize: 15, weight: .bold)
        name.textColor = unlocked ? UIColor(red: 1.0, green: 0.85, blue: 0.5, alpha: 1) : UIColor.white.withAlphaComponent(0.35)

        let type = UILabel()
        type.text = unlocked ? level.subtitle : "🔒"
        type.font = .systemFont(ofSize: 11, weight: .medium)
        type.textColor = UIColor.white.withAlphaComponent(unlocked ? 0.6 : 0.3)
        type.numberOfLines = 1
        type.adjustsFontSizeToFitWidth = true

        let starView = UILabel()
        let filled = String(repeating: "★", count: stars)
        let empty = String(repeating: "☆", count: 3 - stars)
        starView.text = unlocked ? filled + empty : ""
        starView.font = .systemFont(ofSize: 15)
        starView.textColor = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)

        let stack = UIStackView(arrangedSubviews: [num, name, type, starView])
        stack.axis = .vertical
        stack.spacing = 2
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])

        if unlocked {
            card.tag = level.index
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapCard(_:)))
            card.addGestureRecognizer(tap)
        }
        return card
    }

    @objc private func tapCard(_ gesture: UITapGestureRecognizer) {
        guard let index = gesture.view?.tag else { return }
        AudioManager.shared.play("click")
        let game = GameViewController()
        game.startIndex = index
        game.modalPresentationStyle = .fullScreen
        game.modalTransitionStyle = .crossDissolve
        present(game, animated: true)
    }

    @objc private func goHome() {
        AudioManager.shared.play("click")
        OrientationManager.shared.lock(.portrait)
        dismiss(animated: true)
    }
}

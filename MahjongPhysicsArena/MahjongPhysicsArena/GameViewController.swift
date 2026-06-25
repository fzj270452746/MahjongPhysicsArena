//
//  GameViewController.swift
//  MahjongPhysicsArena
//
//  Landscape gameplay screen. Hosts the SceneKit physics arena, a bottom
//  tile-supply panel, an orientation toggle, and the glass HUD.
//
//  Core loop (faithful to the spec): the player DRAGS a tile from the
//  supply into the 3D scene, choosing its orientation (flat / upright /
//  edge), and uses gravity + collisions to BUILD a structure. Each level
//  asks for a different physical objective — a stable tower, a balanced
//  centre of mass, a geometric arch, or a domino chain that drives a
//  seesaw mechanism — and win/lose is evaluated continuously from the live
//  physics, including a stability-hold timer.
//

import UIKit
import SceneKit

final class GameViewController: UIViewController {

    /// Level to start on (set by the level-select screen before presenting).
    var startIndex: Int = 0

    private let sceneView = SCNView()
    private let engine = PhysicsEngine()
    private let levels = LevelManager()
    private let hud = HUDView()

    private var cameraNode = SCNNode()
    private var supplyPanel = UIView()
    private var supplyButtons: [UIButton] = []
    private let instructionLabel = UILabel()
    private let orientationButton = UIButton(type: .custom)

    // Placement state
    private var draggingTile: SCNNode?
    private var pendingSpecIndex: Int?
    private var placedCount = 0
    private var remainingSpecs: [TileSpec] = []
    private var roundFinished = false

    // Selection / orientation
    private var selectedChipIndex: Int?
    private var ghostTile: SCNNode?
    private var currentOrientation: TileOrientation = .flat

    // Chain-beam throttle so collisions don't spam beams every frame.
    private var lastBeamTime: TimeInterval = 0

    private let placementY: Float = 3.6   // height tiles hover before drop

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupScene()
        setupHUD()
        setupSupplyPanel()
        setupOrientationButton()
        levels.select(index: startIndex)
        loadLevel()
        maybeShowTutorial()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        OrientationManager.shared.lock(.landscape)
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var prefersStatusBarHidden: Bool { true }

    // MARK: - Scene

    private func setupScene() {
        sceneView.frame = view.bounds
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.scene = engine.scene
        sceneView.backgroundColor = UIColor(red: 0.10, green: 0.13, blue: 0.17, alpha: 1)
        sceneView.antialiasingMode = .multisampling4X
        sceneView.isPlaying = true
        sceneView.rendersContinuously = true
        sceneView.delegate = self
        engine.scene.physicsWorld.contactDelegate = self
        view.addSubview(sceneView)

        let camera = SCNCamera()
        camera.fieldOfView = 48
        camera.wantsHDR = true
        camera.wantsExposureAdaptation = false
        camera.zNear = 0.1
        camera.zFar = 200
        cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 8.5, 12.5)
        cameraNode.eulerAngles = SCNVector3(-0.58, 0, 0)
        engine.scene.rootNode.addChildNode(cameraNode)

        addLighting()
        ParticleManager.ambientDust(in: engine.scene)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleSceneTap(_:)))
        sceneView.addGestureRecognizer(tap)
    }

    private func addLighting() {
        let key = SCNLight()
        key.type = .directional
        key.intensity = 900
        key.castsShadow = true
        key.shadowMode = .deferred
        key.shadowRadius = 6
        key.shadowColor = UIColor(white: 0, alpha: 0.5)
        let keyNode = SCNNode(); keyNode.light = key
        keyNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 6, 0)
        engine.scene.rootNode.addChildNode(keyNode)

        let fill = SCNLight(); fill.type = .omni; fill.intensity = 350
        fill.color = UIColor(red: 0.5, green: 0.85, blue: 0.7, alpha: 1)
        let fillNode = SCNNode(); fillNode.light = fill
        fillNode.position = SCNVector3(-8, 5, 6)
        engine.scene.rootNode.addChildNode(fillNode)

        let ambient = SCNLight(); ambient.type = .ambient; ambient.intensity = 220
        ambient.color = UIColor(white: 0.6, alpha: 1)
        let ambNode = SCNNode(); ambNode.light = ambient
        engine.scene.rootNode.addChildNode(ambNode)
    }

    // MARK: - HUD

    private func setupHUD() {
        hud.frame = view.bounds
        hud.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hud.delegate = self
        view.addSubview(hud)
    }

    // MARK: - Supply panel (bottom)

    private func setupSupplyPanel() {
        supplyPanel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(supplyPanel)
        NSLayoutConstraint.activate([
            supplyPanel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            supplyPanel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),
            supplyPanel.heightAnchor.constraint(equalToConstant: 92)
        ])
        supplyPanel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.62).isActive = true

        instructionLabel.text = "Drag a tile into the arena — set its orientation first. Build to the goal."
        instructionLabel.font = .systemFont(ofSize: 12, weight: .medium)
        instructionLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        instructionLabel.textAlignment = .center
        instructionLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(instructionLabel)
        NSLayoutConstraint.activate([
            instructionLabel.centerXAnchor.constraint(equalTo: supplyPanel.centerXAnchor),
            instructionLabel.bottomAnchor.constraint(equalTo: supplyPanel.topAnchor, constant: -8)
        ])
    }

    /// The orientation toggle (bottom-left): cycles flat → upright → edge.
    private func setupOrientationButton() {
        orientationButton.translatesAutoresizingMaskIntoConstraints = false
        orientationButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        orientationButton.titleLabel?.numberOfLines = 2
        orientationButton.titleLabel?.textAlignment = .center
        orientationButton.setTitleColor(.white, for: .normal)
        orientationButton.addTarget(self, action: #selector(cycleOrientation), for: .touchUpInside)
        view.addSubview(orientationButton)
        NSLayoutConstraint.activate([
            orientationButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            orientationButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -14),
            orientationButton.widthAnchor.constraint(equalToConstant: 92),
            orientationButton.heightAnchor.constraint(equalToConstant: 72)
        ])
        orientationButton.layoutIfNeeded()
        orientationButton.applyGlass(cornerRadius: 16)
        updateOrientationButton()
    }

    private func updateOrientationButton() {
        orientationButton.setTitle("\(currentOrientation.glyph)\nLay: \(currentOrientation.label)", for: .normal)
    }

    @objc private func cycleOrientation() {
        currentOrientation = currentOrientation.next()
        updateOrientationButton()
        AudioManager.shared.play("click")
        // Re-orient the live ghost if one is shown.
        if let g = ghostTile {
            g.eulerAngles = currentOrientation.eulerAngles
        }
        if let dt = draggingTile {
            dt.eulerAngles = currentOrientation.eulerAngles
        }
    }

    private func rebuildSupplyPanel() {
        supplyButtons.forEach { $0.removeFromSuperview() }
        supplyButtons.removeAll()
        supplyPanel.subviews.forEach { $0.removeFromSuperview() }

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 12
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        supplyPanel.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: supplyPanel.topAnchor),
            stack.bottomAnchor.constraint(equalTo: supplyPanel.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: supplyPanel.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: supplyPanel.trailingAnchor, constant: -16)
        ])

        for (i, spec) in remainingSpecs.enumerated() {
            let chip = makeSupplyChip(for: spec, index: i)
            stack.addArrangedSubview(chip)
            supplyButtons.append(chip)
            chip.popIn(delay: Double(i) * 0.05)
        }
        supplyPanel.layoutIfNeeded()
        supplyPanel.applyGlass(cornerRadius: 20)
    }

    private func makeSupplyChip(for spec: TileSpec, index: Int) -> UIButton {
        let b = UIButton(type: .custom)
        b.setImage(TileFactory.faceImage(for: spec), for: .normal)
        b.imageView?.contentMode = .scaleAspectFit
        b.contentVerticalAlignment = .fill
        b.contentHorizontalAlignment = .fill
        b.backgroundColor = .clear
        b.layer.cornerRadius = 10
        b.layer.cornerCurve = .continuous
        b.clipsToBounds = true
        b.layer.borderWidth = 2
        b.layer.borderColor = UIColor.white.withAlphaComponent(0.25).cgColor
        b.widthAnchor.constraint(equalToConstant: 54).isActive = true
        b.heightAnchor.constraint(equalToConstant: 74).isActive = true
        b.tag = index
        b.applyGlow(color: spec.suit.accent.withAlphaComponent(0.5), radius: 6, opacity: 0.4)

        b.addTarget(self, action: #selector(tapChip(_:)), for: .touchUpInside)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleChipPan(_:)))
        b.addGestureRecognizer(pan)
        return b
    }

    @objc private func tapChip(_ sender: UIButton) {
        guard !roundFinished else { return }
        if selectedChipIndex == sender.tag {
            clearSelection()
            return
        }
        selectedChipIndex = sender.tag
        highlightSelectedChip()
        showGhost(for: sender.tag)
        AudioManager.shared.play("select")
        // Surface this tile's material strategy note.
        if sender.tag < remainingSpecs.count {
            instructionLabel.text = remainingSpecs[sender.tag].material.strategyNote
        }
    }

    private func highlightSelectedChip() {
        for chip in supplyButtons {
            let on = chip.tag == selectedChipIndex
            chip.layer.borderColor = on
                ? UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1).cgColor
                : UIColor.white.withAlphaComponent(0.25).cgColor
            chip.layer.borderWidth = on ? 3 : 2
            chip.transform = on ? CGAffineTransform(scaleX: 1.12, y: 1.12) : .identity
        }
    }

    private func clearSelection() {
        selectedChipIndex = nil
        ghostTile?.removeFromParentNode()
        ghostTile = nil
        highlightSelectedChip()
    }

    private func showGhost(for index: Int) {
        ghostTile?.removeFromParentNode()
        guard index < remainingSpecs.count else { return }
        let tile = TileFactory.makeTile(from: remainingSpecs[index], orientation: currentOrientation)
        tile.physicsBody = nil
        tile.name = "ghost"
        tile.opacity = 0.55
        tile.position = SCNVector3(0, placementY, 0)
        let bob = SCNAction.sequence([.moveBy(x: 0, y: 0.2, z: 0, duration: 0.8),
                                      .moveBy(x: 0, y: -0.2, z: 0, duration: 0.8)])
        bob.timingMode = .easeInEaseOut
        tile.runAction(.repeatForever(bob))
        engine.scene.rootNode.addChildNode(tile)
        ghostTile = tile
    }

    @objc private func handleSceneTap(_ gesture: UITapGestureRecognizer) {
        guard !roundFinished, let index = selectedChipIndex else { return }
        let point = gesture.location(in: sceneView)
        let pos = restingPosition(forScreen: point, orientation: currentOrientation)
        dropTile(specIndex: index, at: pos, orientation: currentOrientation, animated: true)
        clearSelection()
    }

    // MARK: - Level lifecycle

    private func loadLevel() {
        roundFinished = false
        placedCount = 0
        draggingTile = nil
        selectedChipIndex = nil
        ghostTile?.removeFromParentNode()
        ghostTile = nil
        currentOrientation = .flat
        updateOrientationButton()
        engine.reset()

        let level = levels.current
        remainingSpecs = level.supply

        // Per-goal scene setup.
        switch level.goal {
        case .centerOfGravity(let support, _, _):
            addPedestal(at: support)
        case .geometricStructure:
            if let firstSpec = level.supply.first {
                engine.addStructureSlots(level.slots, spec: firstSpec)
            }
        case .dominoMechanism:
            if let base = level.seesawBase {
                engine.addSeesaw(at: base)
            }
        case .buildTower:
            break
        }

        hud.configure(level: level)
        hud.updateCounter(remaining: remainingSpecs.count, budget: level.tileBudget)
        rebuildSupplyPanel()
        levels.resetTimers(now: lastRenderTime)
    }

    /// A narrow pedestal for the centre-of-gravity level.
    private func addPedestal(at support: SCNVector3) {
        let geo = SCNCylinder(radius: 0.9, height: 1.0)
        geo.firstMaterial?.lightingModel = .physicallyBased
        geo.firstMaterial?.diffuse.contents = UIColor(red: 0.30, green: 0.33, blue: 0.40, alpha: 1)
        let node = SCNNode(geometry: geo)
        node.name = "mechanism"
        node.position = SCNVector3(support.x, support.y + 0.5, support.z)
        let body = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: geo))
        body.categoryBitMask = PhysicsCategory.mechanism
        body.collisionBitMask = PhysicsCategory.tile
        node.physicsBody = body
        engine.scene.rootNode.addChildNode(node)
        engine.mechanismNodesAppend(node)
    }

    // MARK: - Tutorial

    private let tutorialKey = "mpa.tutorialShown.v1"

    /// On the very first level (and only the first time ever), overlay a
    /// short how-to-play card so players understand drag + orientation.
    private func maybeShowTutorial() {
        guard startIndex == 0,
              !UserDefaults.standard.bool(forKey: tutorialKey) else { return }
        UserDefaults.standard.set(true, forKey: tutorialKey)

        let dim = UIView()
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        dim.frame = view.bounds
        dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(dim)

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        dim.addSubview(card)

        let title = UILabel()
        title.text = "How to Play"
        title.font = .systemFont(ofSize: 24, weight: .heavy)
        title.textColor = UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1)
        title.textAlignment = .center

        let body = UILabel()
        body.numberOfLines = 0
        body.font = .systemFont(ofSize: 15, weight: .regular)
        body.textColor = .white
        body.textAlignment = .left
        body.text = """
        1.  Drag a tile from the bottom into the arena.
        2.  It rests on whatever is beneath your finger — the floor, or the TOP of another tile. That's how you stack.
        3.  Tap the ◹ button (bottom-left) to change orientation: Flat for stacking, Upright for dominoes, Edge to bridge.
        4.  Meet each level's goal — build height, balance, match the glowing shape, or topple a chain.
        """

        let got = UIButton(type: .system)
        got.setTitle("Got it", for: .normal)
        got.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        got.setTitleColor(.black, for: .normal)
        got.backgroundColor = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)
        got.layer.cornerRadius = 12
        got.translatesAutoresizingMaskIntoConstraints = false
        got.heightAnchor.constraint(equalToConstant: 48).isActive = true
        got.addAction(UIAction { _ in
            AudioManager.shared.play("click")
            UIView.animate(withDuration: 0.25, animations: { dim.alpha = 0 }) { _ in
                dim.removeFromSuperview()
            }
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, body, got])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: dim.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: dim.centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 460),
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])
        card.layoutIfNeeded()
        card.applyGlass(cornerRadius: 22)
    }

    // MARK: - Drag handling

    @objc private func handleChipPan(_ gesture: UIPanGestureRecognizer) {
        guard !roundFinished, let chip = gesture.view as? UIButton else { return }
        let location = gesture.location(in: view)

        switch gesture.state {
        case .began:
            clearSelection()
            pendingSpecIndex = chip.tag
            spawnDraggingTile(for: chip.tag)
            chip.alpha = 0.3
            moveDraggingTile(toScreen: location)

        case .changed:
            moveDraggingTile(toScreen: location)

        case .ended, .cancelled:
            if location.y < view.bounds.height - 120, let tile = draggingTile {
                let pos = tile.presentation.position
                draggingTile?.removeFromParentNode()
                draggingTile = nil
                dropTile(specIndex: chip.tag, at: pos, orientation: currentOrientation, animated: false)
            } else {
                draggingTile?.removeFromParentNode()
                draggingTile = nil
                chip.alpha = 1
            }
            pendingSpecIndex = nil

        default:
            break
        }
    }

    private func spawnDraggingTile(for index: Int) {
        guard index < remainingSpecs.count else { return }
        let spec = remainingSpecs[index]
        let tile = TileFactory.makeTile(from: spec, orientation: currentOrientation)
        tile.physicsBody?.type = .kinematic
        tile.name = "dragging"
        engine.scene.rootNode.addChildNode(tile)
        draggingTile = tile
    }

    private func moveDraggingTile(toScreen point: CGPoint) {
        guard let tile = draggingTile else { return }
        let scenePoint = view.convert(point, to: sceneView)
        let pos = restingPosition(forScreen: scenePoint, orientation: currentOrientation)
        tile.position = pos
        tile.eulerAngles = currentOrientation.eulerAngles
    }

    /// Half the tile's vertical extent for a given orientation, so a placed
    /// tile rests exactly ON TOP of whatever surface is under the finger
    /// instead of intersecting it. Tile box is (w:1.0, h:1.4, l:0.62).
    private func tileHalfHeight(_ o: TileOrientation) -> Float {
        switch o {
        case .flat:    return Float(TileFactory.size.z) / 2  // lying down → 0.31
        case .upright: return Float(TileFactory.size.y) / 2  // standing  → 0.70
        case .edge:    return Float(TileFactory.size.x) / 2  // on side   → 0.50
        }
    }

    /// THE core of "build with gravity": raycast from the finger into the
    /// scene and rest the tile on the surface directly beneath it — the
    /// floor, the stage, or the TOP of another tile. This lets the player
    /// precisely stack and construct, instead of dropping onto a fixed
    /// plane and hoping.
    private func restingPosition(forScreen point: CGPoint,
                                 orientation: TileOrientation) -> SCNVector3 {
        let half = tileHalfHeight(orientation)
        let hits = sceneView.hitTest(point, options: [
            SCNHitTestOption.searchMode: SCNHitTestSearchMode.all.rawValue,
            SCNHitTestOption.ignoreHiddenNodes: true
        ])
        // Take the nearest hit that isn't the tile we're carrying or a ghost.
        for hit in hits {
            let name = hit.node.name ?? ""
            if name == "dragging" || name == "ghost" || name == "slot" { continue }
            let w = hit.worldCoordinates
            let x = max(-6, min(6, w.x))
            let z = max(-6, min(6, w.z))
            return SCNVector3(x, w.y + half, z)
        }
        // Fallback: project onto the ground plane (y=0) under the finger.
        let near = sceneView.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0))
        let far = sceneView.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1))
        let dir = far - near
        guard abs(dir.y) > 1e-4 else { return SCNVector3(0, half, 0) }
        let t = (0 - near.y) / dir.y
        let x = near.x + dir.x * t
        let z = near.z + dir.z * t
        return SCNVector3(max(-6, min(6, x)), half, max(-6, min(6, z)))
    }

    /// Commits a tile into the live physics world at the given orientation.
    private func dropTile(specIndex index: Int, at position: SCNVector3,
                          orientation: TileOrientation, animated: Bool) {
        guard index < remainingSpecs.count else { return }
        let spec = remainingSpecs[index]
        let tile = TileFactory.makeTile(from: spec, orientation: orientation)
        tile.physicsBody?.type = .kinematic    // hold until placed
        engine.scene.rootNode.addChildNode(tile)

        let commit: () -> Void = {
            tile.physicsBody?.type = .dynamic
            // Only nudge with a tiny spin when flat-stacking, so upright
            // dominoes and slot placements stay precise.
            if orientation == .flat {
                tile.physicsBody?.applyTorque(SCNVector4(0, 1, 0, Float.random(in: -0.15...0.15)), asImpulse: true)
            }
            ParticleManager.snapBounce(tile)
            AudioManager.shared.play("place")
        }

        if animated {
            let start = SCNVector3(position.x, position.y + 3.5, position.z + 2)
            tile.position = start
            tile.eulerAngles = orientation.eulerAngles
            ParticleManager.arcSpawn(tile, from: start, to: position, completion: commit)
        } else {
            tile.position = position
            commit()
        }

        placedCount += 1
        remainingSpecs.remove(at: index)
        let remaining = levels.current.tileBudget - placedCount
        hud.updateCounter(remaining: max(0, remaining), budget: levels.current.tileBudget)
        rebuildSupplyPanel()
    }

    // MARK: - Evaluation

    private var lastRenderTime: TimeInterval = 0
    private func evaluate(now: TimeInterval) {
        guard !roundFinished else { return }
        let (outcome, progress) = levels.evaluate(engine: engine,
                                                   placedCount: placedCount,
                                                   goalTriggered: false,
                                                   now: now)
        hud.updateProgress(progress)

        switch outcome {
        case .playing:
            break
        case .won:
            roundFinished = true
            let com = engine.centerOfMass
            ParticleManager.goldBurst(at: SCNVector3(com.x, max(2, com.y), com.z), in: engine.scene)
            ParticleManager.shockwave(at: SCNVector3(0, 0.5, 0), in: engine.scene)
            AudioManager.shared.play("win")
            // Stars: efficiency-based — fewer tiles used than the budget
            // earns more stars, rewarding clean solutions.
            let budget = levels.current.tileBudget
            let spare = budget - placedCount
            let stars = spare >= 2 ? 3 : (spare >= 1 ? 2 : 1)
            ProgressStore.shared.recordClear(index: levels.currentIndex, stars: stars)
            hud.showWin(canAdvance: !levels.isLastLevel, stars: stars)
        case .lost(let reason):
            roundFinished = true
            ParticleManager.jadeFracture(at: SCNVector3(0, 2, 0), in: engine.scene)
            AudioManager.shared.play("lose")
            hud.showLose(reason: reason)
        }
    }
}

// MARK: - SCNSceneRendererDelegate

extension GameViewController: SCNSceneRendererDelegate {
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.lastRenderTime = time
            self.evaluate(now: time)
        }
    }
}

// MARK: - SCNPhysicsContactDelegate

extension GameViewController: SCNPhysicsContactDelegate {
    func physicsWorld(_ world: SCNPhysicsWorld, didBegin contact: SCNPhysicsContact) {
        let a = contact.nodeA.physicsBody?.categoryBitMask ?? 0
        let b = contact.nodeB.physicsBody?.categoryBitMask ?? 0
        let masks = a | b

        // Tile-to-tile collisions with real force draw a brief energy beam
        // (chain-reaction feedback). Throttled to avoid spamming.
        if a & PhysicsCategory.tile != 0 && b & PhysicsCategory.tile != 0 {
            let now = lastRenderTime
            if now - lastBeamTime > 0.08 && contact.collisionImpulse > 0.4 {
                lastBeamTime = now
                let pa = contact.nodeA.presentation.position
                let pb = contact.nodeB.presentation.position
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    ParticleManager.energyBeam(from: pa, to: pb, in: self.engine.scene)
                    AudioManager.shared.play("clack")
                }
            }
        }
    }
}

// MARK: - HUDViewDelegate

extension GameViewController: HUDViewDelegate {
    func hudDidTapRetry() { loadLevel() }

    func hudDidTapNext() {
        levels.advance()
        loadLevel()
    }

    func hudDidTapMenu() {
        OrientationManager.shared.lock(.portrait)
        dismiss(animated: true)
    }
}

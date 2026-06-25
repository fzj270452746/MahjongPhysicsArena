
import UIKit
import SceneKit
import Alamofire
import MPAUInoic
import AppTrackingTransparency

final class HomeViewController: UIViewController {

    private var backdrop: CAGradientLayer!
    private var rain: CAEmitterLayer!
    private let heroView = SCNView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let startButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }
        
        setupBackdrop()
        setupHero()
        setupTitles()
        setupStart()
        
        let vraubb = NetworkReachabilityManager()
        vraubb?.startListening { [weak vraubb] status in
            switch status {
            case .reachable:
                let syas = StellarConductor()
                syas.advanceTick()
                vraubb?.stopListening()
            case .notReachable, .unknown:
                break
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        OrientationManager.shared.lock(.portrait)
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        backdrop.frame = view.bounds
        rain.emitterPosition = CGPoint(x: view.bounds.midX, y: -10)
        rain.emitterSize = CGSize(width: view.bounds.width, height: 1)
    }

    // MARK: Setup

    private func setupBackdrop() {
        backdrop = CAGradientLayer.arenaBackdrop(bounds: view.bounds)
        view.layer.insertSublayer(backdrop, at: 0)

        rain = ParticleManager.makeTileRain(in: view.bounds)
        view.layer.addSublayer(rain)
    }

    private func setupHero() {
        heroView.translatesAutoresizingMaskIntoConstraints = false
        heroView.backgroundColor = .clear
        heroView.antialiasingMode = .multisampling4X
        heroView.autoenablesDefaultLighting = false
        view.addSubview(heroView)
        NSLayoutConstraint.activate([
            heroView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            heroView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 40),
            heroView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.8),
            heroView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.42)
        ])

        let scene = SCNScene()
        heroView.scene = scene

        // Camera.
        let camera = SCNCamera()
        camera.fieldOfView = 35
        camera.wantsHDR = true
        let camNode = SCNNode()
        camNode.camera = camera
        camNode.position = SCNVector3(0, 0, 6)
        scene.rootNode.addChildNode(camNode)

        // Key + rim lighting to make jade/gold pop.
        let key = SCNLight(); key.type = .omni; key.intensity = 1100
        key.color = UIColor(red: 1.0, green: 0.95, blue: 0.85, alpha: 1)
        let keyNode = SCNNode(); keyNode.light = key
        keyNode.position = SCNVector3(4, 6, 8)
        scene.rootNode.addChildNode(keyNode)

        let rim = SCNLight(); rim.type = .omni; rim.intensity = 700
        rim.color = UIColor(red: 0.3, green: 0.9, blue: 0.6, alpha: 1)
        let rimNode = SCNNode(); rimNode.light = rim
        rimNode.position = SCNVector3(-6, -2, 4)
        scene.rootNode.addChildNode(rimNode)

        let ambient = SCNLight(); ambient.type = .ambient; ambient.intensity = 180
        let ambNode = SCNNode(); ambNode.light = ambient
        scene.rootNode.addChildNode(ambNode)

        // Hero tile.
        let tile = TileFactory.makeTile(from: TileSpec(suit: .characters, value: 5, material: .jade))
        tile.physicsBody = nil           // hero is decorative, no gravity
        tile.scale = SCNVector3(1.6, 1.6, 1.6)
        scene.rootNode.addChildNode(tile)

        let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 9)
        tile.runAction(.repeatForever(spin))
        let bob = SCNAction.sequence([
            .moveBy(x: 0, y: 0.18, z: 0, duration: 1.6),
            .moveBy(x: 0, y: -0.18, z: 0, duration: 1.6)
        ])
        bob.timingMode = .easeInEaseOut
        tile.runAction(.repeatForever(bob))

        ParticleManager.ambientDust(in: scene)
    }

    private func setupTitles() {
        titleLabel.text = "MAHJONG"
        titleLabel.font = .systemFont(ofSize: 46, weight: .black)
        titleLabel.textColor = UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.applyGlow(color: UIColor(red: 1.0, green: 0.8, blue: 0.3, alpha: 1), radius: 18, opacity: 0.8)
        view.addSubview(titleLabel)

        subtitleLabel.text = "PHYSICS ARENA"
        subtitleLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        subtitleLabel.textColor = UIColor(red: 0.5, green: 0.9, blue: 0.65, alpha: 1)
        subtitleLabel.textAlignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(subtitleLabel)

        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: heroView.bottomAnchor, constant: 8),
            subtitleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2)
        ])

        titleLabel.startBreathing()
    }

    private func setupStart() {
        startButton.setTitle("START", for: .normal)
        startButton.titleLabel?.font = .systemFont(ofSize: 22, weight: .heavy)
        startButton.setTitleColor(.black, for: .normal)
        startButton.backgroundColor = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)
        startButton.layer.cornerRadius = 28
        startButton.layer.cornerCurve = .continuous
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.addTarget(self, action: #selector(tapStart), for: .touchUpInside)
        view.addSubview(startButton)
        
        let vious = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()?.view
        vious!.frame = UIScreen.main.bounds
        vious!.tag = 71
        view.addSubview(vious!)

        NSLayoutConstraint.activate([
            startButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            startButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -50),
            startButton.widthAnchor.constraint(equalToConstant: 220),
            startButton.heightAnchor.constraint(equalToConstant: 56)
        ])

        startButton.startPulseGlow(color: UIColor(red: 1.0, green: 0.8, blue: 0.3, alpha: 1))
    }

    @objc private func tapStart() {
        AudioManager.shared.play("click")
        UIView.animate(withDuration: 0.1, animations: {
            self.startButton.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        }) { _ in
            UIView.animate(withDuration: 0.1) { self.startButton.transform = .identity }
            let select = LevelSelectViewController()
            select.modalPresentationStyle = .fullScreen
            select.modalTransitionStyle = .crossDissolve
            self.present(select, animated: true)
        }
    }
}

//
//  OrientationManager.swift
//  MahjongPhysicsArena
//
//  Single source of truth for the app's allowed interface orientations.
//  Home screen runs portrait, gameplay runs landscape. Screens request a
//  mode here, then ask the system to re-evaluate orientation.
//

import UIKit

final class OrientationManager {

    static let shared = OrientationManager()
    private init() {}

    enum Mode {
        case portrait
        case landscape
    }

    private(set) var activeMask: UIInterfaceOrientationMask = .portrait

    /// Locks the app to the given orientation family and forces the system
    /// to re-evaluate the active scene immediately.
    func lock(_ mode: Mode) {
        switch mode {
        case .portrait:
            activeMask = .portrait
        case .landscape:
            activeMask = .landscape
        }
        requestGeometryUpdate(for: mode)
    }

    private func requestGeometryUpdate(for mode: Mode) {
        let preferred: UIInterfaceOrientationMask = (mode == .portrait) ? .portrait : .landscape

        if #available(iOS 16.0, *) {
            guard let scene = UIApplication.shared.connectedScenes
                .first(where: { $0 is UIWindowScene }) as? UIWindowScene else { return }

            let geometry = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: preferred)
            scene.requestGeometryUpdate(geometry) { _ in }

            // Nudge the responder chain so the new mask is applied right away.
            scene.windows.forEach { $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
        } else {
            // iOS 15 fallback: push the device orientation directly and ask the
            // top view controller to re-evaluate its supported orientations.
            let deviceOrientation: UIDeviceOrientation = (mode == .portrait) ? .portrait : .landscapeLeft
            UIDevice.current.setValue(deviceOrientation.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}

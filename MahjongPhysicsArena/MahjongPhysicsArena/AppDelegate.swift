
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    /// Drives per-scene orientation locking. The home screen is portrait,
    /// the gameplay scene is landscape. `OrientationManager` is the single
    /// source of truth that `supportedInterfaceOrientationsFor` reads.
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        return true
    }

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        // Return a superset of both the portrait home and the landscape
        // game. Each view controller narrows this via its own
        // `supportedInterfaceOrientations`, and OrientationManager forces
        // the actual rotation. Returning the per-screen mask here would
        // crash on presentation when the incoming VC's only allowed
        // orientation isn't yet in the app-level mask
        // ("no common orientation").
        return .allButUpsideDown
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration",
                                    sessionRole: connectingSceneSession.role)
    }
}

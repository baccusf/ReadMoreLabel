import SwiftUI
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = (scene as? UIWindowScene) else {
            return
        }

        window = UIWindow(windowScene: windowScene)

        // Set main ViewController as root with navigation controller
        let mainViewController = ViewController()
        let navigationController = UINavigationController(rootViewController: mainViewController)

        let args = ProcessInfo.processInfo.arguments
        if args.contains("--swiftui-example") {
            let hostingController = UIHostingController(rootView: SwiftUIExampleView())
            navigationController.pushViewController(hostingController, animated: false)
        } else if args.contains("--table-example") {
            navigationController.pushViewController(TableViewController(), animated: false)
        }

        window?.rootViewController = navigationController
        window?.makeKeyAndVisible()
    }

    func sceneDidDisconnect(_ scene: UIScene) { }

    func sceneDidBecomeActive(_ scene: UIScene) { }

    func sceneWillResignActive(_ scene: UIScene) { }

    func sceneWillEnterForeground(_ scene: UIScene) { }

    func sceneDidEnterBackground(_ scene: UIScene) { }
}

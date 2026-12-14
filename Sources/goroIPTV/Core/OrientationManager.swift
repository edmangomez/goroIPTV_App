import UIKit

@MainActor
final class OrientationManager {
    static let shared = OrientationManager()

    var orientationLock: UIInterfaceOrientationMask = UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown

    private init() {}

    func lockLandscape() {
        apply(mask: .landscapeRight, geometryMask: .landscapeRight)
    }

    func lockPortrait() {
        apply(mask: .portrait, geometryMask: .portrait)
    }

    func allowAllPlayerOrientations() {
        orientationLock = UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
        notifyRootControllers()
    }

    func resetAfterPlayer() {
        if UIDevice.current.userInterfaceIdiom == .phone {
            apply(mask: .portrait, geometryMask: .portrait)
            // Keep portrait during dismissal transition, then allow standard orientations.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                self.orientationLock = .allButUpsideDown
                self.notifyRootControllers()
            }
        } else {
            allowAllPlayerOrientations()
        }
    }

    private func apply(mask: UIInterfaceOrientationMask, geometryMask: UIInterfaceOrientationMask) {
        orientationLock = mask
        notifyRootControllers()

        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: geometryMask)) { _ in }
        }
    }

    private func notifyRootControllers() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
        }
    }
}

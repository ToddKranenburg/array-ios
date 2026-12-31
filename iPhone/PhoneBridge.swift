import UIKit
import WatchConnectivity

final class PhoneDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PhoneBridge.shared.start()
        return true
    }
}

final class PhoneBridge: NSObject, WCSessionDelegate {
    static let shared = PhoneBridge()
    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        guard let command = message["command"] as? String,
              let rawID = message["requestID"] as? String,
              let id = UUID(uuidString: rawID) else {
            replyHandler(["error": "Invalid capture request. Nothing was saved."]); return
        }
        do {
            let receipt = try GatherStore.shared.capture(command: command, requestID: id)
            replyHandler(["confirmation": receipt.confirmation])
        } catch { replyHandler(["error": error.localizedDescription]) }
    }
}

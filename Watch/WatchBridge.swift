import Foundation
import WatchConnectivity

struct WatchCaptureError: Error, LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private final class ReplyGate {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<String, Error>?
    init(_ continuation: CheckedContinuation<String, Error>) { self.continuation = continuation }
    func finish(_ result: Result<String, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }
}

final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()
    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func capture(command: String, requestID: UUID) async throws -> String {
        start()
        for _ in 0..<40 {
            if WCSession.default.activationState == .activated { break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        guard WCSession.default.activationState == .activated else {
            throw WatchCaptureError(message: "Couldn’t connect to your iPhone. Nothing was sent. Open array on both devices and try again.")
        }
        // Do not gate on isReachable: an active Watch request may wake the phone.
        return try await withCheckedThrowingContinuation { continuation in
            let gate = ReplyGate(continuation)
            WCSession.default.sendMessage(["command": command, "requestID": requestID.uuidString], replyHandler: { reply in
                if let confirmation = reply["confirmation"] as? String {
                    gate.finish(.success(confirmation))
                } else {
                    gate.finish(.failure(WatchCaptureError(message: reply["error"] as? String ?? "Couldn’t confirm the save. Check your iPhone before adding it again.")))
                }
            }, errorHandler: { _ in
                gate.finish(.failure(WatchCaptureError(message: "Couldn’t confirm the save with your iPhone. Check the list before repeating a Siri request. In the Watch app, Retry safely reuses this request.")))
            })
            DispatchQueue.global().asyncAfter(deadline: .now() + 15) {
                gate.finish(.failure(WatchCaptureError(message: "Your iPhone didn’t confirm in time. It may have saved the thought. Check the list, or use Retry in the Watch app.")))
            }
        }
    }
}

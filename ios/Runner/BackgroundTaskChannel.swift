import Flutter
import UIKit

@MainActor
final class BackgroundTaskChannel {
    private let channel: FlutterMethodChannel
    private var activeTasks: [Int: UIBackgroundTaskIdentifier] = [:]

    init(binaryMessenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(
            name: "twake.mail/background_task",
            binaryMessenger: binaryMessenger
        )
        // Flutter's default task queue and UIKit's expiration handler both run on the main thread.
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else {
                result(FlutterMethodNotImplemented)
                return
            }
            self.handle(call, result: result)
        }
    }

    private func handle(_ call: FlutterMethodCall, result: FlutterResult) {
        let arguments = call.arguments as? [String: Any]
        switch call.method {
        case "begin":
            guard let name = arguments?["name"] as? String else {
                result(FlutterError(code: "invalid_arguments", message: "Expected a task name", details: nil))
                return
            }
            result(begin(name: name))
        case "end":
            guard let id = arguments?["id"] as? Int else {
                result(FlutterError(code: "invalid_arguments", message: "Expected a task id", details: nil))
                return
            }
            end(id: id)
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func begin(name: String) -> Int? {
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask(withName: name) { [self] in
            guard task != .invalid else { return }
            let id = Int(task.rawValue)
            guard activeTasks[id] != nil else { return }
            channel.invokeMethod("expired", arguments: id)
            end(id: id)
        }
        guard task != .invalid else { return nil }

        let id = Int(task.rawValue)
        activeTasks[id] = task
        return id
    }

    private func end(id: Int) {
        guard let task = activeTasks.removeValue(forKey: id) else { return }
        UIApplication.shared.endBackgroundTask(task)
    }
}

import Flutter
import XCTest

@testable import Runner

@MainActor
final class BackgroundTaskChannelTests: XCTestCase {
    private let messenger = FakeBinaryMessenger()
    private var channel: BackgroundTaskChannel!

    override func setUp() async throws {
        channel = BackgroundTaskChannel(binaryMessenger: messenger)
    }

    func testBeginReturnsATaskIdAndEndAcceptsIt() throws {
        let id = try XCTUnwrap(try messenger.call("begin", ["name": "Drive upload"]) as? Int)

        XCTAssertNotEqual(id, UIBackgroundTaskIdentifier.invalid.rawValue)
        XCTAssertNil(try messenger.call("end", ["id": id]))
        XCTAssertNil(try messenger.call("end", ["id": id]))
    }

    func testMissingArgumentsAreRefused() {
        for method in ["begin", "end"] {
            XCTAssertThrowsError(try messenger.call(method, nil)) { error in
                XCTAssertEqual((error as? ChannelError)?.code, "invalid_arguments")
            }
        }
    }

    func testAnUnknownMethodIsNotImplemented() {
        XCTAssertThrowsError(try messenger.call("other", nil)) { error in
            XCTAssertEqual((error as? ChannelError)?.code, "not_implemented")
        }
    }
}

private struct ChannelError: Error { let code: String }

private final class FakeBinaryMessenger: NSObject, FlutterBinaryMessenger {
    private let codec = FlutterStandardMethodCodec.sharedInstance()
    private var handler: FlutterBinaryMessageHandler?

    func call(_ method: String, _ arguments: Any?) throws -> Any? {
        var reply: Data?
        handler?(codec.encode(FlutterMethodCall(methodName: method, arguments: arguments))) { reply = $0 }
        guard let reply else { throw ChannelError(code: "not_implemented") }
        let value = codec.decodeEnvelope(reply)
        if let error = value as? FlutterError { throw ChannelError(code: error.code) }
        return value
    }

    func send(onChannel channel: String, message: Data?) {}
    func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?) {}
    func setMessageHandlerOnChannel(
        _ channel: String,
        binaryMessageHandler handler: FlutterBinaryMessageHandler?
    ) -> FlutterBinaryMessengerConnection {
        self.handler = handler
        return 1
    }
    func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

import XCTest
@testable import MLXCore

/// The chat picker's "In Memory" section: which models it offers to unload,
/// in what order, and what each row says.
final class ChatModelPillUnloadTests: XCTestCase {

    private func info(_ id: String, caps: [String] = ["chat"], loaded: Bool = true,
                      bytes: UInt64 = 0, peer: String? = nil) -> ModelInfo {
        var entry: [String: Any] = ["id": id, "capabilities": caps, "loaded": loaded,
                                    "bytes_resident": bytes]
        if let peer { entry["lan_peer"] = peer }
        return APIClient.parseModelInfo(entry)
    }

    func testChatModelComesFirstThenByName() {
        let rows = ChatModelPill.unloadTargets(
            resident: [info("z/video", caps: ["video"]), info("b/chat"), info("a/embed", caps: ["embeddings"])],
            chatModelName: "b/chat")
        XCTAssertEqual(rows.map(\.name), ["b/chat", "a/embed", "z/video"])
    }

    func testWithoutAChatModelTheOrderIsByName() {
        let rows = ChatModelPill.unloadTargets(resident: [info("b/x"), info("a/y")], chatModelName: nil)
        XCTAssertEqual(rows.map(\.name), ["a/y", "b/x"])
    }

    @MainActor
    func testOnlyModelsHeldOnThisMacAreOffered() {
        let mgr = ServerManager()
        mgr.allModels = [info("local/chat"), info("big@studio", peer: "studio"),
                         info("local/idle", loaded: false)]
        let rows = ChatModelPill.unloadTargets(resident: mgr.residentModels,
                                               chatModelName: mgr.residentChatModel?.name)
        XCTAssertEqual(rows.map(\.name), ["local/chat"],
                       "a LAN peer's model or an unloaded stub has nothing to free here")
    }

    func testTitleNamesTheMemoryItFrees() {
        let withSize = ChatModelPill.unloadTitle(info("org/model", bytes: 4_000_000_000))
        XCTAssertTrue(withSize.hasPrefix(ModelDisplayName.pretty("org/model")))
        XCTAssertTrue(withSize.contains(" · "), withSize)
        XCTAssertEqual(ChatModelPill.unloadTitle(info("org/model")), ModelDisplayName.pretty("org/model"))
    }
}

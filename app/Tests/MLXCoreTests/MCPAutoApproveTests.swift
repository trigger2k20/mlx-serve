import XCTest
@testable import MLXCore

/// `"autoApprove": true` on an mcp.json entry skips the tool-approval dialog
/// for that server's tools, and servers start side by side.
final class MCPAutoApproveTests: XCTestCase {

    private func config(_ json: String) throws -> MCPConfig {
        try JSONDecoder().decode(MCPConfig.self, from: Data(json.utf8))
    }

    func testTheFlagRoundTripsThroughMcpJson() throws {
        let cfg = try config(#"{"mcpServers":{"clock":{"command":"/x","autoApprove":true}}}"#)
        XCTAssertEqual(cfg.mcpServers["clock"]?.autoApprove, true)
        let again = try JSONDecoder().decode(MCPConfig.self, from: JSONEncoder().encode(cfg))
        XCTAssertEqual(again.mcpServers["clock"]?.autoApprove, true)
        XCTAssertNil(again.mcpServers["clock"]?.extra["autoApprove"], "modelled, not carried as an unknown key")
    }

    func testOnlyTheMarkedServersToolsSkipTheDialog() throws {
        let cfg = try config(#"""
        {"mcpServers":{
          "time-date":{"command":"/py","autoApprove":true},
          "shell":{"command":"npx"},
          "off":{"command":"/x","autoApprove":true,"disabled":true}}}
        """#)
        XCTAssertTrue(cfg.autoApproves(toolName: "time-date__time/date/current"))
        XCTAssertFalse(cfg.autoApproves(toolName: "shell__run"))
        XCTAssertFalse(cfg.autoApproves(toolName: "off__anything"), "a disabled server approves nothing")
        XCTAssertFalse(cfg.autoApproves(toolName: "writeFile"), "built-in tools are never matched")
        XCTAssertFalse(cfg.autoApproves(toolName: "time-date-evil__x"), "the prefix needs the separator")
    }

    func testTheLongestServerIdWins() throws {
        let cfg = try config(#"""
        {"mcpServers":{"a":{"command":"/x","autoApprove":true},"a__b":{"command":"/y"}}}
        """#)
        XCTAssertFalse(cfg.autoApproves(toolName: "a__b__tool"))
        XCTAssertTrue(cfg.autoApproves(toolName: "a__tool"))
    }

    func testHostServersGetOwnLanesWhileGuestServersShareOne() {
        let lanes = MCPStartPlan.lanes([(id: "clock", guest: false), (id: "fs", guest: true),
                                        (id: "web", guest: false), (id: "shell", guest: true)])
        XCTAssertEqual(lanes, [["clock"], ["web"], ["fs", "shell"]])
        XCTAssertEqual(MCPStartPlan.lanes([]), [])
    }
}

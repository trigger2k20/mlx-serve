import XCTest
@testable import MLXCore

/// `${NAME}` in an mcp.json entry is filled at connect time, so a secret can live in the
/// Keychain (loaded into the login shell) instead of in mcp.json as plain text.
final class MCPEnvPlaceholdersTests: XCTestCase {

    private let entry = MCPServerEntry(
        url: "https://example.com/mcp",
        headers: ["Authorization": "Bearer ${HF_TOKEN}", "X-Plain": "fixed"],
        env: ["OILPRICEAPI_KEY": "${OILPRICEAPI_KEY}", "MODE": "prod"])

    func testItFindsEveryPlaceholderInEnvAndHeaders() {
        XCTAssertEqual(MCPEnvPlaceholders.names(in: entry), ["HF_TOKEN", "OILPRICEAPI_KEY"])
        XCTAssertEqual(MCPEnvPlaceholders.names(in: MCPServerEntry(command: "x", env: ["A": "b"])), [])
    }

    func testPlaceholdersAreReplacedInsideTheirText() throws {
        let out = try MCPEnvPlaceholders.expand(entry, values: ["HF_TOKEN": "hf_1", "OILPRICEAPI_KEY": "k2"])
        XCTAssertEqual(out.headers, ["Authorization": "Bearer hf_1", "X-Plain": "fixed"])
        XCTAssertEqual(out.env, ["OILPRICEAPI_KEY": "k2", "MODE": "prod"])
        XCTAssertEqual(out.url, entry.url)
    }

    func testAnUnsetVariableIsNamedNeverSentAsTheLiteral() {
        XCTAssertThrowsError(try MCPEnvPlaceholders.expand(entry, values: ["HF_TOKEN": "hf_1"])) { error in
            XCTAssertTrue(error.localizedDescription.contains("OILPRICEAPI_KEY"))
        }
    }

    func testTheAppsOwnEnvironmentWinsOverTheLoginShell() {
        let values = MCPEnvPlaceholders.lookup(["A", "B", "C"],
                                               process: ["A": "process"],
                                               shell: { names in
                                                   XCTAssertEqual(names, ["B", "C"])
                                                   return ["A": "shell", "B": "shell"]
                                               })
        XCTAssertEqual(values, ["A": "process", "B": "shell"])
    }
}

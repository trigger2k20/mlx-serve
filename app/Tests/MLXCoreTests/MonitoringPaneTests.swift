import XCTest
@testable import MLXCore

/// The console panes host the web console's own views, pinned to one view and
/// without the console's sidebar, so the app carries no second copy of them.
@MainActor
final class MonitoringPaneTests: XCTestCase {

    func testEachPaneOpensItsConsoleView() {
        XCTAssertEqual(ConsoleView.monitor.url(baseURL: "http://127.0.0.1:8002")?.absoluteString,
                       "http://127.0.0.1:8002/#monitor")
        XCTAssertEqual(ConsoleView.library.url(baseURL: "http://127.0.0.1:8002/")?.absoluteString,
                       "http://127.0.0.1:8002/#library")
        XCTAssertEqual(ConsoleView.api.url(baseURL: "http://127.0.0.1:8002")?.absoluteString,
                       "http://127.0.0.1:8002/#api")
    }

    func testTheModelGateDoesNotCoverAConsolePane() {
        for view in ConsoleView.allCases {
            XCTAssertFalse(ChatWorkspace.gateShouldPresent(gateIsBlocking: true, cancelled: false,
                                                           workspace: .console(view), welcomePresented: false))
            XCTAssertEqual(ChatWorkspace.console(view).console, view)
        }
        XCTAssertNil(ChatWorkspace.conversation.console)
    }

    func testPageZoomFollowsInterfaceTextSize() {
        XCTAssertEqual(ConsolePane.pageZoom(for: .medium), 1)
        XCTAssertEqual(ConsolePane.pageZoom(for: .xlarge), 1.25)
    }
}

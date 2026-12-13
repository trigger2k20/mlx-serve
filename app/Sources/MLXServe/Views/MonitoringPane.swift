import SwiftUI
import WebKit

/// A view of the web console the chat window hosts as a pane of its own.
enum ConsoleView: String, CaseIterable {
    case monitor, library, api

    var title: String {
        switch self {
        case .monitor: "Monitoring"
        case .library: "Library"
        case .api: "API"
        }
    }

    var icon: String {
        switch self {
        case .monitor: "chart.xyaxis.line"
        case .library: "photo.on.rectangle"
        case .api: "chevron.left.forwardslash.chevron.right"
        }
    }

    /// `#monitor`, `#library`, `#api` are the console's public routes.
    func url(baseURL: String) -> URL? {
        EndpointsSection.rootURL(baseURL).flatMap { URL(string: $0.absoluteString + "#" + rawValue) }
    }
}

/// The web console inside the chat window, pinned to one view: its sidebar is
/// hidden (the app's sidebar is the navigation) and any navigation inside it
/// returns to the pinned view.
struct ConsolePane: View {
    let view: ConsoleView
    @EnvironmentObject var server: ServerManager

    var body: some View {
        if case .running = server.status, let url = view.url(baseURL: server.baseURL) {
            ConsoleWebView(url: url, pinned: view)
        } else {
            ContentUnavailableView {
                Label(L10n.text("Server is not running"), systemImage: view.icon)
            } description: {
                Text(L10n.text("Start the server to see its live metrics."))
            }
        }
    }

    /// The web page follows the interface text size like the native views do.
    static func pageZoom(for size: InterfaceTextSize) -> CGFloat { size.factor }

    static func makeWebView(pinned: ConsoleView) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.addUserScript(
            WKUserScript(source: pinScript(pinned), injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: config)
        view.pageZoom = pageZoom(for: InterfaceTextScale.shared.size)
        return view
    }

    /// Re-pins a loaded console to another view.
    static func pinCall(_ view: ConsoleView) -> String { "window.mlxPin('\(view.rawValue)'); 0" }

    // The router moves by `hashchange` and by `history.pushState`; both are caught.
    private static func pinScript(_ view: ConsoleView) -> String {
        """
        (() => {
          let pinned = '\(view.rawValue)';
          const style = document.createElement('style');
          style.textContent = '#sidebar,#sidebar-toggle,#scrim{display:none!important}#app{grid-template-columns:minmax(0,1fr)!important}';
          document.documentElement.appendChild(style);
          const hold = () => { if (location.hash !== '#' + pinned) location.replace('#' + pinned); };
          const push = history.pushState.bind(history);
          history.pushState = (...args) => { push(...args); hold(); };
          window.addEventListener('hashchange', hold);
          window.mlxPin = (next) => { pinned = next; hold(); };
        })();
        """
    }
}

private struct ConsoleWebView: NSViewRepresentable {
    let url: URL
    let pinned: ConsoleView

    final class Coordinator { var pinned: ConsoleView?; var url: URL? }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let view = ConsolePane.makeWebView(pinned: pinned)
        view.load(URLRequest(url: url))
        context.coordinator.pinned = pinned
        context.coordinator.url = url
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        view.pageZoom = ConsolePane.pageZoom(for: InterfaceTextScale.shared.size)
        let was = context.coordinator
        if was.url?.host != url.host || was.url?.port != url.port {
            view.load(URLRequest(url: url))
        } else if was.pinned != pinned {
            view.evaluateJavaScript(ConsolePane.pinCall(pinned))
        }
        was.pinned = pinned
        was.url = url
    }
}

import SwiftUI
import WebKit

/// The page's origin. Loading the bundled HTML under this https origin lets
/// TikTok's embed player, oEmbed lookups and localStorage behave as on the web.
let pageOrigin = URL(string: "https://andrewm1008-web.github.io/dinner-match/")!
let tomato = Color(red: 0.898, green: 0.224, blue: 0.122)

struct ContentView: View {
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                DinnerWebView()
                // Fills the status-bar area with the page's red header band.
                tomato
                    .frame(height: geo.safeAreaInsets.top)
                    .offset(y: -geo.safeAreaInsets.top)
            }
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .preferredColorScheme(nil)
    }
}

struct DinnerWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "haptic")

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .systemBackground
        web.scrollView.contentInsetAdjustmentBehavior = .automatic
        #if DEBUG
        if #available(iOS 16.4, *) { web.isInspectable = true }
        #endif

        if let url = Bundle.main.url(forResource: "index", withExtension: "html"),
           let html = try? String(contentsOf: url, encoding: .utf8) {
            web.loadHTMLString(html, baseURL: pageOrigin)
        } else {
            web.load(URLRequest(url: pageOrigin))
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let light = UIImpactFeedbackGenerator(style: .light)
        private let notify = UINotificationFeedbackGenerator()

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.body as? String {
            case "yes": light.impactOccurred(intensity: 0.9)
            case "up": notify.notificationOccurred(.success)
            default: light.impactOccurred(intensity: 0.5)
            }
        }

        // Links the person taps in the page (TikTok posts) open in the TikTok app or Safari.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if action.navigationType == .linkActivated, action.targetFrame?.isMainFrame ?? true,
               let url = action.request.url {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        // target="_blank" links arrive here rather than as a navigation.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url { UIApplication.shared.open(url) }
            return nil
        }
    }
}

#Preview { ContentView() }

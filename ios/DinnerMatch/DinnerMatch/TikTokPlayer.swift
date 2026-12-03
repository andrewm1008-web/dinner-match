import SwiftUI
import WebKit

/// TikTok's official embed player (tiktok.com/player/v1) in a web view.
/// The player sits in an iframe inside a tiny wrapper page, so its
/// postMessage API (play, pause, mute, seek, time updates) works exactly as on the web.
struct TikTokPlayer: UIViewRepresentable {
    enum Mode { case snippet, full }

    let videoID: String
    var mode: Mode = .snippet
    var isActive = true
    var muted = true
    /// When false the video ignores touches, so the card above it can be swiped.
    var interactive = false
    var snippetSeconds: Double = 12
    var onProgress: ((Double) -> Void)? = nil

    /// The wrapper page is loaded under this https origin so the embed behaves as on the website.
    private static let origin = URL(string: "https://andrewm1008-web.github.io/dinner-match/")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(WeakHandler(context.coordinator), name: "player")

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        context.coordinator.web = web
        context.coordinator.parent = self
        web.loadHTMLString(wrapper, baseURL: Self.origin)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        let c = context.coordinator
        c.parent = self
        web.isUserInteractionEnabled = interactive || mode == .full
        c.apply()
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        coordinator.send("pause")
        web.configuration.userContentController.removeScriptMessageHandler(forName: "player")
    }

    private var playerURL: String {
        let common = "autoplay=1&loop=1&rel=0&music_info=0"
        switch mode {
        case .snippet:
            return "https://www.tiktok.com/player/v1/\(videoID)?\(common)&muted=1&controls=0&progress_bar=0&play_button=0&volume_control=0&fullscreen_button=0&timestamp=0&description=0&closed_caption=0"
        case .full:
            return "https://www.tiktok.com/player/v1/\(videoID)?\(common)&muted=0&controls=1&description=1"
        }
    }

    private var wrapper: String {
        """
        <!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body{margin:0;height:100%;background:#000;overflow:hidden}iframe{border:0;width:100%;height:100%;display:block}</style>
        </head><body><iframe id="f" allow="autoplay; encrypted-media; fullscreen; picture-in-picture" src="\(playerURL)"></iframe>
        <script>
        const f=document.getElementById('f');
        addEventListener('message',e=>{if(e.source===f.contentWindow&&e.data&&e.data['x-tiktok-player']){
          try{webkit.messageHandlers.player.postMessage({type:String(e.data.type),value:e.data.value===undefined?null:e.data.value})}catch(err){}}});
        window.cmd=(type,value)=>{try{f.contentWindow.postMessage({'x-tiktok-player':true,type,value},'*')}catch(err){}};
        </script></body></html>
        """
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        weak var web: WKWebView?
        var parent: TikTokPlayer?
        private var ready = false
        private var appliedActive: Bool?
        private var appliedMuted: Bool?

        func send(_ type: String, _ value: Any? = nil) {
            guard let web else { return }
            let arg: String
            switch value {
            case let n as Double: arg = ",\(n)"
            case let n as Int: arg = ",\(n)"
            default: arg = ""
            }
            web.evaluateJavaScript("window.cmd&&window.cmd('\(type)'\(arg))", completionHandler: nil)
        }

        /// Pushes play/pause and mute state to the player when it changes.
        func apply() {
            guard ready, let p = parent else { return }
            if appliedActive != p.isActive {
                appliedActive = p.isActive
                if p.isActive { send("play") } else { send("pause") }
            }
            if p.mode == .snippet, appliedMuted != p.muted {
                appliedMuted = p.muted
                send(p.muted ? "mute" : "unMute")
            }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String, let p = parent else { return }
            switch type {
            case "onPlayerReady":
                ready = true
                appliedActive = nil
                appliedMuted = nil
                apply()
            case "onCurrentTime":
                if !ready { ready = true; apply() }
                let t = ((body["value"] as? [String: Any])?["currentTime"] as? Double) ?? 0
                if p.mode == .snippet {
                    p.onProgress?(min(1, t / p.snippetSeconds))
                    if t >= p.snippetSeconds { send("seekTo", 0.0) }
                }
            default: break
            }
        }

        // Any link the player opens (profile, sound, "watch on TikTok") goes to the TikTok app or Safari.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if action.navigationType == .linkActivated, let url = action.request.url {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url { UIApplication.shared.open(url) }
            return nil
        }
    }

    /// Avoids the retain cycle WKUserContentController creates with its handlers.
    final class WeakHandler: NSObject, WKScriptMessageHandler {
        weak var target: WKScriptMessageHandler?
        init(_ target: WKScriptMessageHandler) { self.target = target }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            target?.userContentController(c, didReceive: m)
        }
    }
}

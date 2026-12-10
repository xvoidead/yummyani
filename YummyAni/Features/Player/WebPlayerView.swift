import Foundation
import SwiftUI
import WebKit

/// Загружает официальный встраиваемый плеер так же, как это делает сайт:
/// внутри страницы с адресом yummyani.me. Плееры проверяют Referer и
/// заголовки родительской страницы, поэтому прямая загрузка iframe-адреса
/// часто возвращает 404 или пустой экран.
///
/// В каждый фрейм внедряется небольшой мост: он находит `<video>`,
/// восстанавливает позицию, присылает прогресс и сообщает об окончании серии.
struct WebPlayerView: UIViewRepresentable {
    let iframeURL: URL
    let resumePosition: Double
    let seekRequest: PlayerSeekRequest?
    let pauseRequest: PlayerPauseRequest?
    let playRequest: PlayerPlayRequest?
    let onProgress: (Double, Double?, Bool) -> Void
    let onEnded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            resumePosition: resumePosition,
            onProgress: onProgress,
            onEnded: onEnded
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        AdBlocker.prepare()

        let userContentController = WKUserContentController()
        userContentController.add(context.coordinator, name: Coordinator.messageName)
        userContentController.addUserScript(
            WKUserScript(
                source: Self.bridgeScript(resumePosition: resumePosition),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
        )
        configuration.userContentController = userContentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false
        webView.customUserAgent = Self.userAgent

        context.coordinator.load(iframeURL, in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onProgress = onProgress
        context.coordinator.onEnded = onEnded

        if context.coordinator.loadedURL != iframeURL {
            context.coordinator.load(iframeURL, in: webView)
        }

        if let seekRequest, seekRequest.id != context.coordinator.lastSeekID {
            context.coordinator.lastSeekID = seekRequest.id
            context.coordinator.seek(to: seekRequest.position, in: webView)
        }

        if let pauseRequest, pauseRequest.id != context.coordinator.lastPauseID {
            context.coordinator.lastPauseID = pauseRequest.id
            context.coordinator.pause(in: webView)
        }

        if let playRequest, playRequest.id != context.coordinator.lastPlayID {
            context.coordinator.lastPlayID = playRequest.id
            context.coordinator.play(in: webView)
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.messageName)
        uiView.configuration.userContentController.removeAllUserScripts()
        uiView.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        static let messageName = "playerBridge"

        var loadedURL: URL?
        var lastSeekID: Int?
        var lastPauseID: Int?
        var lastPlayID: Int?
        var onProgress: (Double, Double?, Bool) -> Void
        var onEnded: () -> Void

        private let resumePosition: Double
        private var adRulesAttached = false
        private var presentedURL: URL?

        init(
            resumePosition: Double,
            onProgress: @escaping (Double, Double?, Bool) -> Void,
            onEnded: @escaping () -> Void
        ) {
            self.resumePosition = resumePosition
            self.onProgress = onProgress
            self.onEnded = onEnded
        }

        func load(_ url: URL, in webView: WKWebView) {
            loadedURL = url
            presentedURL = nil
            lastSeekID = nil
            lastPauseID = nil
            lastPlayID = nil

            // Реклама отсекается набором правил WebKit. Он компилируется один
            // раз и кэшируется, но если это происходит впервые, страницу
            // показываем только после подключения правил.
            if AdBlocker.rules != nil {
                attachAdRules(to: webView)
                present(url, in: webView)
                return
            }

            AdBlocker.prepare { [weak self, weak webView] _ in
                guard let self, let webView else { return }
                self.attachAdRules(to: webView)
                self.present(url, in: webView)
            }
        }

        private func attachAdRules(to webView: WKWebView) {
            guard !adRulesAttached, let rules = AdBlocker.rules else { return }
            webView.configuration.userContentController.add(rules)
            adRulesAttached = true
        }

        private func present(_ url: URL, in webView: WKWebView) {
            guard loadedURL == url, presentedURL != url else { return }
            presentedURL = url

            let escaped = Self.escapeHTML(url.absoluteString)
            let html = """
            <!DOCTYPE html>
            <html lang="ru">
            <head>
                <meta charset="utf-8">
                <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">
                <meta name="referrer" content="origin">
                <style>
                    html, body {
                        margin: 0;
                        padding: 0;
                        width: 100%;
                        height: 100%;
                        overflow: hidden;
                        background: #000;
                        color: #9AA3B5;
                        font-family: -apple-system, BlinkMacSystemFont, sans-serif;
                    }
                    #loader {
                        position: fixed;
                        inset: 0;
                        display: flex;
                        flex-direction: column;
                        align-items: center;
                        justify-content: center;
                        gap: 12px;
                        font-size: 13px;
                        z-index: 0;
                    }
                    .spinner {
                        width: 26px;
                        height: 26px;
                        border: 2px solid rgba(255,255,255,0.15);
                        border-top-color: #FF6666;
                        border-radius: 50%;
                        animation: spin 0.9s linear infinite;
                    }
                    @keyframes spin { to { transform: rotate(360deg); } }
                    iframe {
                        position: fixed;
                        inset: 0;
                        width: 100%;
                        height: 100%;
                        border: 0;
                        background: #000;
                        z-index: 1;
                    }
                </style>
            </head>
            <body>
                <div id="loader"><div class="spinner"></div><div>Загрузка плеера…</div></div>
                <iframe
                    src="\(escaped)"
                    allow="autoplay; fullscreen; encrypted-media; picture-in-picture; clipboard-write"
                    allowfullscreen
                    webkitallowfullscreen
                    referrerpolicy="origin"
                    onload="document.getElementById('loader').style.display='none'">
                </iframe>
            </body>
            </html>
            """

            webView.loadHTMLString(html, baseURL: URL(string: "https://yummyani.me/"))
        }

        func seek(to position: Double, in webView: WKWebView) {
            guard position.isFinite, position >= 0 else { return }
            let formatted = String(format: "%.2f", position)
            let script = "window.postMessage({ __yummyAniCommand: 'seek', position: \(formatted) }, '*');"
            webView.evaluateJavaScript(script, completionHandler: nil)
        }

        func pause(in webView: WKWebView) {
            let script = "window.postMessage({ __yummyAniCommand: 'pause' }, '*');"
            webView.evaluateJavaScript(script, completionHandler: nil)
        }

        func play(in webView: WKWebView) {
            let script = "window.postMessage({ __yummyAniCommand: 'play' }, '*');"
            webView.evaluateJavaScript(script, completionHandler: nil)
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == Self.messageName,
                  let body = message.body as? [String: Any],
                  let type = body["type"] as? String else {
                return
            }

            switch type {
            case "progress":
                let current = (body["currentTime"] as? NSNumber)?.doubleValue ?? 0
                var duration: Double?
                if let value = (body["duration"] as? NSNumber)?.doubleValue,
                   value.isFinite,
                   value > 0 {
                    duration = value
                }
                let paused = body["paused"] as? Bool ?? false
                onProgress(max(0, current), duration, paused)
            case "ended":
                onEnded()
            default:
                break
            }
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            // Не даём плееру открывать рекламные окна поверх экрана.
            nil
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            #if DEBUG
            if (error as NSError).code != NSURLErrorCancelled {
                print("WebPlayer provisional error: \(error.localizedDescription)")
            }
            #endif
        }

        private static func escapeHTML(_ value: String) -> String {
            value
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "\"", with: "&quot;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
        }
    }

    /// Мост работает в каждом фрейме, включая cross-origin iframe: WebKit
    /// внедряет user script в контекст самого фрейма, поэтому можно напрямую
    /// управлять его HTMLMediaElement.
    private static func bridgeScript(resumePosition: Double) -> String {
        let resume = max(0, resumePosition)
        let resumeValue = String(format: "%.2f", resume)

        return """
        (function() {
            if (window.__yummyAniBridge) { return; }
            window.__yummyAniBridge = true;

            var resumeAt = \(resumeValue);
            var didSeek = false;
            var lastSent = 0;

            function send(type, payload) {
                try {
                    if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.playerBridge) {
                        payload = payload || {};
                        payload.type = type;
                        window.webkit.messageHandlers.playerBridge.postMessage(payload);
                    }
                } catch (e) {}
            }

            function isMedia(el) {
                return el && (el.tagName === 'VIDEO' || el.tagName === 'AUDIO');
            }

            function maybeSeek(el) {
                if (didSeek || resumeAt < 3 || !isMedia(el)) { return; }
                var d = el.duration;
                if (!isFinite(d) || d <= 0) { return; }
                if (resumeAt >= d - 4) { return; }
                try { el.currentTime = resumeAt; } catch (e) {}
                didSeek = true;
            }

            function report(el, force) {
                if (!isMedia(el)) { return; }
                var now = Date.now();
                if (!force && now - lastSent < 900) { return; }
                maybeSeek(el);
                var d = el.duration;
                lastSent = now;
                send('progress', {
                    currentTime: el.currentTime || 0,
                    duration: isFinite(d) && d > 0 ? d : 0,
                    paused: !!el.paused
                });
            }

            function seekMedia(target) {
                if (!isFinite(target) || target < 0) { return; }
                var list = document.querySelectorAll('video, audio');
                for (var i = 0; i < list.length; i++) {
                    var el = list[i];
                    var d = el.duration;
                    if (isFinite(d) && d > 0 && target >= d - 1) { continue; }
                    try {
                        el.currentTime = target;
                        didSeek = true;
                        report(el, true);
                    } catch (e) {}
                }
                var frames = document.querySelectorAll('iframe');
                for (var j = 0; j < frames.length; j++) {
                    try {
                        if (frames[j].contentWindow) {
                            frames[j].contentWindow.postMessage({
                                __yummyAniCommand: 'seek',
                                position: target
                            }, '*');
                        }
                    } catch (e) {}
                }
            }

            function pauseMedia() {
                var list = document.querySelectorAll('video, audio');
                for (var i = 0; i < list.length; i++) {
                    try {
                        list[i].pause();
                        report(list[i], true);
                    } catch (e) {}
                }
                var frames = document.querySelectorAll('iframe');
                for (var j = 0; j < frames.length; j++) {
                    try {
                        if (frames[j].contentWindow) {
                            frames[j].contentWindow.postMessage({
                                __yummyAniCommand: 'pause'
                            }, '*');
                        }
                    } catch (e) {}
                }
            }

            function playMedia() {
                var list = document.querySelectorAll('video, audio');
                for (var i = 0; i < list.length; i++) {
                    try {
                        var result = list[i].play();
                        if (result && typeof result.catch === 'function') {
                            result.catch(function() {});
                        }
                        report(list[i], true);
                    } catch (e) {}
                }
                var frames = document.querySelectorAll('iframe');
                for (var j = 0; j < frames.length; j++) {
                    try {
                        if (frames[j].contentWindow) {
                            frames[j].contentWindow.postMessage({
                                __yummyAniCommand: 'play'
                            }, '*');
                        }
                    } catch (e) {}
                }
            }

            window.addEventListener('message', function(e) {
                var data = e.data;
                if (!data) { return; }
                if (data.__yummyAniCommand === 'seek') {
                    seekMedia(Number(data.position));
                } else if (data.__yummyAniCommand === 'pause') {
                    pauseMedia();
                } else if (data.__yummyAniCommand === 'play') {
                    playMedia();
                }
            });

            document.addEventListener('loadedmetadata', function(e) {
                maybeSeek(e.target);
                report(e.target, true);
            }, true);

            document.addEventListener('play', function(e) {
                maybeSeek(e.target);
                report(e.target, true);
            }, true);

            document.addEventListener('pause', function(e) {
                report(e.target, true);
            }, true);

            document.addEventListener('timeupdate', function(e) {
                report(e.target, false);
            }, true);

            document.addEventListener('ended', function(e) {
                if (!isMedia(e.target)) { return; }
                var d = e.target.duration;
                if (!isFinite(d) || d <= 30) { return; }
                report(e.target, true);
                send('ended', {});
            }, true);

            document.addEventListener('visibilitychange', function() {
                if (document.visibilityState !== 'hidden') { return; }
                var media = document.querySelector('video');
                if (media) { report(media, true); }
            }, true);

            window.addEventListener('pagehide', function() {
                var media = document.querySelector('video');
                if (media) { report(media, true); }
            }, true);

            setInterval(function() {
                var media = document.querySelectorAll('video, audio');
                for (var i = 0; i < media.length; i++) {
                    if (!media[i].paused && media[i].currentTime > 0) {
                        report(media[i], false);
                        return;
                    }
                }
            }, 1000);
        })();
        """
    }

    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
}

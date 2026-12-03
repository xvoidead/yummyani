import Foundation
import SwiftUI
import WebKit

/// Загружает официальный встраиваемый плеер так же, как это делает сайт:
/// внутри страницы с адресом yummyani.me. Плееры проверяют Referer и
/// заголовки родительской страницы, поэтому прямая загрузка iframe-адреса
/// часто возвращает 404 или пустой экран.
struct WebPlayerView: UIViewRepresentable {
    let iframeURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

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
        guard context.coordinator.loadedURL != iframeURL else { return }
        context.coordinator.load(iframeURL, in: webView)
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var loadedURL: URL?

        func load(_ url: URL, in webView: WKWebView) {
            loadedURL = url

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
                        border-top-color: #FF6A3D;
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

    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
}

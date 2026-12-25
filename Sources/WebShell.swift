import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// מגיש את קבצי הכלי שארוזים באפליקציה (תיקיית Web) תחת app://localhost, כך שהכול עובד בלי רשת.
final class AssetScheme: NSObject, WKURLSchemeHandler {
    let resolve: (String) -> String
    init(resolve: @escaping (String) -> String) { self.resolve = resolve }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let root = Bundle.main.resourceURL?.appendingPathComponent("Web") else { return }
        var path = url.path
        if path.isEmpty || path.hasSuffix("/") { path += "/index.html" }
        let file = root.appendingPathComponent(resolve(path)).standardizedFileURL
        let data = file.path.hasPrefix(root.standardizedFileURL.path) ? try? Data(contentsOf: file) : nil
        let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let response = HTTPURLResponse(url: url, statusCode: data == nil ? 404 : 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": mime + "; charset=utf-8", "Content-Length": String(data?.count ?? 0)])!
        task.didReceive(response)
        task.didReceive(data ?? Data())
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// חלונות alert/confirm, הרשאת מיקרופון, ופתיחת קישורים חיצוניים ב-Safari.
class ShellCoordinator: NSObject, WKUIDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    weak var web: WKWebView?

    var top: UIViewController? {
        var c = web?.window?.rootViewController
        while let p = c?.presentedViewController { c = p }
        return c
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        guard let top else { return completionHandler() }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "אישור", style: .default) { _ in completionHandler() })
        top.present(a, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard let top else { return completionHandler(false) }
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "ביטול", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "אישור", style: .default) { _ in completionHandler(true) })
        top.present(a, animated: true)
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(origin.protocol == "app" ? .grant : .deny)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        if ["app", "blob", "data", "about"].contains(url.scheme ?? "") { return decisionHandler(.allow) }
        UIApplication.shared.open(url)
        decisionHandler(.cancel)
    }

    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {}

    func share(_ items: [Any]) {
        guard let top, let web else { return }
        let s = UIActivityViewController(activityItems: items, applicationActivities: nil)
        s.popoverPresentationController?.sourceView = web
        top.present(s, animated: true)
    }

    func safeName(_ n: String) -> String {
        let clean = n.components(separatedBy: CharacterSet(charactersIn: "\\/:*?\"<>|")).joined(separator: "_")
        return clean.isEmpty || clean.hasPrefix(".") ? "file" : clean
    }
}

struct WebShell: UIViewRepresentable {
    let start: URL
    let coordinator: ShellCoordinator
    let script: String
    var resolve: (String) -> String = { String($0.drop(while: { $0 == "/" })) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(AssetScheme(resolve: resolve), forURLScheme: "app")
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(coordinator, name: "app")
#if DEBUG
        if let fake = TestHooks.fakeMicScript {
            config.userContentController.addUserScript(
                WKUserScript(source: fake, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
#endif
        let web = WKWebView(frame: .zero, configuration: config)
        web.uiDelegate = coordinator
        web.navigationDelegate = coordinator
        web.allowsBackForwardNavigationGestures = true
        coordinator.web = web
        TestHooks.load(web, URLRequest(url: start))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

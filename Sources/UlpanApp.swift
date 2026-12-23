import SwiftUI
import WebKit
import AVFoundation

@main
struct UlpanApp: App {
    private let bridge = UlpanBridge()

    init() {
        // הקלטה בזמן שהליווי מתנגן, ודרך הרמקול
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try? s.setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 0.07, green: 0.06, blue: 0.11).ignoresSafeArea()
                WebShell(start: URL(string: "app://localhost/assets/app/index.html")!, coordinator: bridge, script: UlpanBridge.js)
            }
        }
    }
}

/// window.HakelimApp – אותו גשר כמו באנדרואיד, כך שקוד הכלי לא משתנה.
final class UlpanBridge: ShellCoordinator {
    static let js = """
    (function () {
      function post(a) { window.webkit.messageHandlers.app.postMessage(a); }
      window.HakelimApp = {
        shareText: function (t) { post({ op: 'text', text: t }); },
        openUrl: function (u) { post({ op: 'url', url: u }); },
        fileBegin: function (n, m, mode) { post({ op: 'begin', name: n, mode: mode }); },
        fileChunk: function (b) { post({ op: 'chunk', data: b }); },
        fileEnd: function () { post({ op: 'end' }); }
      };
    })();
    """

    private var data = Data()
    private var name = "shir.mp3"
    private var mode = "share"

    override func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.securityOrigin.protocol == "app",
              let m = message.body as? [String: Any], let op = m["op"] as? String else { return }
        switch op {
        case "text": share([String((m["text"] as? String ?? "").prefix(20000))])
        case "url":
            if let u = URL(string: m["url"] as? String ?? ""), u.scheme == "https" { UIApplication.shared.open(u) }
        case "begin":
            data = Data()
            name = safeName(m["name"] as? String ?? "shir.mp3")
            mode = m["mode"] as? String ?? "share"
        case "chunk":
            if let d = Data(base64Encoded: m["data"] as? String ?? "") { data.append(d) }
        case "end": finishFile()
        default: break
        }
    }

    /// "שמירה" כותבת לתיקיית האפליקציה (נראית באפליקציית "קבצים"), ואז מציעה שיתוף.
    private func finishFile() {
        let keep = mode == "save"
        let dir = keep ? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                       : FileManager.default.temporaryDirectory
        let file = dir.appendingPathComponent(name)
        do { try data.write(to: file) } catch { return }
        data = Data()
        share([file])
    }
}

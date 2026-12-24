import Foundation
import WebKit
import Network

/// ווים לבדיקות אוטומטיות. בבנייה של אפל (Release) אין להם שום השפעה.
enum TestHooks {
#if DEBUG
    private static var documents: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }

    static func reset() {
        guard ProcessInfo.processInfo.environment["UITEST_RESET"] == "1", let id = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: id)
        for f in (try? FileManager.default.contentsOfDirectory(at: documents, includingPropertiesForKeys: nil)) ?? [] {
            try? FileManager.default.removeItem(at: f)
        }
        if ProcessInfo.processInfo.environment["UITEST_SEED_WAV"] == "1" { seedWav() }
    }

    /// איפוס אחסון הדפים (localStorage) – פעם אחת בכל הפעלה.
    static var webReset = ProcessInfo.processInfo.environment["UITEST_RESET"] == "1"

    /// מיקרופון מדומה (UITEST_FAKEMIC): "זמזום" בארבעה צלילים עם הפסקות, במקום מיקרופון אמיתי.
    /// אם לדף אין בכלל mediaDevices לא מוסיפים כלום, כדי שתקלה כזאת תפיל את הבדיקה.
    static var fakeMicScript: String? {
        guard ProcessInfo.processInfo.environment["UITEST_FAKEMIC"] == "1" else { return nil }
        return """
        (function () {
          if (!navigator.mediaDevices) return;
          function tone(c) {
            var o = c.createOscillator(), g = c.createGain(), n = 0;
            o.type = 'sawtooth'; o.frequency.value = 220; g.gain.value = 0.5;
            o.connect(g); o.start();
            setInterval(function () {
              n++;
              g.gain.setTargetAtTime(n % 5 === 0 ? 0 : 0.5, c.currentTime, 0.02);
              o.frequency.setTargetAtTime([220, 247, 262, 294][Math.floor(n / 5) % 4], c.currentTime, 0.02);
            }, 250);
            return g;
          }
          var AC = window.AudioContext || window.webkitAudioContext, fakes = new WeakSet();
          var dbg = window.__fakeMic = { gum: 0, fake: 0, other: 0 }, keep = [];
          // כשהדף פותח את הזרם המדומה, הצליל נוצר ישר בתוך ה-AudioContext שלו, בלי להעביר זרם
          // בין שני AudioContext.
          var source = AC.prototype.createMediaStreamSource;
          AC.prototype.createMediaStreamSource = function (stream) {
            if (fakes.has(stream)) { dbg.fake++; return tone(this); }
            dbg.other++; return source.call(this, stream);
          };
          // מחליפים גם באב-טיפוס: הגדרה על האובייקט בלבד עלולה ללכת לאיבוד, ואז נפתח המיקרופון של הסימולטור (שקט).
          var gum = function () {
            dbg.gum++;
            var c = new AC(); c.resume();
            var d = c.createMediaStreamDestination();
            tone(c).connect(d); fakes.add(d.stream); keep.push(d.stream);
            return Promise.resolve(d.stream);
          };
          if (window.MediaDevices) MediaDevices.prototype.getUserMedia = gum;
          navigator.mediaDevices.getUserMedia = gum;
        })();
        """
    }

    /// שנייה של שקט בתיקיית המסמכים, לבדיקת מדף ההקלטות.
    private static func seedWav() {
        let rate: UInt32 = 8000, size: UInt32 = rate * 2
        var d = Data("RIFF".utf8)
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        put(36 + size); d.append(contentsOf: "WAVEfmt ".utf8)
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(rate); put(rate * 2); put(UInt16(2)); put(UInt16(16))
        d.append(contentsOf: "data".utf8); put(size); d.append(Data(count: Int(size)))
        try? d.write(to: documents.appendingPathComponent("שיר ניסיון.wav"))
    }
#else
    static func reset() {}
#endif

    /// טוען את הדף. בבדיקות: בלי רשת (UITEST_OFFLINE), או בלי שום מדידה וסטטיסטיקה.
    static func load(_ web: WKWebView, _ request: URLRequest) {
#if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["UITEST_OFFLINE"] == "1" {
            web.configuration.websiteDataStore.proxyConfigurations =
                [ProxyConfiguration(httpCONNECTProxy: .hostPort(host: "127.0.0.1", port: 1))]
        }
        if webReset {
            webReset = false
            web.configuration.websiteDataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                                                          modifiedSince: .distantPast) { load(web, request) }
            return
        }
        if env["UITEST_RESET"] != nil {
            let blocked = ["googletagmanager", "google-analytics", "doubleclick", "workers\\\\.dev", "script\\\\.google", "track\\\\.js", "vercel", "rsvp\\\\.hakelim"]
            let rules = "[" + blocked.map { "{\"trigger\":{\"url-filter\":\"\($0)\"},\"action\":{\"type\":\"block\"}}" }.joined(separator: ",") + "]"
            WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "uitest", encodedContentRuleList: rules) { list, _ in
                guard let list else { return } // בלי החסימה לא טוענים, כדי לא לשלוח כלום
                web.configuration.userContentController.add(list)
                web.load(request)
            }
            return
        }
#endif
        web.load(request)
    }
}

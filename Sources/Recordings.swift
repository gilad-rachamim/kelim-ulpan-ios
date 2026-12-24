import SwiftUI
import AVFoundation

private let coral = Color(red: 1.0, green: 0.48, blue: 0.33)

/// האולפן במסך מלא, וכפתור צף אל השירים שנשמרו בטלפון.
struct StudioView: View {
    let bridge: UlpanBridge
    @State private var showShelf = false
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var canGoBack = false
    private let tick = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        // פס עליון מקורי מעל הדף, כדי שלא יסתיר את הקישור "בית" ואת סרגל הלשוניות של הדף
        VStack(spacing: 0) {
            HStack {
                if canGoBack {
                    Button { bridge.web?.goBack() } label: { Label("חזרה", systemImage: "chevron.backward") }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                }
                Button { seenGuide = false } label: { Image(systemName: "questionmark") }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    .accessibilityLabel("איך זה עובד")
                Spacer()
                Button { showShelf = true } label: {
                    Image(systemName: "waveform.circle.fill").font(.system(size: 36))
                        .foregroundStyle(.white, coral).frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("ההקלטות שלי")
            }
            .tint(coral)
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.horizontal, 8).padding(.vertical, 4)
            WebShell(start: URL(string: "app://localhost/assets/app/index.html")!, coordinator: bridge, script: UlpanBridge.js)
        }
        .background(Color(red: 0.07, green: 0.06, blue: 0.11).ignoresSafeArea())
        .onReceive(tick) { _ in canGoBack = bridge.web?.canGoBack ?? false }
        .sheet(isPresented: Binding(get: { !seenGuide }, set: { seenGuide = !$0 })) {
            StepsSheet { seenGuide = true }
                .environment(\.layoutDirection, .rightToLeft).presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showShelf) {
            ShelfView().environment(\.layoutDirection, .rightToLeft).presentationDetents([.medium, .large])
        }
    }
}

final class Shelf: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var songs: [URL] = []
    @Published var playing: URL?
    private var player: AVAudioPlayer?
    private let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

    func reload() {
        let all = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        songs = all.filter { ["mp3", "m4a", "wav", "webm"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func toggle(_ song: URL) {
        player?.stop()
        if playing == song { playing = nil; return }
        player = try? AVAudioPlayer(contentsOf: song)
        player?.delegate = self
        playing = player?.play() == true ? song : nil
    }

    func delete(_ offsets: IndexSet) {
        offsets.forEach { try? FileManager.default.removeItem(at: songs[$0]) }
        player?.stop(); playing = nil
        reload()
    }

    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) { playing = nil }
}

struct ShelfView: View {
    @StateObject private var shelf = Shelf()

    var body: some View {
        NavigationStack {
            Group {
                if shelf.songs.isEmpty {
                    ContentUnavailableView("עוד אין שירים שמורים", systemImage: "music.mic",
                        description: Text("מקליטים באולפן, לוחצים שמירה, והשיר מחכה כאן."))
                } else {
                    List {
                        ForEach(shelf.songs, id: \.self) { song in
                            HStack {
                                Button { shelf.toggle(song) } label: {
                                    Image(systemName: shelf.playing == song ? "stop.circle.fill" : "play.circle.fill")
                                        .font(.title).foregroundStyle(coral)
                                }.buttonStyle(.plain)
                                Text(song.deletingPathExtension().lastPathComponent)
                                Spacer()
                                ShareLink(item: song) { Image(systemName: "square.and.arrow.up") }.buttonStyle(.plain)
                            }
                        }
                        .onDelete(perform: shelf.delete)
                    }
                }
            }
            .navigationTitle("ההקלטות שלי")
        }
        .onAppear { shelf.reload() }
    }
}

/// הדרכה בפתיחה הראשונה: גיליון קצר מלמטה, נסגר גם בהחלקה.
struct StepsSheet: View {
    let close: () -> Void

    var body: some View {
        // גלילה, כדי שבטקסט גדול שום שורה לא תיחתך
        ScrollView { VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("מהמילים עד השיר").font(.title.bold())
                Spacer()
                Button("דלג", action: close)
            }
            Label("כותבים מילים ומקבלים לחן", systemImage: "pencil.and.scribble")
            Label("שרים באולפן. המיקרופון נשאל רק כשמתחילים להקליט", systemImage: "mic.fill")
            Label("הכפתור הכתום: כל השירים ששמרתם", systemImage: "waveform.circle.fill")
            Spacer()
            Button(action: close) { Text("לאולפן").bold().frame(maxWidth: .infinity, minHeight: 44) }
                .buttonStyle(.borderedProminent)
        }
        .font(.title3).tint(coral).padding(24) }
    }
}

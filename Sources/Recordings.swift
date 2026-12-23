import SwiftUI
import AVFoundation

private let coral = Color(red: 1.0, green: 0.48, blue: 0.33)

/// האולפן במסך מלא, וכפתור צף אל השירים שנשמרו בטלפון.
struct StudioView: View {
    let bridge: UlpanBridge
    @State private var showShelf = false

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color(red: 0.07, green: 0.06, blue: 0.11).ignoresSafeArea()
            WebShell(start: URL(string: "app://localhost/assets/app/index.html")!, coordinator: bridge, script: UlpanBridge.js)
            Button { showShelf = true } label: {
                Image(systemName: "waveform.circle.fill").font(.system(size: 54))
                    .foregroundStyle(.white, coral).shadow(radius: 6)
            }
            .accessibilityLabel("ההקלטות שלי")
            .padding(16)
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

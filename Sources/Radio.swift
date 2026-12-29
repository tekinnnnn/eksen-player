import AVFoundation
import Combine

@MainActor
final class Radio: ObservableObject {
    @Published var now: Song?
    @Published var recent: [Song] = []
    @Published var isPlaying = false
    @Published var error: String?

    private var timeline = Timeline()
    private var lastSongs: [Song] = []
    private let player = AVPlayer()
    private var itemStatus: AnyCancellable?
    private let stream = URL(string: "https://dygedge.radyotvonline.net/radyoeksen/playlist.m3u8")!
    private let nowURL = URL(string: "https://radioeksen.com/umbraco/surface/Player/EksenPlayerSong")!
    private let recentURL = URL(string: "https://radioeksen.com/umbraco/api/EksenApi/GetLast10Songs")!

    private struct NowResponse: Decodable { let NowPlayingArtist: String? }
    private struct RecentResponse: Decodable { let SongName: String; let SongTime: String }

    func toggle() {
        isPlaying ? stop() : play()
    }

    private func play() {
        error = nil
        let item = AVPlayerItem(url: stream)
        itemStatus = item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard status == .failed else { return }
                self?.stop()
                self?.error = "Couldn’t play the stream. Check your connection and try again."
            }
        player.replaceCurrentItem(with: item)
        player.play()
        updateSongs(playing: true)
        isPlaying = true
    }

    private func stop() {
        itemStatus = nil
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        updateSongs(playing: false)
    }

    func run() async {
        var nextFetch = Date.distantPast
        while !Task.isCancelled {
            if Date() >= nextFetch {
                await refresh()
                nextFetch = Date().addingTimeInterval(isPlaying ? 5 : 30)
            }
            updateSongs(playing: isPlaying)
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func updateSongs(playing: Bool) {
        let date = Date()
        let current = playing ? timeline.audible(at: date) : timeline.latest
        let hidden = (playing ? timeline.upcoming(at: date) : []) + [current].compactMap { $0 }
        let previous = Array(lastSongs.filter { song in !hidden.contains { $0.isSameSong(as: song) } }.prefix(5))
        if now != current { now = current }
        if recent != previous { recent = previous }
    }

    func refresh() async {
        do {
            async let nowData = fetch(NowResponse.self, nowURL)
            async let recentData = fetch([RecentResponse].self, recentURL)
            let (current, last) = try await (nowData, recentData)
            timeline.add(Song(current.NowPlayingArtist ?? ""), at: Date())
            lastSongs = last.compactMap { Song($0.SongName, time: $0.SongTime) }
            updateSongs(playing: isPlaying)
        } catch {
            if !Task.isCancelled { self.error = "Couldn’t load song info." }
            return
        }
        if error == "Couldn’t load song info." { error = nil }
    }

    private func fetch<T: Decodable>(_ type: T.Type, _ url: URL) async throws -> T {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        return try JSONDecoder().decode(type, from: try await URLSession.shared.data(for: request).0)
    }
}

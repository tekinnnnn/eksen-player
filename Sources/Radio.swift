import AVFoundation
import Combine

@MainActor
final class Radio: ObservableObject {
    @Published var now: Song?
    @Published var recent: [Song] = []
    @Published var isPlaying = false
    @Published var error: String?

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
                self?.error = "Yayın açılamadı. İnternetini kontrol edip tekrar dene."
            }
        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
    }

    private func stop() {
        itemStatus = nil
        player.replaceCurrentItem(with: nil)
        isPlaying = false
    }

    func refresh() async {
        do {
            async let nowData = fetch(NowResponse.self, nowURL)
            async let recentData = fetch([RecentResponse].self, recentURL)
            let (current, last) = try await (nowData, recentData)
            now = Song(current.NowPlayingArtist ?? "")
            recent = Array(last
                .compactMap { Song($0.SongName, time: $0.SongTime) }
                .filter { song in now.map { !$0.isSameSong(as: song) } ?? true }
                .prefix(5))
        } catch {
            if !Task.isCancelled { self.error = "Şarkı bilgisi alınamadı." }
            return
        }
        if error == "Şarkı bilgisi alınamadı." { error = nil }
    }

    private func fetch<T: Decodable>(_ type: T.Type, _ url: URL) async throws -> T {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        return try JSONDecoder().decode(type, from: try await URLSession.shared.data(for: request).0)
    }
}

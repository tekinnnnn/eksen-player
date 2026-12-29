import Foundation

struct Song: Hashable {
    let artist: String
    let title: String?
    var time: String?

    init?(_ raw: String, time: String? = nil) {
        let text = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !text.isEmpty else { return nil }
        self.time = time
        if let dash = text.range(of: " - ") {
            artist = String(text[..<dash.lowerBound])
            title = String(text[dash.upperBound...])
        } else {
            artist = text
            title = nil
        }
    }

    var displayArtist: String { capitalized(artist) }
    var displayTitle: String? { title.map(capitalized) }

    func isSameSong(as other: Song) -> Bool { artist == other.artist && title == other.title }

    private func capitalized(_ text: String) -> String {
        let isTurkish = (artist + (title ?? "")).contains { "ŞĞİ".contains($0) }
        return text.capitalized(with: Locale(identifier: isTurkish ? "tr" : "en"))
    }
}

struct Timeline {
    // shortcut: yayın gecikmesi sabit varsayılıyor (2026-12-29 ölçümü), yayın altyapısı değişirse yeniden ölç
    static let streamDelay: TimeInterval = 55

    private var entries: [(song: Song?, seen: Date)] = []

    var latest: Song? { entries.last?.song }

    mutating func add(_ song: Song?, at date: Date) {
        if entries.isEmpty || entries.last?.song != song { entries.append((song, date)) }
        if entries.count > 20 { entries.removeFirst() }
    }

    func audible(at date: Date) -> Song? {
        (entries.last { date.timeIntervalSince($0.seen) >= Self.streamDelay } ?? entries.first)?.song
    }

    func upcoming(at date: Date) -> [Song] {
        entries.dropFirst().filter { date.timeIntervalSince($0.seen) < Self.streamDelay }.compactMap(\.song)
    }
}

struct Track: Decodable {
    struct Artist: Decodable { let name: String }
    let uri: String
    let name: String
    let artists: [Artist]
}

func normalized(_ text: String) -> String {
    let words = text
        .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
        .replacingOccurrences(of: "ı", with: "i")
        .replacingOccurrences(of: "&", with: " and ")
        .replacingOccurrences(of: "+", with: " and ")
        .filter { !"'’`.".contains($0) }
        .split { !$0.isLetter && !$0.isNumber }
    return (words.count > 1 && words.first == "the" ? words.dropFirst() : words[...]).joined(separator: " ")
}

func bestMatch(for song: Song, in tracks: [Track]) -> Track? {
    guard let title = song.title.map(normalized) else { return nil }
    let artist = normalized(song.artist) + " "
    let sameArtist = tracks.filter { $0.artists.contains { artist.hasPrefix(normalized($0.name) + " ") } }

    return sameArtist.first { normalized($0.name) == title } ?? sameArtist.first { track in
        let cuts = [" - ", " (", " ["].compactMap { track.name.range(of: $0) }
        guard let cut = cuts.min(by: { $0.lowerBound < $1.lowerBound }) else { return false }
        return normalized(String(track.name[..<cut.lowerBound])) == title
            && isAcceptableVariant(normalized(String(track.name[cut.upperBound...])))
    }
}

func isAcceptableVariant(_ suffix: String) -> Bool {
    let words = Set(suffix.split(separator: " ").map(String.init))
    let different: Set = ["live", "remix", "mix", "acoustic", "demo", "instrumental", "karaoke", "cover"]
    let same: Set = ["remaster", "remastered", "feat", "ft", "featuring", "with", "edit", "single", "album", "mono", "stereo"]
    return words.isDisjoint(with: different) && !words.isDisjoint(with: same)
}

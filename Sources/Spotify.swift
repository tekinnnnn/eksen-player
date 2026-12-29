import AppKit
import AuthenticationServices
import CryptoKit

struct SpotifyError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

@MainActor
final class Spotify: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let redirectURI = "eksen-player://callback"

    @Published var likes = UserDefaults.standard.dictionary(forKey: "likes") as? [String: String] ?? [:] {
        didSet { UserDefaults.standard.set(likes, forKey: "likes") }
    }
    @Published var pending: Set<String> = []
    @Published var isConnected = Keychain.read() != nil
    @Published var needsSetup = false
    @Published var message: String?
    @Published var clientID = Bundle.main.object(forInfoDictionaryKey: "SpotifyClientID") as? String
        ?? UserDefaults.standard.string(forKey: "clientID") ?? "" {
        didSet { UserDefaults.standard.set(clientID, forKey: "clientID") }
    }

    private var accessToken: (value: String, expires: Date)?
    private var refreshTask: Task<String, Error>?
    private var session: ASWebAuthenticationSession?
    private let anchor = NSWindow()

    private struct TokenResponse: Decodable {
        let access_token: String
        let refresh_token: String?
        let expires_in: Double
    }
    private struct SearchResponse: Decodable {
        struct Page: Decodable { let items: [Track] }
        let tracks: Page
    }

    func key(_ song: Song) -> String { song.artist + " - " + (song.title ?? "") }

    func toggleLike(_ song: Song) async {
        let key = key(song)
        guard let title = song.title, !pending.contains(key) else { return }
        guard !clientID.isEmpty else { needsSetup = true; return }
        message = nil
        pending.insert(key)
        defer { pending.remove(key) }
        do {
            if !isConnected { try await login() }
            if let uri = likes[key] {
                _ = try await api("DELETE", "me/library", ["uris": uri])
                likes[key] = nil
                message = "Removed from Liked Songs: \(song.displayTitle ?? title)"
                return
            }
            let data = try await api("GET", "search", ["q": "\(song.artist) \(title)", "type": "track", "limit": "10"])
            let tracks = try JSONDecoder().decode(SearchResponse.self, from: data).tracks.items
            guard let track = bestMatch(for: song, in: tracks) else {
                throw SpotifyError("Not found on Spotify: \(song.displayTitle ?? title)")
            }
            _ = try await api("PUT", "me/library", ["uris": track.uri])
            likes[key] = track.uri
            message = "Added to Liked Songs: \(song.displayTitle ?? title)"
        } catch { show(error) }
    }

    func connect() async {
        clientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clientID.isEmpty else { needsSetup = true; return }
        message = nil
        do {
            try await login()
            needsSetup = false
        } catch { show(error) }
    }

    private func show(_ error: Error) {
        if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return }
        message = error.localizedDescription
    }

    private func login() async throws {
        let verifier = randomString()
        let state = randomString()
        let challenge = base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        let url = URL(string: "https://accounts.spotify.com/authorize?" + query([
            "client_id": clientID, "response_type": "code", "redirect_uri": Self.redirectURI,
            "scope": "user-library-modify", "state": state,
            "code_challenge_method": "S256", "code_challenge": challenge
        ]))!

        NSApp.activate(ignoringOtherApps: true)
        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "eksen-player") { @Sendable url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? SpotifyError("Couldn’t finish signing in to Spotify.")) }
            }
            session.presentationContextProvider = self
            self.session = session
            if !session.start() { continuation.resume(throwing: SpotifyError("Couldn’t open the Spotify sign-in window.")) }
        }

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value
        else { throw SpotifyError("Couldn’t finish signing in to Spotify.") }

        _ = try await requestToken([
            "grant_type": "authorization_code", "code": code,
            "redirect_uri": Self.redirectURI, "client_id": clientID, "code_verifier": verifier
        ])
    }

    private func token() async throws -> String {
        if let accessToken, accessToken.expires > Date() { return accessToken.value }
        if let refreshTask { return try await refreshTask.value }
        guard let refresh = Keychain.read() else {
            isConnected = false
            throw SpotifyError("Connect Spotify again.")
        }
        let task = Task {
            try await requestToken(["grant_type": "refresh_token", "refresh_token": refresh, "client_id": clientID])
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    private func requestToken(_ form: [String: String]) async throws -> String {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(query(form).utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as! HTTPURLResponse).statusCode
        guard status == 200 else {
            if String(decoding: data, as: UTF8.self).contains("invalid_grant") {
                Keychain.delete()
                isConnected = false
                throw SpotifyError("Spotify access expired. Connect again.")
            }
            throw SpotifyError("Spotify rejected the sign-in (\(status)). Check your Client ID.")
        }
        let token = try JSONDecoder().decode(TokenResponse.self, from: data)
        accessToken = (token.access_token, Date().addingTimeInterval(token.expires_in - 60))
        if let refresh = token.refresh_token { try Keychain.save(refresh) }
        isConnected = true
        return token.access_token
    }

    private func api(_ method: String, _ path: String, _ params: [String: String]) async throws -> Data {
        var request = URLRequest(url: URL(string: "https://api.spotify.com/v1/\(path)?" + query(params))!)
        request.httpMethod = method
        request.setValue("Bearer " + (try await token()), forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as! HTTPURLResponse).statusCode
        switch status {
        case 200..<300: return data
        case 401:
            accessToken = nil
            throw SpotifyError("Spotify session needs a refresh. Try again.")
        case 403: throw SpotifyError("Spotify blocked this account. The app owner needs to add you in the Spotify Dashboard.")
        case 429: throw SpotifyError("Spotify request limit reached. Try again later.")
        default: throw SpotifyError("Spotify rejected the request (\(status)).")
        }
    }

    private func query(_ params: [String: String]) -> String {
        var components = URLComponents()
        components.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        return components.percentEncodedQuery!.replacingOccurrences(of: "+", with: "%2B")
    }

    private func randomString() -> String {
        base64URL(SymmetricKey(size: .init(bitCount: 512)).withUnsafeBytes { Data($0) })
    }

    private func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated { anchor }
    }
}

enum Keychain {
    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "eksen-player",
        kSecAttrAccount: "spotify-refresh-token"
    ]

    static func read() -> String? {
        var result: AnyObject?
        let query = item.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ value: String) throws {
        delete()
        let query = item.merging([kSecValueData: Data(value.utf8)]) { $1 }
        guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else {
            throw SpotifyError("Couldn’t save Spotify access to the Keychain.")
        }
    }

    static func delete() { SecItemDelete(item as CFDictionary) }
}

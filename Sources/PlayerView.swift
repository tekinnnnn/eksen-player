import SwiftUI

private let yellow = Color(red: 0.992, green: 0.863, blue: 0.290)
private let ink = Color(red: 0.114, green: 0.114, blue: 0.106)
private let muted = Color(red: 0.725, green: 0.722, blue: 0.698)

private func avenir(_ weight: String, _ size: CGFloat) -> Font { .custom("AvenirNext-\(weight)", size: size) }

private func strokeMark(_ size: CGFloat) {
    let scale = size / 100
    func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * scale, y: y * scale) }
    let path = NSBezierPath()
    path.lineWidth = 13 * scale
    for degrees in stride(from: -10.0, through: 312, by: 2) {
        let angle = degrees * .pi / 180
        let next = point(50 + 37 * cos(angle), 50 + 37 * sin(angle))
        path.isEmpty ? path.move(to: next) : path.line(to: next)
    }
    path.move(to: point(13, 87))
    path.line(to: point(88, 12))
    path.stroke()
}

func eksenMark(_ size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { _ in
        strokeMark(size)
        return true
    }
    image.isTemplate = true
    return image
}

func menuBarIcon(isPlaying: Bool) -> NSImage {
    guard isPlaying else { return eksenMark(16) }
    return NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
        NSColor(yellow).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).fill()
        NSColor(ink).setStroke()
        NSGraphicsContext.current?.cgContext.translateBy(x: 2.5, y: 2.5)
        strokeMark(13)
        return true
    }
}

private struct AxisCut: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: rect.maxX, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY * 0.56))
            path.addLine(to: CGPoint(x: 0, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

struct PlayerView: View {
    @ObservedObject var radio: Radio
    @ObservedObject var spotify: Spotify

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 0) {
                if spotify.needsSetup { setup } else { ForEach(radio.recent, id: \.self, content: row) }
                footer
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
        }
        .frame(width: 340)
        .background(ink)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        ZStack(alignment: .topLeading) {
            AxisCut().fill(yellow)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(nsImage: eksenMark(34)).accessibilityHidden(true)
                    Spacer()
                    Text("96.2").font(avenir("Heavy", 20))
                }
                .padding(.bottom, 20)
                Text(radio.now?.displayTitle ?? radio.now?.displayArtist ?? "Radyo Eksen")
                    .font(avenir("Heavy", 38))
                    .tracking(-0.8)
                    .lineSpacing(-8)
                    .lineLimit(2)
                    .minimumScaleFactor(0.55)
                    .frame(maxHeight: 84, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                if let now = radio.now, now.title != nil {
                    Text(now.displayArtist).font(avenir("DemiBold", 17)).lineLimit(1).frame(maxWidth: 260, alignment: .leading)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 20)
            .padding(.top, 18)

            HStack(spacing: 8) {
                if let now = radio.now, now.title != nil { heart(now, size: 24, idle: .white) }
                Button(action: radio.toggle) {
                    Image(systemName: radio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(ink)
                        .frame(width: 64, height: 64)
                        .background(.white, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(radio.isPlaying ? "Durdur" : "Çal")
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .frame(height: 296)
    }

    private func row(_ song: Song) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(song.displayTitle ?? song.displayArtist).font(avenir("Bold", 14))
                if song.title != nil { Text(song.displayArtist).font(avenir("Medium", 13)).foregroundStyle(muted) }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Text(song.time ?? "").font(avenir("Medium", 13)).monospacedDigit().foregroundStyle(muted)
            heart(song, size: 16, idle: muted).padding(.trailing, -13).opacity(song.title == nil ? 0 : 1)
        }
        .frame(height: 52)
    }

    private func heart(_ song: Song, size: CGFloat, idle: Color) -> some View {
        let isLiked = spotify.likes[spotify.key(song)] != nil
        return Button { Task { await spotify.toggleLike(song) } } label: {
            Image(systemName: isLiked ? "heart.fill" : "heart")
                .font(.system(size: size))
                .foregroundStyle(isLiked ? yellow : idle)
                .opacity(spotify.pending.contains(spotify.key(song)) ? 0.4 : 1)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(song.title == nil)
        .accessibilityLabel(isLiked ? "Beğenilenlerden çıkar" : "Beğenilenlere ekle")
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Spotify’ı bağla").font(avenir("Bold", 17))
            Link("Spotify Dashboard’da bir uygulama oluştur", destination: URL(string: "https://developer.spotify.com/dashboard")!)
                .foregroundStyle(yellow)
            Text("Redirect URI alanına şunu yaz:")
            Text(Spotify.redirectURI).font(avenir("Bold", 13)).textSelection(.enabled)
            TextField("Client ID", text: $spotify.clientID).textFieldStyle(.roundedBorder)
            HStack {
                Button("Vazgeç") { spotify.needsSetup = false }
                Spacer()
                Button("Bağlan") { Task { await spotify.connect() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(spotify.clientID.isEmpty)
            }
        }
        .font(avenir("Medium", 13))
        .padding(.vertical, 12)
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline) {
            if let message = radio.error ?? spotify.message {
                Text(message).foregroundStyle(yellow).fixedSize(horizontal: false, vertical: true)
            } else if spotify.isConnected {
                Text("Spotify bağlı")
            }
            Spacer()
            if !spotify.isConnected && !spotify.needsSetup {
                Button("Spotify’ı bağla") { Task { await spotify.connect() } }
            }
            Button("Çıkış") { NSApp.terminate(nil) }
        }
        .buttonStyle(.plain)
        .font(avenir("Medium", 12))
        .foregroundStyle(muted)
        .padding(.vertical, 8)
    }
}

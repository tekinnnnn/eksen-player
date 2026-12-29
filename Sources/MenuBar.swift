import Combine
import SwiftUI

private final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private final class StatusView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
final class MenuBar: NSObject, NSWindowDelegate {
    private let radio: Radio
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let icon = NSImageView()
    private let marquee: Marquee
    private let panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private var updates: AnyCancellable?
    private var closedAt = Date.distantPast
    private var topRight = NSPoint.zero

    init(radio: Radio, spotify: Spotify) {
        self.radio = radio
        let height = NSStatusBar.system.thickness
        marquee = Marquee(frame: NSRect(x: 28, y: 0, width: 0, height: height))
        super.init()

        let status = StatusView(frame: NSRect(x: 0, y: 0, width: 26, height: height))
        icon.frame = NSRect(x: 4, y: 0, width: 18, height: height)
        icon.contentTintColor = .labelColor
        status.addSubview(icon)
        status.addSubview(marquee)
        status.autoresizingMask = [.width, .minYMargin, .maxYMargin]
        if let button = item.button {
            status.frame = NSRect(x: 0, y: (button.bounds.height - height) / 2, width: button.bounds.width, height: height)
            button.addSubview(status)
            button.target = self
            button.action = #selector(toggle)
        }

        let content = NSHostingController(rootView: PlayerView(radio: radio, spotify: spotify))
        content.sizingOptions = .preferredContentSize
        content.view.wantsLayer = true
        content.view.layer?.cornerRadius = 14
        content.view.layer?.masksToBounds = true
        panel.contentViewController = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self

        updates = radio.$isPlaying.combineLatest(radio.$now).sink { [weak self] in self?.update(isPlaying: $0, now: $1) }
    }

    private func update(isPlaying: Bool, now: Song?) {
        let song = now.map { [$0.displayTitle, $0.displayArtist].compactMap { $0 }.joined(separator: " – ") } ?? ""
        let width = marquee.show(isPlaying ? song : "")
        icon.image = menuBarIcon(isPlaying: isPlaying)
        item.length = width > 0 ? width + 34 : 26
        item.button?.setAccessibilityLabel(isPlaying ? "Radyo Eksen, çalıyor: \(song)" : "Radyo Eksen, duruyor")
        item.button?.toolTip = song.isEmpty ? "Radyo Eksen" : song
    }

    @objc private func toggle() {
        if panel.isVisible { panel.orderOut(nil); return }
        guard Date().timeIntervalSince(closedAt) > 0.2, let button = item.button, let window = button.window else { return }
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame ?? frame
        let left = min(max(frame.minX, screen.minX + 8), screen.maxX - panel.frame.width - 8)
        topRight = NSPoint(x: left + panel.frame.width, y: frame.minY - 6)
        place()
        panel.makeKeyAndOrderFront(nil)
        Task { await radio.refresh() }
    }

    private func place() {
        panel.setFrameTopLeftPoint(NSPoint(x: topRight.x - panel.frame.width, y: topRight.y))
        panel.invalidateShadow()
    }

    func windowDidResize(_ notification: Notification) {
        if panel.isVisible { place() }
    }

    func windowDidResignKey(_ notification: Notification) {
        guard panel.isVisible else { return }
        closedAt = Date()
        panel.orderOut(nil)
    }
}

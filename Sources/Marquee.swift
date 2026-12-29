import AppKit

final class Marquee: NSView {
    private let maxWidth: CGFloat = 160
    private let gap: CGFloat = 32
    private let fade: CGFloat = 6
    private let font = NSFont.menuBarFont(ofSize: 0)
    private var text = ""
    private var content: CALayer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    func show(_ newText: String) -> CGFloat {
        let width = min(textWidth(newText), maxWidth)
        guard newText != text else { return width }
        let slides = !text.isEmpty && !newText.isEmpty && !reduceMotion
        text = newText
        setFrameSize(NSSize(width: width, height: bounds.height))
        render(sliding: slides)
        return width
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        render(sliding: false)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        render(sliding: false)
    }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func textWidth(_ text: String) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }

    private func render(sliding: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let old = content
        let new = makeContent()
        layer?.addSublayer(new)
        content = new

        guard sliding, let old else { old?.removeFromSuperlayer(); return }
        new.add(slide(from: -bounds.height, to: 0), forKey: "slide")
        CATransaction.setCompletionBlock { old.removeFromSuperlayer() }
        old.add(slide(from: 0, to: bounds.height), forKey: "slide")
    }

    private func slide(from: CGFloat, to: CGFloat) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: "transform.translation.y")
        animation.fromValue = from
        animation.toValue = to
        animation.duration = 0.4
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.fillMode = .forwards
        animation.isRemovedOnCompletion = false
        return animation
    }

    private func makeContent() -> CALayer {
        let container = CALayer()
        container.frame = bounds
        let width = textWidth(text)
        guard width > maxWidth, !reduceMotion else {
            container.addSublayer(label(x: 0, width: bounds.width))
            return container
        }

        let mask = CAGradientLayer()
        mask.frame = bounds
        mask.startPoint = CGPoint(x: 0, y: 0.5)
        mask.endPoint = CGPoint(x: 1, y: 0.5)
        mask.colors = [NSColor.clear, .black, .black, .clear].map(\.cgColor)
        mask.locations = [0, fade / bounds.width, 1 - fade / bounds.width, 1].map { NSNumber(value: Double($0)) }
        container.mask = mask

        let track = CALayer()
        track.frame = bounds
        track.addSublayer(label(x: fade, width: width))
        track.addSublayer(label(x: fade + width + gap, width: width))
        container.addSublayer(track)

        let pause = 2.0
        let travel = Double(width + gap) / 30
        let scroll = CAKeyframeAnimation(keyPath: "transform.translation.x")
        scroll.values = [0, 0, -(width + gap)]
        scroll.keyTimes = [0, NSNumber(value: pause / (pause + travel)), 1]
        scroll.duration = pause + travel
        scroll.repeatCount = .infinity
        scroll.isRemovedOnCompletion = false
        track.add(scroll, forKey: "scroll")
        return container
    }

    private func label(x: CGFloat, width: CGFloat) -> CATextLayer {
        let label = CATextLayer()
        let height = ceil(font.ascender - font.descender)
        label.frame = CGRect(x: x, y: ((bounds.height - height) / 2).rounded(), width: width + 1, height: height)
        label.font = font
        label.fontSize = font.pointSize
        label.string = text
        label.truncationMode = .end
        label.contentsScale = window?.backingScaleFactor ?? 2
        effectiveAppearance.performAsCurrentDrawingAppearance { label.foregroundColor = NSColor.labelColor.cgColor }
        return label
    }
}

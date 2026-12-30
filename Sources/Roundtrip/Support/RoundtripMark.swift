import AppKit

@MainActor
enum RoundtripMark {
    // Broader tips and a wider center gap keep the two directions distinct at 1×.
    static let menuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 17, height: 17), flipped: true) { _ in
            let arrow = NSBezierPath()
            arrow.move(to: CGPoint(x: 2, y: 7.5))
            arrow.curve(to: CGPoint(x: 12, y: 3),
                        controlPoint1: CGPoint(x: 2.5, y: 1.5),
                        controlPoint2: CGPoint(x: 8.5, y: 0))
            arrow.curve(to: CGPoint(x: 11.7, y: 3.6),
                        controlPoint1: CGPoint(x: 12.35, y: 3.3),
                        controlPoint2: CGPoint(x: 12.1, y: 3.75))
            arrow.curve(to: CGPoint(x: 5.5, y: 7.5),
                        controlPoint1: CGPoint(x: 8.7, y: 2.9),
                        controlPoint2: CGPoint(x: 6, y: 4.5))
            arrow.line(to: CGPoint(x: 7, y: 7.5))
            arrow.line(to: CGPoint(x: 3.75, y: 11))
            arrow.line(to: CGPoint(x: 0.5, y: 7.5))
            arrow.close()
            NSColor.black.set()
            arrow.lineWidth = 0.75
            arrow.lineJoinStyle = .round
            arrow.fill()
            arrow.stroke()
            arrow.transform(using: AffineTransform(m11: -1, m12: 0, m21: 0, m22: -1, tX: 17, tY: 17))
            arrow.fill()
            arrow.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()
}

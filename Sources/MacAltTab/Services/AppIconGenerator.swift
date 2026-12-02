import AppKit

public enum AppIconGenerator {
    /// Generates a crisp macOS template menu bar icon (overlapping window cards).
    public static func menuBarIcon(minimal: Bool = false) -> NSImage {
        let size = NSSize(width: 20, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            // Back window card
            let backRect = NSRect(x: 1.5, y: 5.5, width: 11.5, height: 9.5)
            let backPath = NSBezierPath(roundedRect: backRect, xRadius: 2.2, yRadius: 2.2)
            backPath.lineWidth = 1.4
            backPath.stroke()

            // Front overlapping window card
            let frontRect = NSRect(x: 6.5, y: 2.0, width: 12.0, height: 9.5)
            let clearPath = NSBezierPath(roundedRect: frontRect.insetBy(dx: -0.6, dy: -0.6), xRadius: 2.4, yRadius: 2.4)
            NSGraphicsContext.current?.compositingOperation = .clear
            clearPath.fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver

            let frontPath = NSBezierPath(roundedRect: frontRect, xRadius: 2.2, yRadius: 2.2)
            frontPath.lineWidth = 1.5
            frontPath.stroke()

            // Window top bar dots
            if !minimal {
                let barRect = NSRect(x: frontRect.minX + 1.5, y: frontRect.maxY - 3.2, width: frontRect.width - 3.0, height: 1.6)
                NSBezierPath(roundedRect: barRect, xRadius: 0.8, yRadius: 0.8).fill()
            }

            return true
        }
        image.isTemplate = true
        return image
    }

    /// Generates a rich macOS app icon for About window & `.app` bundle.
    public static func appIcon(size: CGFloat = 256) -> NSImage {
        let nsSize = NSSize(width: size, height: size)
        return NSImage(size: nsSize, flipped: false) { rect in
            let inset = rect.insetBy(dx: size * 0.06, dy: size * 0.06)
            let bgPath = NSBezierPath(roundedRect: inset, xRadius: size * 0.22, yRadius: size * 0.22)

            let gradient = NSGradient(colors: [
                NSColor(calibratedRed: 0.14, green: 0.45, blue: 0.98, alpha: 1.0),
                NSColor(calibratedRed: 0.42, green: 0.24, blue: 0.92, alpha: 1.0)
            ])
            gradient?.draw(in: bgPath, angle: -45)

            // Subtle inner highlight
            NSColor.white.withAlphaComponent(0.22).setStroke()
            bgPath.lineWidth = size * 0.015
            bgPath.stroke()

            // Back window card
            let backRect = NSRect(x: size * 0.18, y: size * 0.36, width: size * 0.46, height: size * 0.38)
            let backCard = NSBezierPath(roundedRect: backRect, xRadius: size * 0.06, yRadius: size * 0.06)
            NSColor.white.withAlphaComponent(0.32).setFill()
            backCard.fill()
            NSColor.white.withAlphaComponent(0.6).setStroke()
            backCard.lineWidth = size * 0.015
            backCard.stroke()

            // Front window card
            let frontRect = NSRect(x: size * 0.36, y: size * 0.22, width: size * 0.48, height: size * 0.40)
            let shadow = NSShadow()
            shadow.shadowOffset = NSSize(width: 0, height: -size * 0.03)
            shadow.shadowBlurRadius = size * 0.06
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
            shadow.set()

            let frontCard = NSBezierPath(roundedRect: frontRect, xRadius: size * 0.06, yRadius: size * 0.06)
            NSColor.white.withAlphaComponent(0.95).setFill()
            frontCard.fill()

            NSShadow().set()

            // Traffic light dots
            let dotColors: [NSColor] = [
                NSColor(calibratedRed: 1.0, green: 0.37, blue: 0.34, alpha: 1.0),
                NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.18, alpha: 1.0),
                NSColor(calibratedRed: 0.15, green: 0.79, blue: 0.25, alpha: 1.0)
            ]
            let dotSize = size * 0.036
            for (idx, color) in dotColors.enumerated() {
                color.setFill()
                let dotRect = NSRect(
                    x: frontRect.minX + size * 0.045 + CGFloat(idx) * (dotSize * 1.55),
                    y: frontRect.maxY - size * 0.075,
                    width: dotSize,
                    height: dotSize
                )
                NSBezierPath(ovalIn: dotRect).fill()
            }

            // Command symbol accent inside front window
            let symbol = "⌘⇥" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: size * 0.145, weight: .bold),
                .foregroundColor: NSColor(calibratedRed: 0.22, green: 0.33, blue: 0.88, alpha: 1.0)
            ]
            let textSize = symbol.size(withAttributes: attrs)
            symbol.draw(
                at: NSPoint(
                    x: frontRect.midX - textSize.width / 2,
                    y: frontRect.minY + (frontRect.height - size * 0.09 - textSize.height) / 2
                ),
                withAttributes: attrs
            )

            return true
        }
    }
}

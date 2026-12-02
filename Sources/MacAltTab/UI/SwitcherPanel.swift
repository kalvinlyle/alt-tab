import AppKit
import MacAltTabCore

@MainActor
public final class SwitcherPanel: NSPanel {
    public var allowsKeyStatus: Bool = false

    public init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 320),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        animationBehavior = .none
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .ignoresCycle,
            .transient
        ]
    }

    public override var canBecomeKey: Bool {
        allowsKeyStatus
    }

    public override var canBecomeMain: Bool {
        false
    }

    public func targetScreen(for preference: ShowOnScreen) -> NSScreen {
        switch preference {
        case .activeScreen:
            return NSScreen.main ?? NSScreen.screens.first!
        case .screenWithMouse:
            let mouse = NSEvent.mouseLocation
            return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
                ?? NSScreen.main
                ?? NSScreen.screens.first!
        case .primaryScreen:
            return NSScreen.screens.first ?? NSScreen.main!
        }
    }

    public func positionCentered(size: NSSize, on screen: NSScreen) {
        let visible = screen.visibleFrame
        let clampedW = min(size.width, visible.width - 32)
        let clampedH = min(size.height, visible.height - 48)
        let originX = visible.midX - clampedW / 2
        let originY = visible.midY - clampedH / 2
        setFrame(NSRect(x: originX.rounded(), y: originY.rounded(), width: clampedW.rounded(), height: clampedH.rounded()), display: true)
    }
}

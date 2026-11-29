import Cocoa

// Helper: keeps one small invisible window over the notch area. The system turns on
// "compatibility mode" (screen scaled to fit below the camera) when an app that opts
// in places a window behind the camera housing. Info.plist sets the opt-in.

final class NotchWindow: NSWindow {
    // Borderless windows can still be nudged below the menu bar; keep ours where we put it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

var windows: [NSWindow] = []

func place() {
    windows.forEach { $0.orderOut(nil) }
    windows = []
    for s in NSScreen.screens where s.safeAreaInsets.top > 0 {
        let w: CGFloat = 120, h: CGFloat = 12
        let frame = NSRect(x: s.frame.midX - w / 2, y: s.frame.maxY - h, width: w, height: h)
        let win = NotchWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        win.backgroundColor = NSColor.black.withAlphaComponent(0.01)
        win.isOpaque = false
        win.hasShadow = false
        win.ignoresMouseEvents = true
        win.level = .screenSaver
        win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        win.setFrame(frame, display: true)
        win.orderFrontRegardless()
        windows.append(win)
    }
}

place()
NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                       object: nil, queue: .main) { _ in place() }
app.run()

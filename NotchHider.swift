import Cocoa

// NotchHider controller. The actual notch avoidance comes from a tiny helper app
// (NotchShim) that opts into macOS's "Scale to fit below built-in camera"
// compatibility mode. While the helper runs, macOS moves the menu bar and the
// whole screen below the notch. This app starts/stops the helper.
//   Off    - helper not running
//   Always - helper stays running
//   Hover  - helper starts when the mouse pins to the top edge, stops after the
//            mouse has been away from the top for a moment

enum Behavior: Int { case off, always, hover }

final class NotchHider: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var timer: Timer?
    var behavior: Behavior = Behavior(rawValue: UserDefaults.standard.integer(forKey: "behavior")) ?? .off
    var dwellStart: Date?
    var leaveStart: Date?
    let shimID = "com.subatomic.notchshim"

    var shimApps: [NSRunningApplication] { NSRunningApplication.runningApplications(withBundleIdentifier: shimID) }
    var shimRunning: Bool { !shimApps.isEmpty }

    func applicationDidFinishLaunching(_ n: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let img = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "NotchHider") {
            statusItem.button?.image = img
        } else { statusItem.button?.title = "Notch" }
        rebuildMenu()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        applyBehavior()
    }

    func applicationWillTerminate(_ n: Notification) { stopShim() }

    func rebuildMenu() {
        let m = NSMenu()
        for (b, title) in [(Behavior.off, "Off"), (.always, "Always below notch"), (.hover, "Below notch when mouse at top")] {
            let i = NSMenuItem(title: title, action: #selector(pick(_:)), keyEquivalent: "")
            i.target = self; i.tag = b.rawValue; i.state = (behavior == b) ? .on : .off
            m.addItem(i)
        }
        m.addItem(.separator())
        m.addItem(NSMenuItem(title: "Quit NotchHider", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = m
    }

    @objc func pick(_ s: NSMenuItem) {
        behavior = Behavior(rawValue: s.tag) ?? .off
        UserDefaults.standard.set(behavior.rawValue, forKey: "behavior")
        rebuildMenu()
        applyBehavior()
    }

    func applyBehavior() {
        switch behavior {
        case .off, .hover: stopShim()
        case .always: startShim()
        }
    }

    func startShim() {
        guard !shimRunning else { return }
        let url = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/NotchShim.app")
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: cfg) { _, err in
            if let err = err { NSLog("NotchHider: could not start helper: \(err)") }
        }
    }

    func stopShim() { shimApps.forEach { $0.terminate() } }

    var armed = true            // must move away from the top before triggering again
    var shimStartedAt = Date.distantPast

    func tick() {
        guard behavior == .hover else { return }
        let p = NSEvent.mouseLocation
        let notched = NSScreen.screens.filter { $0.safeAreaInsets.top > 0 }
        if !shimRunning {
            // Full-screen mode.
            // Inclusive bounds: a cursor pinned to the top edge has y == frame.maxY,
            // which NSRect.contains() treats as outside.
            func over(_ s: NSScreen) -> Bool {
                p.x >= s.frame.minX && p.x <= s.frame.maxX && p.y >= s.frame.minY && p.y <= s.frame.maxY + 1
            }
            let atTop = notched.contains { over($0) && p.y >= $0.frame.maxY - 4 }
            let farFromTop = !notched.contains { over($0) && p.y >= $0.frame.maxY - 100 }
            if farFromTop { armed = true }
            if atTop && armed {
                if dwellStart == nil { dwellStart = Date() }
                if Date().timeIntervalSince(dwellStart!) > 0.25 {
                    startShim(); shimStartedAt = Date(); dwellStart = nil; leaveStart = nil
                }
            } else { dwellStart = nil }
        } else {
            // Notch-safe mode. The screen is smaller now, so the cursor can sit in the black
            // border outside every screen frame; count that as "still near the top".
            guard Date().timeIntervalSince(shimStartedAt) > 1.5 else { return }
            func over(_ s: NSScreen) -> Bool {
                p.x >= s.frame.minX && p.x <= s.frame.maxX && p.y >= s.frame.minY && p.y <= s.frame.maxY + 1
            }
            let insideSomeScreen = NSScreen.screens.contains { over($0) }
            let nearTop = !insideSomeScreen ||
                NSScreen.screens.contains { over($0) && p.y >= $0.frame.maxY - 80 }
            if nearTop { leaveStart = nil }
            else {
                if leaveStart == nil { leaveStart = Date() }
                if Date().timeIntervalSince(leaveStart!) > 0.6 { stopShim(); leaveStart = nil; armed = false }
            }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = NotchHider()
app.delegate = delegate
app.run()

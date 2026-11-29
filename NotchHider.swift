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

    var armed = true            // must leave the notch strip before triggering again
    var shimStartedAt = Date.distantPast

    // The built-in (notched) display. Looked up by display ID so it still works while
    // the screen is scaled down by the compatibility mode.
    var builtInScreen: NSScreen? {
        NSScreen.screens.first {
            let id = ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            return CGDisplayIsBuiltin(id) != 0
        }
    }

    func tick() {
        guard behavior == .hover, let s = builtInScreen else { return }
        let p = NSEvent.mouseLocation
        if !shimRunning {
            // Full-size screen. Trigger only while the cursor is in the top strip AND
            // horizontally over the notch (the middle of the menu bar).
            let inset = s.safeAreaInsets.top
            guard inset > 0 else { return }
            let notchMinX = s.frame.minX + (s.auxiliaryTopLeftArea?.width ?? s.frame.width / 2 - 100) - 20
            let notchMaxX = s.frame.maxX - (s.auxiliaryTopRightArea?.width ?? s.frame.width / 2 - 100) + 20
            let inStrip = p.y >= s.frame.maxY - inset && p.y <= s.frame.maxY + 1
            let overNotch = p.x >= notchMinX && p.x <= notchMaxX
            if !(inStrip) { armed = true }
            if inStrip && overNotch && armed {
                if dwellStart == nil { dwellStart = Date() }
                if Date().timeIntervalSince(dwellStart!) > 0.2 {
                    startShim(); shimStartedAt = Date(); dwellStart = nil; leaveStart = nil
                }
            } else { dwellStart = nil }
        } else {
            // Scaled-down screen: the menu bar is now at the top of the smaller frame, and the
            // cursor can also be in the black border above it. Stay on while the cursor is in
            // the menu bar band (or above it); drop back once it leaves the menu bar entirely.
            guard Date().timeIntervalSince(shimStartedAt) > 1.0 else { return }
            let bar = NSStatusBar.system.thickness + 2
            let inMenuBar = p.y >= s.frame.maxY - bar
            if inMenuBar { leaveStart = nil }
            else {
                if leaveStart == nil { leaveStart = Date() }
                if Date().timeIntervalSince(leaveStart!) > 0.25 { stopShim(); leaveStart = nil; armed = false }
            }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = NotchHider()
app.delegate = delegate
app.run()

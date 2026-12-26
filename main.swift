import AppKit
import ServiceManagement
import Sparkle

func fills(_ window: CGRect, _ area: CGRect) -> Bool {
    let tolerance: CGFloat = 12
    return abs(window.minX - area.minX) <= tolerance &&
        abs(window.maxX - area.maxX) <= tolerance &&
        abs(window.minY - area.minY) <= tolerance &&
        abs(window.maxY - area.maxY) <= tolerance
}

final class Corner: NSView {
    var right = false
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.width
        let path = NSBezierPath(rect: bounds)
        path.appendOval(in: NSRect(x: right ? -r : 0, y: 0, width: 2*r, height: 2*r))
        path.windingRule = .evenOdd
        NSColor.black.setFill()
        path.fill()
    }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let defaults = UserDefaults.standard
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    var panels = [(NSScreen, NSPanel)]()
    var timer: Timer?
    var mode: Int { defaults.integer(forKey: "mode") }
    let modes = ["Always On", "Smart", "Off"]
    let radii = [6, 8, 10, 12, 14, 16, 18, 20, 24, 28, 32, 36, 40]

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["radius": 12])
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        rebuild()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for (i, title) in modes.enumerated() {
            let item = menu.addItem(withTitle: title, action: #selector(selectMode(_:)), keyEquivalent: "")
            item.tag = i
            item.target = self
            item.state = i == mode ? .on : .off
        }
        menu.addItem(.separator())
        let sizes = NSMenu()
        menu.addItem(withTitle: "Corner Radius", action: nil, keyEquivalent: "").submenu = sizes
        for radius in radii {
            let item = sizes.addItem(withTitle: "\(radius) pt", action: #selector(resize(_:)), keyEquivalent: "")
            item.tag = radius
            item.target = self
            item.state = radius == defaults.integer(forKey: "radius") ? .on : .off
        }
        let login = menu.addItem(withTitle: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(withTitle: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "").target = updater
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit CornerBlack", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
    }

    @objc func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch { NSAlert(error: error).runModal() }
    }

    @objc func selectMode(_ item: NSMenuItem) {
        defaults.set(item.tag, forKey: "mode")
        rebuild()
    }

    @objc func resize(_ item: NSMenuItem) {
        defaults.set(item.tag, forKey: "radius")
        rebuild()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { rebuild() }

    func rebuild() {
        timer?.invalidate()
        panels.forEach { $0.1.orderOut(nil) }
        panels.removeAll()
        status.button?.image = NSImage(systemSymbolName: mode == 2 ? "rectangle.dashed" : "rectangle.bottomhalf.filled", accessibilityDescription: "CornerBlack")
        status.button?.toolTip = "CornerBlack · " + modes[mode]
        guard mode != 2 else { return }
        let r = CGFloat(defaults.integer(forKey: "radius"))
        for screen in NSScreen.screens {
            for right in [false, true] {
                let frame = screen.frame
                let rect = NSRect(x: right ? frame.maxX-r : frame.minX, y: frame.minY, width: r, height: r)
                let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                panel.isOpaque = false
                panel.backgroundColor = .clear
                panel.hasShadow = false
                panel.ignoresMouseEvents = true
                panel.hidesOnDeactivate = false
                panel.level = .statusBar
                panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                let view = Corner(frame: NSRect(origin: .zero, size: rect.size))
                view.right = right
                panel.contentView = view
                panels.append((screen, panel))
            }
        }
        refresh()
        if mode == 1 {
            timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.refresh() }
        }
    }

    func refresh() {
        guard let top = NSScreen.screens.first?.frame.maxY else { return }
        var frames = [CGRect]()
        if mode == 1 {
            let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            for window in windows {
                guard window[kCGWindowLayer as String] as? Int == 0,
                      (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                      let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                      let rect = CGRect(dictionaryRepresentation: bounds) else { continue }
                frames.append(rect)
            }
        }
        for (screen, panel) in panels {
            let show = mode == 0 || [screen.visibleFrame, screen.frame].contains { area in
                let target = CGRect(x: area.minX, y: top-area.maxY, width: area.width, height: area.height)
                return frames.contains { fills($0, target) }
            }
            if show != panel.isVisible {
                if show { panel.orderFrontRegardless() } else { panel.orderOut(nil) }
            }
        }
    }
}

if CommandLine.arguments.contains("--test") {
    let area = CGRect(x: -1600, y: 32, width: 1600, height: 900)
    precondition(fills(area, area) && fills(area.insetBy(dx: 8, dy: 8), area))
    precondition(!fills(area.offsetBy(dx: 1600, dy: 0), area))
    precondition(!fills(area.insetBy(dx: 400, dy: 0), area))
    exit(0)
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.run()

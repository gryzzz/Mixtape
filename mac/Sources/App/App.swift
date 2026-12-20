import SwiftUI
import AppKit
import ServiceManagement

@main
enum MixtapeMacMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // pas d'icône dans le Dock
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

/// Fenêtre posée au niveau du bureau : au-dessus du fond d'écran, sous toutes tes fenêtres.
final class WallpaperWindow: NSPanel {
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) non utilisé")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Panneau de recherche flottant, au milieu de l'écran, par-dessus tout (comme Spotlight).
final class SearchWindow: NSPanel {
    var onResign: (() -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 680, height: 600),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) non utilisé")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResign?()
    }
}

/// Les clics marchent du premier coup, même quand l'app n'est pas au premier plan.
final class FirstMouseHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var wallpaper: WallpaperWindow?
    private var searchWindow: SearchWindow?
    private var settingsWindow: NSWindow?
    private var hotKey: HotKey?
    private var mouseTimer: Timer?
    private var lastMouse = NSPoint.zero
    private var lastActivity = Date()

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.actions = AppActions(
            openSettings: { [weak self] in self?.showSettings(step: 2) },
            openWelcome: { [weak self] in self?.showSettings(step: 0) },
            applyScreen: { [weak self] in self?.screensChanged() },
            uninstall: { [weak self] in self?.uninstall() },
            relaunch: { [weak self] in self?.relaunch() },
            openSearch: { [weak self] in self?.showSearch() },
            closeSearch: { [weak self] in self?.hideSearch() },
            toggleWallpaper: { [weak self] in self?.toggleWallpaper() },
            openSaverSettings: {
                if let url = URL(string: "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension") {
                    NSWorkspace.shared.open(url)
                }
            },
            toggleLogin: { [weak self] in self?.toggleLogin() },
            quit: { NSApp.terminate(nil) }
        )
        model.launchAtLogin = SMAppService.mainApp.status == .enabled
        model.start()

        setupStatusItem()
        showWallpaper()
        startMouseWatch()
        hotKey = HotKey.optionSpace { [weak self] in self?.toggleSearch() }

        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification,
                                               object: nil)

        // Première fois : écrans d'accueil
        if !UserDefaults.standard.bool(forKey: "onboardingDone") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showSettings(step: 0) }
        }

        // Nouvelle version ? (au lancement, puis toutes les 6 heures)
        model.checkForUpdate()
        let updateTimer = Timer(timeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.checkForUpdate() }
        }
        RunLoop.main.add(updateTimer, forMode: .common)
    }

    // MARK: Fond d'écran

    private var targetScreen: NSScreen? {
        let screens = NSScreen.screens
        let i = model.screenIndex
        return i >= 0 && i < screens.count ? screens[i] : screens.first
    }

    private func showWallpaper() {
        guard let screen = targetScreen else { return }
        let window = wallpaper ?? WallpaperWindow(screen: screen)
        if wallpaper == nil {
            window.contentView = FirstMouseHostingView(rootView: AnyView(WallpaperView().environment(model)))
            wallpaper = window
        }
        window.setFrame(screen.frame, display: true)
        updateInsets(for: screen)
        window.orderFrontRegardless()
        model.wallpaperVisible = true
    }

    private func toggleWallpaper() {
        if wallpaper?.isVisible == true {
            wallpaper?.orderOut(nil)
            model.wallpaperVisible = false
        } else {
            showWallpaper()
        }
    }

    private func updateInsets(for screen: NSScreen) {
        let full = screen.frame, visible = screen.visibleFrame
        model.insets = EdgeInsets(
            top: full.maxY - visible.maxY,
            leading: visible.minX - full.minX,
            bottom: visible.minY - full.minY,
            trailing: full.maxX - visible.maxX
        )
    }

    @objc private func screensChanged() {
        guard let screen = targetScreen, let window = wallpaper else { return }
        window.setFrame(screen.frame, display: true)
        updateInsets(for: screen)
    }

    /// Montre les commandes quand la souris bouge sur le bureau, les cache sinon.
    private func startMouseWatch() {
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkMouse() }
        }
        RunLoop.main.add(t, forMode: .common)
        mouseTimer = t
    }

    private func checkMouse() {
        guard let window = wallpaper, window.isVisible else { return }
        let point = NSEvent.mouseLocation
        let moved = point != lastMouse
        lastMouse = point
        let overDesktop = NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0) == window.windowNumber

        if moved && overDesktop {
            lastActivity = Date()
            if !model.controlsVisible { model.controlsVisible = true }
        } else if model.controlsVisible, Date().timeIntervalSince(lastActivity) > 4 {
            model.controlsVisible = false
        }
    }

    // MARK: Recherche (⌥ + Espace)

    private func toggleSearch() {
        if searchWindow?.isVisible == true { hideSearch() } else { showSearch() }
    }

    private func showSearch() {
        popover?.performClose(nil)
        let window = searchWindow ?? makeSearchWindow()
        searchWindow = window
        if let screen = NSScreen.main ?? targetScreen {
            let frame = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: frame.midX - 340, y: frame.midY - 260))
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func hideSearch() {
        searchWindow?.orderOut(nil)
    }

    private func makeSearchWindow() -> SearchWindow {
        let window = SearchWindow()
        let root = SearchView()
            .environment(model)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.black.opacity(0.35)))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(.white.opacity(0.14)))
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .environment(\.colorScheme, .dark)
        window.contentView = FirstMouseHostingView(rootView: AnyView(root))
        window.onResign = { [weak window] in window?.orderOut(nil) }
        return window
    }

    // MARK: Barre des menus (mini-lecteur)

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "music.note.tv", accessibilityDescription: "Mixtape Mac")
        item.button?.target = self
        item.button?.action = #selector(togglePopover(_:))
        statusItem = item

        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.appearance = NSAppearance(named: .darkAqua)
        let controller = NSHostingController(rootView: MiniPlayerView().environment(model))
        controller.sizingOptions = .preferredContentSize
        pop.contentViewController = controller
        pop.contentSize = NSSize(width: 340, height: 700)
        popover = pop
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let pop = popover, let button = statusItem?.button else { return }
        if pop.isShown {
            pop.performClose(sender)
        } else {
            pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            pop.contentViewController?.view.window?.makeKey()
        }
    }

    private func toggleLogin() {
        let service = SMAppService.mainApp
        if service.status == .enabled {
            try? service.unregister()
        } else {
            try? service.register()
        }
        model.launchAtLogin = service.status == .enabled
    }

    // MARK: Réglages

    func showSettings(step: Int) {
        popover?.performClose(nil)
        settingsWindow?.close()
        settingsWindow = nil
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 680),
                                  styleMask: [.titled, .closable],
                                  backing: .buffered, defer: false)
            window.title = "Mixtape Mac"
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .darkAqua)
            let host = NSHostingView(rootView: SettingsView(startStep: step, onClose: { [weak window] in window?.close() })
                .environment(model))
            window.contentView = host
            window.setContentSize(host.fittingSize)
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Relancer, désinstaller

    private func relaunch() {
        let path = Bundle.main.bundlePath
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; open \"$0\"", path]
        try? task.run()
        NSApp.terminate(nil)
    }

    private func uninstall() {
        popover?.performClose(nil)
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Mixtape"
        alert.informativeText = T("Désinstaller Mixtape ? L'app, l'économiseur d'écran et tes réglages seront supprimés.")
        alert.addButton(withTitle: T("Désinstaller"))
        alert.addButton(withTitle: T("Annuler"))
        alert.alertStyle = .warning
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        try? SMAppService.mainApp.unregister()
        let saver = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Screen Savers/Mixtape.saver")
        var trash: [URL] = [Bundle.main.bundleURL]
        if FileManager.default.fileExists(atPath: saver.path) { trash.append(saver) }
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        NSWorkspace.shared.recycle(trash) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}

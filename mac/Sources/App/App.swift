import SwiftUI
import AppKit
import ServiceManagement

#if !MIXTAPE_TESTS
@main
#endif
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
    private var lyricsWindow: LyricsPanelWindow?
    private var settingsWindow: NSWindow?
    private var preferencesWindow: NSWindow?
    private var retroWindow: NSWindow?
    private var hotKey: HotKey?
    /// ⌃⌥⌘ ← / → : paroles du titre en cours 0,1 s plus tard / plus tôt
    private var nudgeKeys: [HotKey] = []
    private var mouseTimer: Timer?
    private var lastMouse = NSPoint.zero
    private var lastActivity = Date()

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.actions = AppActions(
            openPreferences: { [weak self] in self?.showPreferences(tab: 0) },
            runUpdater: { [weak self] path in self?.runUpdater(dmgPath: path) },
            openSettings: { [weak self] in self?.showPreferences(tab: 1) },
            openWelcome: { [weak self] in self?.showSettings(step: 0) },
            applyScreen: { [weak self] in self?.screensChanged() },
            uninstall: { [weak self] in self?.uninstall() },
            relaunch: { [weak self] in self?.relaunch() },
            openSearch: { [weak self] in self?.showSearch() },
            openRetro: { [weak self] in self?.showRetro() },
            closeSearch: { [weak self] in self?.hideSearch() },
            toggleLyrics: { [weak self] in self?.toggleLyricsPanel() },
            toggleWallpaper: { [weak self] in self?.toggleWallpaper() },
            toggleFullScreen: { [weak self] in self?.toggleFullScreen() },
            openSaverSettings: {
                if let url = URL(string: "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension") {
                    NSWorkspace.shared.open(url)
                }
            },
            toggleLogin: { [weak self] in self?.toggleLogin() },
            quit: { NSApp.terminate(nil) }
        )
        model.launchAtLogin = SMAppService.mainApp.status == .enabled
        model.onEconomyChange = { [weak self] paused in self?.setFrozen(paused) }
        model.start()

        setupStatusItem()
        showWallpaper()
        startMouseWatch()
        hotKey = HotKey.optionSpace { [weak self] in self?.toggleSearch() }
        nudgeKeys = [
            HotKey.lyricsNudge(forward: true) { [weak self] in self?.model.nudgeLyrics(0.1) },
            HotKey.lyricsNudge(forward: false) { [weak self] in self?.model.nudgeLyrics(-0.1) },
            HotKey.fullScreen { [weak self] in self?.toggleFullScreen() },
            HotKey.lyricsPanel { [weak self] in self?.toggleLyricsPanel() },
        ]

        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification,
                                               object: nil)

        // Ouverte depuis l'image disque (ou un dossier temporaire de macOS) : ni mise à jour, ni ouverture au démarrage
        if InstallPlace.needsMove(path: Bundle.main.bundlePath,
                                  installed: FileManager.default.fileExists(atPath: "/Applications/Mixtape Mac.app")) {
            askToMove()
        }

        // Première fois : écrans d'accueil
        if !UserDefaults.standard.bool(forKey: "onboardingDone") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showSettings(step: 0) }
        }

        // Nouvelle version ? (au lancement, puis toutes les heures et à la sortie de veille)
        UpdateNotifier.shared.install = { [weak self] in
            guard let self else { return }
            // l'avancement (ou l'erreur) se voit dans les réglages
            self.showPreferences(tab: 3)
            self.model.installUpdate()
        }
        UpdateNotifier.shared.fallback = { [weak self] text in self?.model.showToast(text) }
        UpdateNotifier.shared.start(ask: UserDefaults.standard.bool(forKey: "onboardingDone"))
        model.checkForUpdate()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wokeUp),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        let updateTimer = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.checkForUpdate() }
        }
        RunLoop.main.add(updateTimer, forMode: .common)
    }

    private func askToMove() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = T("Mets d'abord Mixtape dans tes Applications")
        alert.informativeText = T("Glisse l'icône Mixtape Mac dans le dossier Applications, puis ouvre-la de là. Sinon elle ne pourra ni se mettre à jour, ni s'ouvrir au démarrage du Mac.")
        alert.addButton(withTitle: T("Quitter"))
        alert.addButton(withTitle: T("Continuer"))
        if alert.runModal() == .alertFirstButtonReturn { NSApp.terminate(nil) }
    }

    @objc private func wokeUp() {
        // le Wi-Fi met quelques secondes à revenir
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.model.checkForUpdate() }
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
            NotificationCenter.default.addObserver(self, selector: #selector(occlusionChanged),
                                                   name: NSWindow.didChangeOcclusionStateNotification,
                                                   object: window)
        }
        window.setFrame(screen.frame, display: true)
        updateInsets(for: screen)
        window.orderFrontRegardless()
        model.wallpaperVisible = true
    }

    /// Mode économie : le bureau est-il visible ? (fenêtres par-dessus, app en plein écran…)
    @objc private func occlusionChanged() {
        guard let window = wallpaper else { return }
        model.setDesktopHidden(!window.occlusionState.contains(.visible))
    }

    /// Fige toutes les animations Core Animation de la scène (et les relance ensuite).
    private func setFrozen(_ frozen: Bool) {
        guard let layer = wallpaper?.contentView?.layer else { return }
        if frozen {
            guard layer.speed != 0 else { return }
            let t = layer.convertTime(CACurrentMediaTime(), from: nil)
            layer.speed = 0
            layer.timeOffset = t
        } else {
            guard layer.speed == 0 else { return }
            let pausedAt = layer.timeOffset
            layer.speed = 1
            layer.timeOffset = 0
            layer.beginTime = 0
            layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - pausedAt
        }
    }

    private func toggleWallpaper() {
        exitFullScreen()   // sinon le Dock et la barre des menus resteraient cachés
        if wallpaper?.isVisible == true {
            wallpaper?.orderOut(nil)
            model.wallpaperVisible = false
        } else {
            showWallpaper()
        }
    }

    // MARK: Plein écran

    private var fullScreenMonitors: [Any] = []

    /// Plein écran : la scène passe par-dessus les fenêtres, la barre des menus et le Dock.
    /// On sort avec Échap, ⌃⌥⌘F, un double-clic, ou en passant à une autre app.
    func toggleFullScreen() {
        if model.fullScreen { exitFullScreen() } else { enterFullScreen() }
    }

    private func enterFullScreen() {
        if wallpaper?.isVisible != true { showWallpaper() }
        guard let window = wallpaper, let screen = targetScreen else { return }
        popover?.performClose(nil)
        model.fullScreen = true
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.setFrame(screen.frame, display: true)
        model.insets = EdgeInsets(top: 24, leading: 0, bottom: 24, trailing: 0)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]

        if let keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            if event.keyCode == 53 { self?.exitFullScreen(); return nil }   // Échap
            return event
        }) { fullScreenMonitors.append(keys) }
        if let clicks = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown, handler: { [weak self] event in
            if event.clickCount == 2 { self?.exitFullScreen(); return nil }
            return event
        }) { fullScreenMonitors.append(clicks) }
        NotificationCenter.default.addObserver(self, selector: #selector(appResigned),
                                               name: NSApplication.didResignActiveNotification, object: nil)
        model.showToast(T("Plein écran : Échap pour sortir"))
    }

    @objc private func appResigned() {
        if model.fullScreen { exitFullScreen() }
    }

    private func exitFullScreen() {
        guard model.fullScreen else { return }
        model.fullScreen = false
        fullScreenMonitors.forEach { NSEvent.removeMonitor($0) }
        fullScreenMonitors = []
        NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: nil)
        NSApp.presentationOptions = []
        guard let window = wallpaper else { return }
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        if let screen = targetScreen {
            window.setFrame(screen.frame, display: true)
            updateInsets(for: screen)
        }
        window.orderFrontRegardless()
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
        if model.fullScreen { return }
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
        let overDesktop = moved && NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0) == window.windowNumber

        if overDesktop {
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
        // toutes les sources : la fenêtre cherche dans Spotify ou dans Apple Music, et lance les titres likés
        let window = searchWindow ?? makeSearchWindow()
        searchWindow = window
        // en plein écran Mixtape passe par-dessus tout : la recherche doit passer encore au-dessus
        window.level = model.fullScreen ? NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1) : .floating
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

    // MARK: Toutes les paroles

    private func toggleLyricsPanel() {
        popover?.performClose(nil)
        if let open = lyricsWindow { open.close(); return }
        // en plein écran Mixtape passe par-dessus tout : la fenêtre resterait cachée derrière
        if model.fullScreen { exitFullScreen() }
        let window = LyricsPanelWindow()
        window.contentView = FirstMouseHostingView(rootView: AnyView(
            LyricsPanelView(state: window.state).environment(model)))
        lyricsWindow = window
        model.lyricsPanelOpen = true
        releaseOnClose(window)
        // sans activer Mixtape : on continue à taper dans son app
        window.orderFrontRegardless()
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
            // coupée dans les Réglages Système : macOS veut que ce soit réactivé là-bas
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        }
        model.launchAtLogin = service.status == .enabled
    }

    // MARK: Réglages

    func showSettings(step: Int) {
        popover?.performClose(nil)
        exitFullScreen()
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
            releaseOnClose(window)
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Une fenêtre fermée garderait son contenu en vie : l'aperçu des réglages (paroles, fond animé)
    /// continuerait à tourner sans être vu.
    private func releaseOnClose(_ window: NSWindow) {
        NotificationCenter.default.addObserver(self, selector: #selector(settingsClosed(_:)),
                                               name: NSWindow.willCloseNotification, object: window)
    }

    @objc private func settingsClosed(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: window)
        if preferencesWindow === window { preferencesWindow = nil }
        if settingsWindow === window {
            settingsWindow = nil
            finishWelcome()
        }
        if retroWindow === window { retroWindow = nil }
        if lyricsWindow === window {
            lyricsWindow = nil
            model.lyricsPanelOpen = false
        }
        // après la fermeture : le bouton « Fermer » est peut-être encore en train de répondre
        DispatchQueue.main.async { window.contentView = nil }
    }

    /// Accueil fermé (bouton ou croix) : il ne revient plus à chaque lancement.
    private func finishWelcome() {
        guard !UserDefaults.standard.bool(forKey: "onboardingDone") else { return }
        UserDefaults.standard.set(true, forKey: "onboardingDone")
        // la démo lancée depuis l'accueil cacherait la vraie musique
        if model.player.demo, !CommandLine.arguments.contains("--demo") { model.setDemo(false) }
    }

    // MARK: Réglages (onglets + aperçu)

    func showPreferences(tab: Int) {
        popover?.performClose(nil)
        exitFullScreen()   // sinon la fenêtre s'ouvrirait cachée derrière la scène
        preferencesWindow?.close()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 640),
                              styleMask: [.titled, .closable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = T("Réglages") + " — Mixtape"
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = NSHostingView(rootView: PreferencesView(tab: tab).environment(model))
        window.center()
        preferencesWindow = window
        releaseOnClose(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: Ta rétro

    private func showRetro() {
        popover?.performClose(nil)
        if model.fullScreen { exitFullScreen() }
        retroWindow?.close()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 670),
                              styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.title = T("Ta rétro") + " — Mixtape"
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        let host = NSHostingView(rootView: RetroView().environment(model))
        window.contentView = host
        window.setContentSize(host.fittingSize)
        window.center()
        retroWindow = window
        releaseOnClose(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: Mise à jour en 1 clic

    /// Lance un petit script qui attend la fermeture de l'app, remplace l'app et l'économiseur, puis la rouvre.
    private func runUpdater(dmgPath: String) {
        let script = """
        #!/bin/bash
        PID="$1"; DMG="$2"; APP="$3"
        while kill -0 "$PID" 2>/dev/null; do sleep 0.3; done
        MNT="$(mktemp -d)"
        hdiutil attach "$DMG" -nobrowse -quiet -mountpoint "$MNT" || { open "$APP"; exit 1; }
        # copie complète d'abord : disque plein ou dossier protégé, l'ancienne version reste en place
        rm -rf "$APP.new"
        if ! cp -R "$MNT/Mixtape Mac.app" "$APP.new"; then
          rm -rf "$APP.new"; hdiutil detach "$MNT" -quiet; open "$APP"; exit 1
        fi
        rm -rf "$APP"
        mv "$APP.new" "$APP"
        mkdir -p "$HOME/Library/Screen Savers"
        rm -rf "$HOME/Library/Screen Savers/Mixtape.saver"
        cp -R "$MNT/Économiseur Mixtape.saver" "$HOME/Library/Screen Savers/Mixtape.saver"
        xattr -dr com.apple.quarantine "$APP" "$HOME/Library/Screen Savers/Mixtape.saver" 2>/dev/null
        hdiutil detach "$MNT" -quiet
        rm -f "$DMG"
        killall legacyScreenSaver 2>/dev/null
        open "$APP"
        """
        let scriptURL = FileManager.default.temporaryDirectory.appendingPathComponent("mixtape-update.sh")
        do {
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/bin/bash")
            task.arguments = [scriptURL.path, "\(ProcessInfo.processInfo.processIdentifier)", dmgPath, Bundle.main.bundlePath]
            try task.run()
            NSApp.terminate(nil)
        } catch {
            model.updateState = .failed(T("Installation impossible : ") + error.localizedDescription)
        }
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
        // l'historique de la rétro part aussi (dans la corbeille)
        model.listening.stop()
        if FileManager.default.fileExists(atPath: ListeningLog.folder.path) { trash.append(ListeningLog.folder) }
        if FileManager.default.fileExists(atPath: LyricsDisk.folder.path) { trash.append(LyricsDisk.folder) }
        // extraits de clips téléchargés (jusqu'à 300 Mo) ; les vidéos de l'utilisateur ne sont pas touchées
        if FileManager.default.fileExists(atPath: MusicVideoStore.folder.path) { trash.append(MusicVideoStore.folder) }
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        NSWorkspace.shared.recycle(trash) { _, error in
            let problem = error?.localizedDescription
            DispatchQueue.main.async {
                if let problem {
                    // l'app n'a pas pu aller à la corbeille (droits…) : on le dit au lieu de disparaître
                    let alert = NSAlert()
                    alert.messageText = "Mixtape"
                    alert.informativeText = problem
                    alert.runModal()
                }
                NSApp.terminate(nil)
            }
        }
    }
}

/// D'où l'app a-t-elle été ouverte ? (logique pure, testée)
enum InstallPlace {
    /// Vrai sur l'image disque, ou dans la copie temporaire que macOS fait d'une app téléchargée et jamais déplacée.
    static func needsMove(path: String, installed: Bool) -> Bool {
        path.hasPrefix("/Volumes/") || (path.contains("/AppTranslocation/") && !installed)
    }
}

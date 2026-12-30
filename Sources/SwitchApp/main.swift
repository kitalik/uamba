import AppKit
import Carbon
import ServiceManagement
import SwitchKit

let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Switcher"
/// Другие переключатели: вдвоём они исправляли бы друг за другом. Второй — прежняя личная сборка этой же программы.
let rivalIDs = ["tech.caramba.switcher", "local.layout-switcher"]
let site = "https://github.com/kitalik/uamba"

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let bar = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store = UserDefaults.standard
    private var layouts = Layouts()
    private var engine: Interceptor?
    private var trusted = false
    private var front: NSRunningApplication?
    private var timer: Timer?
    private var awake: NSObjectProtocol?
    private lazy var welcome = makeWelcome()
    private var welcomeUsed = false       // не создавать окно тем, кому оно не понадобилось

    /// Здесь латиница, похожая на кашу, — обычное дело.
    private let codeApps = ["com.apple.Terminal", "com.googlecode.iterm2", "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92",
                            "dev.warp.Warp-Stable", "com.mitchellh.ghostty", "net.kovidgoyal.kitty", "org.alacritty", "dev.zed.Zed", "com.sublimetext.4",
                            "com.microsoft.rdc.macos", "com.utmapp.UTM", "com.parallels.desktop.console"]
    private let browsers: Set<String> = ["com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "com.microsoft.edgemac", "company.thebrowser.Browser",
                                         "com.brave.Browser", "com.operasoftware.Opera", "com.vivaldi.Vivaldi", "com.apple.Spotlight"]

    private var rival: NSRunningApplication? {
        rivalIDs.lazy.filter { $0 != Bundle.main.bundleIdentifier }.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0) }.first { !$0.isTerminated }
    }
    private var ui: UILang { debugLang ?? store.string(forKey: "menuLanguage").flatMap(UILang.init) ?? .system() }
    private var debugLang: UILang?
    private var t: Strings { Strings.all[ui]! }

    func applicationDidFinishLaunching(_ n: Notification) {
        store.register(defaults: ["autoFix": true, "fixRuUk": true])
        let menu = NSMenu(); menu.delegate = self; menu.autoenablesItems = false; bar.menu = menu
        front = NSWorkspace.shared.frontmostApplication
        rebuild()

        let d = DistributedNotificationCenter.default(), w = NSWorkspace.shared.notificationCenter
        d.addObserver(self, selector: #selector(layoutChanged), name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, suspensionBehavior: .deliverImmediately)
        d.addObserver(self, selector: #selector(layoutsEdited), name: NSNotification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String), object: nil, suspensionBehavior: .deliverImmediately)
        w.addObserver(self, selector: #selector(appActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        for x in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didWakeNotification] {
            w.addObserver(self, selector: #selector(refresh), name: x, object: nil)
        }
        #if DEBUG   // проверка меню без запроса доступа: печатает пункты и выходит
        if let dir = ProcessInfo.processInfo.environment["UAMBA_SHOTS"] { shots(dir); return }
        refresh()
        print("язык системы:", UILang.system(), "| de:", UILang.system(["de-DE", "uk-UA"]), "| uk:", UILang.system(["uk-UA"]), "| ru:", UILang.system(["ru-UA", "en"]), "| пусто:", UILang.system([]))
        print("значок:", bar.button?.title ?? "-", "| тусклый:", bar.button?.appearsDisabled ?? false)
        for l in UILang.allCases {
            debugLang = l; menuNeedsUpdate(menu); print("[\(l)]")
            menu.items.forEach { print($0.isSeparatorItem ? "  ———" : "  \($0.state == .on ? "✓" : " ") \($0.title)\($0.isEnabled ? "" : "  (надпись)")\($0.submenu.map { " ▸ " + $0.items.filter { !$0.isSeparatorItem }.map { ($0.state == .on ? "✓" : "") + $0.title }.joined(separator: ", ") } ?? "")") }
        }
        exit(0)
        #else
        // Без этого macOS усыпляет фоновую программу, и первые буквы после паузы могут запаздывать.
        awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "перехват клавиш")
        // macOS не сообщает о выданном или отозванном доступе, поэтому проверяем сами.
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        refresh()
        // macOS вносит программу в список доступа сама, как только та спросит о нём, поэтому её отдельное окно не нужно.
        if let s = step, s != .ready, !(isRival(s) && store.bool(forKey: "welcomed")) { showWelcome(s) }
        #endif
    }
    /// Программу открыли ещё раз из «Программ»: показать, что она работает или чего ей не хватает.
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { refresh(); if let s = step { showWelcome(s) }; return false }

    private func rebuild() {
        engine?.stop(); engine = nil
        layouts = Layouts()
        guard layouts.items.count > 1, let r = Bundle.main.resourceURL, let det = Detector(resources: r, maps: layouts.maps) else { return }
        let e = Interceptor(typist: Typist(detector: det, current: layouts.current() ?? layouts.order[0], order: layouts.order))
        e.selectLayout = { [weak self] l in self?.layouts.select(l) }
        e.onLanguage = { [weak self] _ in self?.draw() }
        // Какой из двух кириллических языков был последним, помним и между запусками.
        if e.typist.current == .en, let l = store.string(forKey: "cyrillic").flatMap(Lang.init), layouts.order.contains(l) { e.typist.lastCyrillic = l }
        e.selectedText = Focus.selectedText
        e.hasInlineSuggestion = { [weak self] in
            guard let self, let id = self.front?.bundleIdentifier, self.browsers.contains(id) else { return false }
            return Focus.hasSelection()
        }
        engine = e
        applySettings()
    }
    private func applySettings() {
        engine?.autoFix = store.bool(forKey: "autoFix")
        engine?.typist.fixRuUk = store.bool(forKey: "fixRuUk")
        engine?.excluded = isExcluded(front?.bundleIdentifier)
    }
    private func isExcluded(_ id: String?) -> Bool {
        guard let id else { return false }
        return (store.dictionary(forKey: "apps")?[id] as? Bool) ?? (codeApps.contains(id) || id.hasPrefix("com.jetbrains."))
    }

    @objc private func refresh() {
        let ok = AXIsProcessTrusted()
        if !ok, trusted { engine?.stop() }
        trusted = ok
        let ready = ok && rival == nil && layouts.current() != nil && engine?.start() == true
        if let e = engine, e.paused == ready { e.paused = !ready }
        engine?.keepAlive()
        if let l = layouts.current() { engine?.systemLayout(l) }   // сверка: что думаем мы и что включено на самом деле
        draw()
    }
    @objc private func layoutChanged() {
        if let l = layouts.current() { engine?.systemLayout(l) }
        refresh()
    }
    @objc private func layoutsEdited() { if Layouts().items.map(\.id) != layouts.items.map(\.id) { rebuild(); refresh() } }
    @objc private func appActivated(_ n: Notification) {
        front = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        engine?.excluded = isExcluded(front?.bundleIdentifier)
        draw()
    }

    private var problem: String? {
        if layouts.items.count < 2 { return t.needLayouts }
        if engine == nil { return t.noData }
        if !trusted { return t.needAccess }
        if let r = rival { return t.rival.with(r.localizedName ?? "?") }
        if layouts.current() == nil { return t.otherLayout }
        return nil
    }
    // MARK: окно первого запуска

    private func isRival(_ s: Step) -> Bool { if case .rival = s { true } else { false } }
    private var step: Step? {
        let path = Bundle.main.bundlePath
        if path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") { return .move }
        if layouts.items.count < 2 { return .layouts }
        if engine == nil { return nil }
        if !trusted { return .access }
        if let r = rival { return .rival(r.localizedName ?? "?") }
        return .ready
    }
    private func showWelcome(_ s: Step) { welcomeUsed = true; welcome.model.t = t; welcome.model.rivalIcon = rival?.icon; welcome.show(s) }
    private func makeWelcome() -> WelcomeWindow {
        let w = WelcomeWindow(t)
        w.poll = { [weak self] in self?.refresh() }
        w.onReady = { [weak self] in self?.startDemo() }
        w.model.setLogin = { [weak self] _ in self?.toggleLogin() }
        w.model.action = { [weak self] in
            guard let self else { return }
            switch self.welcome.model.step {
            case .move: self.quit()
            case .layouts: NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!); self.welcome.stepAside()
            case .access: self.openAccess(); self.welcome.stepAside()
            case .rival: self.quitRival()
            case .ready: self.welcome.close()
            }
        }
        return w
    }
    /// Проба прямо в окне: включаем английскую раскладку и ждём слово, которое в ней выглядит кашей.
    private func startDemo() {
        store.set(true, forKey: "welcomed")
        welcome.model.login = SMAppService.mainApp.status == .enabled
        let l: Lang = layouts.order.contains(.uk) && !(ui == .ru && layouts.order.contains(.ru)) ? .uk : .ru, want = l == .uk ? "привіт" : "привет"
        guard let en = layouts.maps[.en], let m = layouts.maps[l] else { welcome.model.demo = nil; return }
        welcome.model.demo = (en.text(want.compactMap { m.stroke($0) }), want)
        engine?.prepare(.en, expecting: l)
    }

    private func draw() {
        if welcomeUsed, welcome.isVisible, let s = step { welcome.model.t = t; if isRival(s) { welcome.model.rivalIcon = rival?.icon }; welcome.update(s) }
        let badge = problem == nil ? (engine?.typist.current ?? .en).badge : (layouts.current()?.badge ?? "··")
        if bar.button?.title != badge {
            bar.button?.title = badge
            if let l = engine?.typist.current, l.isCyrillic { store.set(l.rawValue, forKey: "cyrillic") }
        }
        bar.button?.appearsDisabled = problem != nil
        bar.button?.toolTip = problem ?? appName
    }

    // MARK: меню

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ t: String, _ a: Selector? = nil, on: Bool = false) {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; i.isEnabled = a != nil; i.state = on ? .on : .off; m.addItem(i)
        }
        add(problem ?? t.works.with(appName))
        if !trusted { add(t.openAccess, #selector(openAccess)) }
        if let r = rival { add(t.quitRival.with(r.localizedName ?? "?"), #selector(quitRival)) }
        m.addItem(.separator())
        add(t.auto, #selector(toggleAuto), on: store.bool(forKey: "autoFix"))
        if layouts.order.contains(.ru), layouts.order.contains(.uk) { add(t.ruUk, #selector(toggleRuUk), on: store.bool(forKey: "fixRuUk")) }
        if let f = front, let n = f.localizedName, f.bundleIdentifier != nil { add(t.skipApp.with(n), #selector(toggleApp), on: isExcluded(f.bundleIdentifier)) }
        m.addItem(.separator())
        add(t.hintOption); add(t.hintUndo); add(t.hintShift)
        m.addItem(.separator())
        add(t.login, #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        let pick = NSMenuItem(title: t.language, action: nil, keyEquivalent: ""), sub = NSMenu(), chosen = store.string(forKey: "menuLanguage")
        for (title, code) in [(t.asSystem, nil)] + UILang.allCases.map({ ($0.name, $0.rawValue as String?) }) {
            let i = NSMenuItem(title: title, action: #selector(setLanguage), keyEquivalent: ""); i.target = self; i.representedObject = code; i.state = code == chosen ? .on : .off; sub.addItem(i)
        }
        pick.submenu = sub; m.addItem(pick)
        add(t.updates.with(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"), #selector(openUpdates))
        add(t.thanks, #selector(openSite))
        add(t.quit, #selector(quit))
    }
    @objc private func setLanguage(_ i: NSMenuItem) { store.set(i.representedObject as? String, forKey: "menuLanguage"); draw() }
    /// Сама программа в сеть не выходит: страницу открывает браузер, и только по этому нажатию.
    @objc private func openSite() { NSWorkspace.shared.open(URL(string: ["en": site + "#say-thanks", "uk": site + "/blob/main/README.uk.md#подякувати", "ru": site + "/blob/main/README.ru.md#сказать-спасибо"][ui.rawValue]!.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed.union(["#"]))!)!) }
    @objc private func openUpdates() { NSWorkspace.shared.open(URL(string: site + "/releases/latest")!) }
    @objc private func openAccess() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) }
    @objc private func quitRival() { rival?.terminate() }
    @objc private func toggleAuto() { store.set(!store.bool(forKey: "autoFix"), forKey: "autoFix"); applySettings() }
    @objc private func toggleRuUk() { store.set(!store.bool(forKey: "fixRuUk"), forKey: "fixRuUk"); applySettings() }
    @objc private func toggleApp() {
        guard let id = front?.bundleIdentifier else { return }
        var d = store.dictionary(forKey: "apps") ?? [:]; d[id] = !isExcluded(id); store.set(d, forKey: "apps"); applySettings()
    }
    @objc private func toggleLogin() {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
        catch { let a = NSAlert(error: error); NSApp.activate(ignoringOtherApps: true); a.runModal() }
        welcome.model.login = SMAppService.mainApp.status == .enabled
    }
    @objc private func quit() { NSApp.terminate(nil) }
}

#if DEBUG
extension AppDelegate {
    /// Снимает окно во всех состояниях и набирает в нём пробное слово. Система, раскладка и чужие окна не затрагиваются.
    func shots(_ dir: String) {
        let w = welcome, win = w.window
        w.model.rivalIcon = NSWorkspace.shared.icon(for: .application)
        win.appearance = NSAppearance(named: .aqua); win.alphaValue = 0; win.ignoresMouseEvents = true; win.orderFrontRegardless()
        func wait(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }
        func shot(_ name: String) {
            wait(0.35)
            let v = win.contentView!, b = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
            v.cacheDisplay(in: v.bounds, to: b)
            try? b.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
        }
        // Окну без фокуса система не подставляет символ клавиши Backspace, поэтому даём его сами.
        func send(_ c: CGEvent) {
            guard let n = NSEvent(cgEvent: c) else { return }
            guard n.keyCode == 51 else { win.sendEvent(n); return }
            win.sendEvent(NSEvent.keyEvent(with: n.type, location: .zero, modifierFlags: [], timestamp: n.timestamp, windowNumber: win.windowNumber, context: nil,
                                           characters: "\u{7f}", charactersIgnoringModifiers: "\u{7f}", isARepeat: false, keyCode: 51)!)
        }
        for l in UILang.allCases {
            debugLang = l; w.model.t = t
            for (n, s) in [("move", Step.move), ("layouts", .layouts), ("access", .access), ("rival", .rival("Caramba Switcher"))] { w.model.asked = false; w.model.step = s; shot("\(l)-\(n)") }
            w.model.step = .access; w.model.asked = true; shot("\(l)-wait"); w.model.asked = false
            guard let e = engine else { print("нет движка"); exit(1) }
            e.selectLayout = { _ in }; e.paused = false; w.model.typed = ""; startDemo(); w.model.step = .ready
            // Как в жизни: окно вышло вперёд, и система сообщает об этом уже после подготовки пробы.
            appActivated(Notification(name: NSWorkspace.didActivateApplicationNotification, object: nil, userInfo: [NSWorkspace.applicationUserInfoKey: NSRunningApplication.current]))
            shot("\(l)-ready")
            let want = w.model.demo!.get, m = layouts.maps[l == .ru ? .ru : .uk]!
            for c in want {
                let k = m.stroke(c)!, ev = CGEvent(keyboardEventSource: nil, virtualKey: k.key, keyDown: true)!, u = Array(layouts.maps[e.typist.current]!.text(k).utf16)
                ev.flags = []; ev.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u)
                if e.handle(.keyDown, ev, post: send) { send(ev) }
                wait(0.12); print(w.model.typed, terminator: " ")
            }
            print("→", w.model.demo!.type, "=", w.model.typed, w.model.typed == want && w.model.solved ? "ВЕРНО" : "ОШИБКА"); shot("\(l)-solved")
        }
        win.appearance = NSAppearance(named: .darkAqua)
        w.model.step = .access; shot("dark-access"); w.model.step = .ready; shot("dark-solved")
        exit(0)
    }
}
#endif

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()

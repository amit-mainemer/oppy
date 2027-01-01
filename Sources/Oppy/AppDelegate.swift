import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = AppController.shared
    private let settings = AppSettings.shared
    private var panel: OverlayPanel!
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var setupWindow: NSWindow?
    private var wakeItem: NSMenuItem!
    private var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildPanel()
        buildStatusItem()
        bind()
        controller.startWakeWord()
        controller.greet()
        if !UserDefaults.standard.bool(forKey: K.Keys.didSetup) {
            showSetup(from: SetupStep(rawValue: UserDefaults.standard.integer(forKey: K.Keys.setupStep)) ?? .welcome)
        }
        if settings.sttEngine == .localWhisper {
            Task { _ = try? await WhisperServer.shared.ensureRunning() }
        }
    }

    func applicationWillTerminate(_ note: Notification) {
        WhisperServer.shared.stop()
    }

    private func buildPanel() {
        let host = NSHostingView(rootView: AnyView(EmptyView()))
        panel = OverlayPanel(content: host)
        let actions = OverlayActions(openSettings: { [weak self] in self?.openSettings() },
                                     hide: { [weak self] in self?.toggleRobot() },
                                     quit: { NSApp.terminate(nil) })
        host.rootView = AnyView(OverlayView(controller: controller, settings: settings, panel: panel, actions: actions))
        panel.orderFrontRegardless()
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "cloud.fill", accessibilityDescription: K.appName)
        let menu = NSMenu()
        menu.addItem(item("Talk", #selector(talk)))
        menu.addItem(item("Stop", #selector(stop)))
        menu.addItem(item("Type a command", #selector(typeCommand)))
        wakeItem = item("Listen for “Hey Oppy”", #selector(toggleWake))
        menu.addItem(wakeItem)
        menu.addItem(.separator())
        menu.addItem(item("Show / Hide Robot", #selector(toggleRobot)))
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(item("Run Setup Again…", #selector(openSetup)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Oppy", #selector(quit), key: "q"))
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    private func bind() {
        settings.$hotkey.sink { [weak self] preset in self?.registerHotkeys(preset) }.store(in: &bag)
        // @Published fires before the value is stored, so act on the next runloop turn.
        settings.$wakeEnabled.receive(on: DispatchQueue.main).sink { [weak self] on in
            self?.wakeItem.state = on ? .on : .off
            self?.controller.syncWake()
            if on { Task { await self?.controller.requestWakeAccess() } }
        }.store(in: &bag)
        for (name, locked) in [("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false)] {
            DistributedNotificationCenter.default().publisher(for: Notification.Name(name))
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.controller.suspendWake(locked) }.store(in: &bag)
        }
        // A dragged robot returns to the top center whenever it wakes or the displays change.
        controller.$mood.removeDuplicates().filter { $0 == .listening }
            .sink { [weak self] _ in self?.panel.moveToTopCenter() }.store(in: &bag)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.panel.moveToTopCenter() }.store(in: &bag)
        controller.$typing.removeDuplicates().sink { [weak self] typing in
            guard let panel = self?.panel else { return }
            if typing {
                panel.moveToTopCenter()
                panel.orderFrontRegardless()
                panel.makeKey()
            } else if panel.isKeyWindow {
                panel.resignKey()
                panel.orderFrontRegardless()
            }
        }.store(in: &bag)
    }

    private func registerHotkeys(_ preset: HotkeyPreset) {
        HotKeys.shared.register(K.HotKeyID.talk, keyCode: HotkeyPreset.keyCode, modifiers: preset.modifiers) { [weak self] in
            self?.talk()
        }
        HotKeys.shared.register(K.HotKeyID.type, keyCode: HotkeyPreset.keyCode, modifiers: preset.typeModifiers) { [weak self] in
            self?.typeCommand()
        }
    }

    @objc private func talk() {
        if !panel.isVisible { panel.orderFrontRegardless() }
        controller.primaryAction()
    }

    @objc private func stop() { controller.cancel() }

    @objc private func typeCommand() {
        if !panel.isVisible { panel.orderFrontRegardless() }
        controller.startTyping()
    }

    @objc private func toggleRobot() {
        if panel.isVisible { return panel.orderOut(nil) }
        panel.moveToTopCenter()
        panel.orderFrontRegardless()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleWake() { settings.wakeEnabled.toggle() }

    @objc func openSettings() {
        if settingsWindow == nil {
            let root = SettingsView(settings: settings, runSetup: { [weak self] in self?.openSetup() })
            settingsWindow = window("\(K.appName) Settings", K.Window.settings, root)
        }
        present(settingsWindow)
    }

    @objc func openSetup() { showSetup(from: .welcome) }

    private func showSetup(from step: SetupStep) {
        setupWindow?.close()
        setupWindow = window("Set Up \(K.appName)", K.Window.setup, SetupView(settings: settings, step: step) { [weak self] in
            UserDefaults.standard.set(true, forKey: K.Keys.didSetup)
            self?.setupWindow?.close()
            self?.controller.syncWake()
            self?.controller.greet()
        })
        present(setupWindow)
    }

    private func window<V: View>(_ title: String, _ size: CGSize, _ root: V) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        w.title = title
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: root)
        w.center()
        return w
    }

    private func present(_ w: NSWindow?) {
        NSApp.activate(ignoringOtherApps: true)
        w?.makeKeyAndOrderFront(nil)
    }
}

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
    private var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildPanel()
        buildStatusItem()
        bind()
        if !UserDefaults.standard.bool(forKey: K.Keys.didOnboard) {
            UserDefaults.standard.set(true, forKey: K.Keys.didOnboard)
            openSettings()
        }
        controller.greet()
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
        menu.addItem(item("Type a command", #selector(typeCommand)))
        menu.addItem(.separator())
        menu.addItem(item("Show / Hide Robot", #selector(toggleRobot)))
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(.separator())
        menu.addItem(item("Quit WallE", #selector(quit), key: "q"))
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    private func bind() {
        settings.$hotkey.sink { [weak self] preset in self?.registerHotkeys(preset) }.store(in: &bag)
        controller.$typing.removeDuplicates().sink { [weak self] typing in
            guard let panel = self?.panel else { return }
            if typing {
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

    @objc private func typeCommand() {
        if !panel.isVisible { panel.orderFrontRegardless() }
        controller.startTyping()
    }

    @objc private func toggleRobot() {
        panel.isVisible ? panel.orderOut(nil) : panel.orderFrontRegardless()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    @objc func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 470),
                             styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "\(K.appName) Settings"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(settings: settings))
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

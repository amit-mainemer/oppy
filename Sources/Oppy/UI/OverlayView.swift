import SwiftUI

struct OverlayActions {
    var openSettings: () -> Void
    var hide: () -> Void
    var quit: () -> Void
}

struct OverlayView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var settings: AppSettings
    @ObservedObject private var usage = UsageMeter.shared
    weak var panel: OverlayPanel?
    let actions: OverlayActions

    @State private var dragStart: (mouse: NSPoint, origin: NSPoint)?
    @State private var dragged = false

    private var showBubble: Bool {
        controller.typing || controller.confirmText != nil || controller.bubble != nil
    }

    var body: some View {
        VStack(spacing: 4) {
            RobotView(controller: controller, scale: settings.robotScale)
                .contentShape(Rectangle())
                .gesture(drag)
                .contextMenu { menu }
                .help("Click to talk · drag to move · right-click for menu")
            if showBubble {
                BubbleView(controller: controller)
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top)))
            }
            Spacer(minLength: 0)
        }
        .animation(.easeOut(duration: 0.18), value: showBubble)
        .padding(6)
        .frame(width: K.Panel.width, height: K.Panel.height, alignment: .top)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard let panel else { return }
                let mouse = NSEvent.mouseLocation
                if dragStart == nil { dragStart = (mouse, panel.frame.origin) }
                guard let start = dragStart else { return }
                let dx = mouse.x - start.mouse.x, dy = mouse.y - start.mouse.y
                if dragged || hypot(dx, dy) > 3 {
                    dragged = true
                    panel.setFrameOrigin(NSPoint(x: start.origin.x + dx, y: start.origin.y + dy))
                }
            }
            .onEnded { _ in
                if !dragged { controller.primaryAction() }
                dragStart = nil
                dragged = false
            }
    }

    @ViewBuilder private var menu: some View {
        Button("Talk (\(settings.hotkey.label))") { controller.primaryAction() }
        if controller.mood.wantsEscape { Button("Stop") { controller.cancel() } }
        Button("Type a command (\(settings.hotkey.typeLabel))") { controller.startTyping() }
        Toggle("Listen for “Hey Oppy”", isOn: $settings.wakeEnabled)
        Divider()
        Button("Settings…", action: actions.openSettings)
        Text(usage.label)
        Button("Show today's transcript") {
            let store = MemoryStore.shared
            Task { await store.transcript.open(earlier: store.today.isEmpty ? "" : MemoryStore.describe(store.today)) }
        }
        Button("Reset position") { panel?.moveToTopCenter() }
        Button("Hide Oppy", action: actions.hide)
        Divider()
        Button("Quit Oppy", action: actions.quit)
    }
}

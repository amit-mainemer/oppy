import SwiftUI

struct BubbleView: View {
    @ObservedObject var controller: AppController
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let heard = controller.heard {
                Text("“\(heard)”")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }
            if controller.typing {
                input
            } else if let action = controller.confirmText {
                confirm(action)
            } else if let text = controller.bubble {
                Text(text)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.07).opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.12)))
        .frame(maxWidth: K.Panel.bubbleMaxWidth, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var input: some View {
        TextField("Tell WallE what to do…", text: $controller.draft)
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(.white)
            .frame(width: 240)
            .focused($focused)
            .onSubmit { controller.submitTyped() }
            .onExitCommand { controller.typing = false }
            .onAppear { DispatchQueue.main.async { focused = true } }
    }

    private func confirm(_ action: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Allow this?")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(RobotSprite.Palette.ask)
            Text(action)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(5)
            HStack(spacing: 8) {
                Button("Deny") { controller.answerConfirm(false) }
                Button("Allow") { controller.answerConfirm(true) }
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.small)
        }
    }
}

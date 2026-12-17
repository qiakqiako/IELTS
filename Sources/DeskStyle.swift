import AppKit
import SwiftUI

enum DeskColor {
    static let canvas = rgb(0xF7F5F5)
    static let surface = Color.white
    static let line = rgb(0xE2DADB)
    static let ink = rgb(0x252228)
    static let muted = rgb(0x625A61)
    static let accent = rgb(0xAD1934)
    static let onAccent = Color.white
    static let tinted = rgb(0xFAEDF0)
    static let warning = rgb(0x8F1830)
    static let warningBackground = rgb(0xF9D6DC)
    static let sidebar = rgb(0x252229)
    static let sidebarText = rgb(0xE4DCE1)
    static let sidebarAccent = rgb(0xEF7286)

    private static func rgb(_ value: UInt32) -> Color {
        Color(
            red: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255,
            blue: CGFloat(value & 255) / 255
        )
    }
}

struct DeskButton: ButtonStyle {
    enum Appearance { case primary, secondary, quiet }

    var appearance: Appearance = .secondary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, appearance == .quiet ? 8 : 13)
            .frame(minHeight: 35)
            .foregroundStyle(appearance == .primary ? DeskColor.onAccent : DeskColor.accent)
            .background {
                shape.fill(background)
                    .overlay { shape.fill(DeskColor.ink.opacity(configuration.isPressed ? 0.08 : 0)) }
            }
            .overlay {
                if appearance == .secondary { shape.strokeBorder(DeskColor.line, lineWidth: 1) }
            }
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.46)
    }

    private var background: Color {
        switch appearance {
        case .primary: DeskColor.accent
        case .secondary: DeskColor.surface
        case .quiet: .clear
        }
    }
}

struct SurfaceBorder: ViewModifier {
    var radius: CGFloat = 12

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        content
            .background(DeskColor.surface, in: shape)
            .overlay { shape.strokeBorder(DeskColor.line, lineWidth: 1).allowsHitTesting(false) }
    }
}

struct TaskIcon: View {
    let kind: TaskKind
    var size: CGFloat = 42

    var body: some View {
        Image(systemName: kind.symbol)
            .font(.system(size: size * 0.44, weight: .medium))
            .foregroundStyle(DeskColor.accent)
            .frame(width: size, height: size)
            .background(DeskColor.tinted, in: RoundedRectangle(cornerRadius: size * 0.23))
            .accessibilityHidden(true)
    }
}

struct ClockDisplay: View {
    let practice: Practice
    var large = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = practice.secondsRemaining(at: context.date)
            let time = String(format: "%02d:%02d", remaining / 60, remaining % 60)
            let atRisk = remaining <= 300
            Label {
                Text(time)
                    .font(.system(size: large ? 21 : 14, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
            } icon: {
                Image(systemName: "clock")
                    .font(.system(size: large ? 15 : 12, weight: .semibold))
            }
            .foregroundStyle(atRisk ? DeskColor.warning : DeskColor.accent)
            .padding(.horizontal, large ? 13 : 5)
            .padding(.vertical, large ? 7 : 3)
            .background(atRisk ? DeskColor.warningBackground : DeskColor.tinted, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel("Time remaining")
            .accessibilityValue(time)
        }
    }
}

struct PlainEditor: NSViewRepresentable {
    @Binding var text: String
    var editable = true
    var fontSize: CGFloat = 16
    var inset: NSSize = NSSize(width: 16, height: 13)
    var label: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        guard let view = scroll.documentView as? NSTextView else { return scroll }
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        view.drawsBackground = false
        view.isRichText = false
        view.isEditable = editable
        view.isSelectable = true
        view.importsGraphics = false
        view.allowsUndo = true
        view.isContinuousSpellCheckingEnabled = false
        view.isGrammarCheckingEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextCompletionEnabled = false
        view.isAutomaticLinkDetectionEnabled = false
        view.isAutomaticDataDetectionEnabled = false
        if #available(macOS 14, *) { view.inlinePredictionType = .no }
        if #available(macOS 15, *) {
            view.writingToolsBehavior = .none
            view.mathExpressionCompletionType = .no
        }
        view.textContainerInset = inset
        view.textContainer?.lineFragmentPadding = 0
        view.font = .systemFont(ofSize: fontSize)
        view.textColor = NSColor(DeskColor.ink)
        view.insertionPointColor = NSColor(DeskColor.accent)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        view.defaultParagraphStyle = paragraph
        view.string = text
        view.setSelectedRange(NSRange(location: editable ? text.utf16.count : 0, length: 0))
        view.setAccessibilityLabel(label)
        view.delegate = context.coordinator
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.editor = self
        guard let view = scroll.documentView as? NSTextView else { return }
        view.isEditable = editable
        if view.string != text && (!view.hasMarkedText() || !editable) {
            let caret = min(view.selectedRange().location, text.utf16.count)
            view.string = text
            view.setSelectedRange(NSRange(location: caret, length: 0))
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var editor: PlainEditor

        init(_ editor: PlainEditor) { self.editor = editor }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView, editor.editable, view.string != editor.text else { return }
            editor.text = view.string
        }
    }
}

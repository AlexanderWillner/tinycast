import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor
@Observable
final class DictationDisplayState {
    enum Phase { case listening, transcribing }
    var phase: Phase = .listening
    var levels = [Float](repeating: 0, count: DictationSpectrum.barCount)
    var preview = ""
}

private struct DictationWaveform: View {
    let levels: [Float]
    let processing: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.dictationWaveGap) {
            ForEach(levels.indices, id: \.self) { index in
                let emphasis =
                    processing
                    ? Double(levels[index])
                    : min(1, Double(min(index, levels.count - 1 - index)) / 3)
                Capsule()
                    .fill(Theme.Colors.textPrimary.opacity(0.4 + 0.6 * emphasis))
                    .frame(
                        width: Theme.Size.dictationWaveBar,
                        height: 3 + (processing ? 9 : 25) * CGFloat(levels[index]))
            }
        }
        .animation(.easeOut(duration: 0.06), value: levels)
    }
}

private struct DictationListeningWave: View {
    let levels: [Float]

    var body: some View {
        DictationWaveform(
            levels: levels.enumerated().map { index, level in
                let edge = min(1, Float(min(index, levels.count - 1 - index)) / 4)
                let taper = edge * edge * (3 - 2 * edge)
                return level * (0.2 + 0.8 * taper)
            }, processing: false)
    }
}

private struct DictationProcessingWave: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let progress =
                timeline.date.timeIntervalSince(startedAt)
                .truncatingRemainder(dividingBy: 1.2) / 1.2
            let center = (reduceMotion ? 0.5 : progress) * 28 - 4
            DictationWaveform(
                levels: (0..<DictationSpectrum.barCount).map { index in
                    Float(max(0, 1 - abs(Double(index) - center) / 4))
                }, processing: true)
        }
    }
}

private struct DictationCompactView: View {
    let state: DictationDisplayState

    var body: some View {
        Group {
            if state.phase == .listening {
                DictationListeningWave(levels: state.levels)
                    .accessibilityLabel("Dictation listening")
            } else {
                DictationProcessingWave()
                    .accessibilityLabel("Transcribing dictation")
            }
        }
        .frame(width: Theme.Size.dictationPanel.width, height: Theme.Size.dictationPanel.height)
    }
}

private struct DictationPreviewView: View {
    let state: DictationDisplayState

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.lg) {
            Group {
                if state.phase == .listening {
                    DictationListeningWave(levels: state.levels)
                } else {
                    DictationProcessingWave()
                }
            }
            .fixedSize()
            .accessibilityHidden(true)
            Text(state.preview)
                .font(Theme.Typography.rowTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(2)
                .truncationMode(.head)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Theme.Spacing.xxl)
        .frame(width: Theme.Size.dictationPreview.width, height: Theme.Size.dictationPreview.height)
        .accessibilityElement(children: .combine)
    }
}

private struct DictationPanelView: View {
    let state: DictationDisplayState
    let onPreviewVisibility: (Bool) -> Void

    var body: some View {
        Group {
            if state.preview.isEmpty {
                DictationCompactView(state: state)
            } else {
                DictationPreviewView(state: state)
            }
        }
        .glassEffect(.regular, in: .capsule)
        .onChange(of: state.preview.isEmpty, initial: true) { _, empty in
            onPreviewVisibility(!empty)
        }
    }
}

private final class DictationPanel: NSPanel, AnimatedPanel {
    var onAccept: (() -> Void)?
    var onCancel: (() -> Void)?

    init(content: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Theme.Size.dictationPanel),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        contentView = content
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        followMotion()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, !event.isARepeat {
            switch Int(event.keyCode) {
            case kVK_Return, kVK_ANSI_KeypadEnter: onAccept?(); return
            case kVK_Escape: onCancel?(); return
            default: break
            }
        }
        super.sendEvent(event)
    }
}

@MainActor
protocol DictationPanelPresenting: AnyObject {
    var state: DictationDisplayState { get }
    var onAccept: (() -> Void)? { get set }
    var onCancel: (() -> Void)? { get set }

    func show()
    func close()
}

@MainActor
final class DictationPanelController: DictationPanelPresenting {
    let state = DictationDisplayState()
    private var panel: DictationPanel?
    var onAccept: (() -> Void)?
    var onCancel: (() -> Void)?

    func show() {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let frame = screen?.visibleFrame else { return }
        state.phase = .listening
        state.levels = [Float](repeating: 0, count: DictationSpectrum.barCount)
        state.preview = ""
        let panel =
            panel
            ?? DictationPanel(
                content: NSHostingView(
                    rootView: DictationPanelView(state: state) { [weak self] visible in
                        self?.resize(previewVisible: visible)
                    }.motionScope()))
        panel.onAccept = onAccept
        panel.onCancel = onCancel
        self.panel = panel
        let size = Theme.Size.dictationPanel
        panel.setFrame(
            NSRect(
                x: frame.midX - size.width / 2,
                y: frame.minY + frame.height * 0.1 - size.height / 2,
                width: size.width, height: size.height),
            display: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
        state.preview = ""
    }

    private func resize(previewVisible: Bool) {
        guard let panel else { return }
        let size = previewVisible ? Theme.Size.dictationPreview : Theme.Size.dictationPanel
        guard panel.frame.size != size else { return }
        let frame = panel.frame
        panel.setFrame(
            NSRect(
                x: frame.midX - size.width / 2, y: frame.minY, width: size.width, height: size.height),
            display: true)
    }
}

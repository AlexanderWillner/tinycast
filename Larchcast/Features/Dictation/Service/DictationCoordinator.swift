import AVFoundation
import AppKit
import DictationCore

@MainActor
@Observable
final class DictationCoordinator {
    typealias Transcribe = @MainActor ([Float], DictationModel, String?) async throws -> String
    typealias CleanUp =
        @MainActor (
            _ transcript: String, _ level: DictationCleanup, _ onDelta: @MainActor (String) -> Void
        ) async throws -> String

    private enum Phase { case idle, starting, listening, transcribing, stopping }

    private let settings: AppSettings
    private let hotKeys: HotKeyManager
    let models: DictationModelStore
    private let capture: any DictationCapturing
    private let audioDucker: any DictationAudioDucking
    private let cues: DictationCueRunner
    private let panel: any DictationPanelPresenting
    private let injector: TextInjector
    private let transcribe: Transcribe
    private let cleanUp: CleanUp
    private let currentTarget: @MainActor () -> InjectionTarget?
    private let copyText: @MainActor (String) -> Void
    private let recoverText: @MainActor (String) -> Void
    private let wait: @MainActor (Duration) async throws -> Void
    private let showMessage: (String, DialogTone) -> Void
    private let confirmEnable: () async -> Bool
    private let askAI: (String) -> Void
    @ObservationIgnored private var phase: Phase = .idle
    @ObservationIgnored private var token = UUID()
    @ObservationIgnored private var enableTask: Task<Void, Never>?
    @ObservationIgnored private(set) var startTask: Task<Void, Never>?
    @ObservationIgnored private(set) var transcriptionTask: Task<Void, Never>?
    @ObservationIgnored private var liveTask: Task<Void, Never>?
    @ObservationIgnored private var liveOffset = 0
    @ObservationIgnored private var liveText = ""
    @ObservationIgnored private var livePasted = false
    @ObservationIgnored private var livePastes = false
    @ObservationIgnored private var livePreviews = false
    @ObservationIgnored private var liveInsertion = false
    @ObservationIgnored private var sessionPastes = false
    @ObservationIgnored private var liveDeliveryFailed = false
    @ObservationIgnored private(set) var stopTask: Task<Void, Never>?
    @ObservationIgnored private(set) var cueTask: Task<Void, Never>?
    @ObservationIgnored private var pendingStartCue: UUID?
    @ObservationIgnored private var finishWhenStarted = false
    @ObservationIgnored private var target: InjectionTarget?
    /// The field a mic button is dictating into; nil for a shortcut's session.
    private(set) var field: DictationField?

    init(
        settings: AppSettings, hotKeys: HotKeyManager, models: DictationModelStore,
        injector: TextInjector, audioDucker: any DictationAudioDucking,
        capture: any DictationCapturing = DictationCapture(),
        cues: DictationCueRunner = DictationCueRunner(),
        panel: any DictationPanelPresenting = DictationPanelController(),
        transcribe: Transcribe? = nil,
        cleanUp: @escaping CleanUp = { text, _, _ in text },
        currentTarget: @escaping @MainActor () -> InjectionTarget? = InjectionTarget.current,
        copyText: @escaping @MainActor (String) -> Void = { _ = Paster.copyPlainText($0) },
        recoverText: @escaping @MainActor (String) -> Void = { Paster.copyString($0) },
        wait: @escaping @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        confirmEnable: @escaping () async -> Bool,
        showMessage: @escaping (String, DialogTone) -> Void,
        askAI: @escaping (String) -> Void = { _ in }
    ) {
        self.settings = settings
        self.hotKeys = hotKeys
        self.models = models
        self.injector = injector
        self.audioDucker = audioDucker
        self.capture = capture
        self.cues = cues
        self.panel = panel
        self.transcribe = transcribe ?? models.transcribe
        self.cleanUp = cleanUp
        self.currentTarget = currentTarget
        self.copyText = copyText
        self.recoverText = recoverText
        self.wait = wait
        self.confirmEnable = confirmEnable
        self.showMessage = showMessage
        self.askAI = askAI
        panel.onAccept = { [weak self] in self?.accept() }
        panel.onCancel = { [weak self] in self?.cancel() }
        capture.onLevels = { [weak self] in
            guard let self else { return }
            panel.state.levels = $0
            if pendingStartCue == token { playStartCue() }
        }
        capture.onLimit = { [weak self] in self?.accept() }
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != settings.dictationEnabled else { return }
        guard enabled else {
            settings.dictationEnabled = false
            enableTask?.cancel()
            cancel()
            return
        }
        guard enableTask == nil else { return }
        NSApp.activate()
        enableTask = Task { [weak self] in
            guard let self else { return }
            defer { enableTask = nil }
            guard await confirmEnable(), !Task.isCancelled else { return }
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            guard !Task.isCancelled else { return }
            guard granted else {
                showMessage(
                    String(localized: "Allow Larchcast to use the microphone in System Settings"), .danger)
                return
            }
            settings.dictationEnabled = true
            if settings.dictationDestination.pastes { Permissions.ensureAccessibility() }
        }
    }

    func downloadModel(_ model: DictationModel) async {
        do { try await models.download(model) } catch is CancellationError {
        } catch let error as URLError where error.code == .cancelled {
        } catch { showMessage(error.localizedDescription, .danger) }
    }

    func removeModel(_ model: DictationModel) async {
        do { try await models.delete(model) } catch { showMessage(error.localizedDescription, .danger) }
    }

    var holdShortcutIssue: String? {
        guard let binding = hotKeys.binding(for: .dictation) else { return nil }
        guard binding.shortcut != nil || binding.holdKey != nil else {
            return String(localized: "Record a single modifier or a key combination for hold to talk.")
        }
        if let owner = hotKeys.conflictOwner(of: binding, excluding: .dictation) {
            return String(localized: "This shortcut is also used by \(owner). Record another shortcut.")
        }
        return nil
    }

    func pressed() {
        guard settings.dictationEnabled else { return }
        if phase == .stopping { return }
        if settings.dictationMode == .pushToTalk,
            hotKeys.binding(for: .dictation)?.shortcut == nil,
            hotKeys.binding(for: .dictation)?.holdKey == nil
        {
            showMessage(
                String(localized: "Hold to talk needs a key combination or a single modifier"), .danger)
            return
        }
        if phase != .idle {
            if settings.dictationMode == .toggle { finish() }
            return
        }
        begin(target: currentTarget())
    }

    var isEnabled: Bool { settings.dictationEnabled }
    var hasModel: Bool { models.isInstalled(settings.dictationModel) }

    /// A field's own mic: click to start and click to finish, whatever the shortcut's mode or focus.
    func toggle(into editor: any InjectableTextView) {
        guard settings.dictationEnabled, phase != .stopping else { return }
        guard phase == .idle else {
            if field?.editor == ObjectIdentifier(editor) { finish() }
            return
        }
        field = DictationField(editor: ObjectIdentifier(editor))
        begin(target: .ownEditor(editor))
    }

    private func finish() {
        if phase == .starting {
            finishWhenStarted = true
        } else {
            accept()
        }
    }

    private func begin(target: InjectionTarget?) {
        guard models.isInstalled(settings.dictationModel) else {
            field = nil
            showMessage(String(localized: "Download the dictation model in Settings first"), .danger)
            return
        }
        token = UUID()
        let current = token
        phase = .starting
        finishWhenStarted = false
        liveOffset = 0
        liveText = ""
        livePasted = false
        liveDeliveryFailed = false
        sessionPastes = field == nil ? settings.dictationDestination.pastes : true
        liveInsertion = settings.dictationLiveInsertion
        livePastes = sessionPastes && liveInsertion
        livePreviews = settings.dictationLivePreview
        panel.state.preview = ""
        self.target = target
        pendingStartCue = settings.dictationPlaysSounds ? current : nil
        if pendingStartCue == nil { audioDucker.begin() }
        startTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await capture.start(microphoneID: settings.dictationMicrophone)
                guard token == current, settings.dictationEnabled else {
                    _ = await capture.stop()
                    return
                }
                phase = .listening
                panel.show()
                startLiveTranscription(token: current)
                if finishWhenStarted { accept() }
            } catch {
                guard token == current else { return }
                reset()
                showMessage(error.localizedDescription, .danger)
            }
        }
    }

    /// A Bluetooth headset's output resumes up to a quarter second after the first samples.
    private static let bluetoothSettle = Duration.milliseconds(500)

    private func playStartCue() {
        pendingStartCue = nil
        let current = token
        cueTask = Task { [weak self] in
            guard let self else { return }
            if capture.isBluetooth { try? await wait(Self.bluetoothSettle) }
            guard token == current, phase == .starting || phase == .listening else { return }
            cues.play(.start)
            audioDucker.begin()
        }
    }

    func released() {
        guard settings.dictationMode == .pushToTalk else { return }
        if phase == .starting { finishWhenStarted = true }
        if phase == .listening { accept() }
    }

    func accept() {
        guard phase == .listening else { return }
        phase = .transcribing
        panel.state.phase = .transcribing
        field?.isTranscribing = true
        if settings.dictationPlaysSounds {
            audioDucker.restoreImmediately()
            cues.play(.stop)
        } else {
            audioDucker.end()
        }
        // A cancelled chunk keeps its audio: the final pass starts at liveOffset, losing nothing.
        let pendingLive = liveTask
        liveTask = nil
        pendingLive?.cancel()
        let current = token
        let model = settings.dictationModel
        let language = settings.dictationLanguage
        let destination = field == nil ? settings.dictationDestination : .paste
        let target = self.target
        transcriptionTask = Task { [weak self] in
            guard let self else { return }
            await pendingLive?.value
            let samples = await capture.stop()
            // Queued chunks land first: reset would drop them, and the remainder spaces after them.
            if !liveText.isEmpty { await injector.drain() }
            guard token == current else { return }
            let tail = liveOffset < samples.count ? Array(samples[liveOffset...]) : []
            let short = tail.count < 1_600
            var tailText = ""
            if !short {
                do {
                    let transcript = try await transcribe(tail, model, language)
                    guard token == current else { return }
                    let context = tailContext(target: target, destination: destination)
                    tailText = DictationTextFormatter.format(
                        transcript, context: context,
                        adaptCapitalization: settings.dictationAdaptsCapitalization)
                } catch {
                    guard token == current else { return }
                    let recovered = liveText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if destination == .askAI, !recovered.isEmpty {
                        recoverText(recovered)
                        reset(cancelTranscription: false)
                        showMessage(
                            String(
                                localized:
                                    "Couldn't transcribe the rest. Recognized text was copied to the clipboard."
                            ), .danger)
                    } else {
                        showMessage(error.localizedDescription, .danger)
                        if livePasted || !liveText.isEmpty {
                            await finish(
                                assembled: liveText, tail: "", destination: destination,
                                target: target, token: current, allowCleanup: false)
                        } else {
                            reset(cancelTranscription: false)
                        }
                    }
                    return
                }
            }
            guard token == current else { return }
            if liveText.isEmpty, tailText.isEmpty {
                reset(cancelTranscription: false)
                if short {
                    showMessage(String(localized: "No speech was recorded"), .danger)
                }
                return
            }
            await finish(
                assembled: liveText + tailText, tail: tailText, destination: destination,
                target: target, token: current)
        }
    }

    private func finish(
        assembled: String, tail: String, destination: DictationDestination,
        target: InjectionTarget?, token current: UUID, allowCleanup: Bool = true
    ) async {
        let livePasted = self.livePasted
        if destination == .askAI {
            let question = assembled.trimmingCharacters(in: .whitespacesAndNewlines)
            guard settings.aiEnabled else {
                reset(cancelTranscription: false)
                showMessage(String(localized: "Turn on AI to dictate questions"), .danger)
                return
            }
            guard !question.isEmpty else {
                reset(cancelTranscription: false)
                return
            }
            panel.close()
            askAI(question)
            reset(cancelTranscription: false)
            return
        }
        var cleanedText: String?
        if !livePasted, allowCleanup, !liveInsertion, settings.dictationCleanup != .off {
            let raw = assembled.trimmingCharacters(in: .whitespacesAndNewlines)
            if !settings.aiEnabled {
                showMessage(
                    String(localized: "Turn on AI in Settings → AI to clean up dictated text."), .danger)
            } else {
                panel.state.preview = raw
                do {
                    let cleaned = try await cleanUp(raw, settings.dictationCleanup) { [weak self] partial in
                        guard let self, token == current, phase == .transcribing else { return }
                        panel.state.preview = partial.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    try Task.checkCancellation()
                    guard token == current else { return }
                    let formattedCleaned = formatted(cleaned, destination: destination, target: target)
                    if !formattedCleaned.isEmpty { cleanedText = formattedCleaned }
                } catch is CancellationError {
                    return
                } catch {
                    guard token == current, !Task.isCancelled else { return }
                    showMessage(
                        String(localized: "Couldn't clean up the dictation: \(error.localizedDescription)"),
                        .danger)
                }
            }
        }
        guard token == current, !Task.isCancelled else { return }
        let finalText =
            livePasted
            ? tail
            : (cleanedText ?? formatted(assembled, destination: destination, target: target))
        let copyValue = livePasted ? assembled : finalText
        if livePasted, tail.isEmpty {
            let lost = liveDeliveryFailed
            reset(cancelTranscription: false)
            if destination.copies, !copyValue.isEmpty { copyText(copyValue) }
            if lost, destination.pastes {
                showMessage(String(localized: "Couldn't paste some dictation into this app"), .danger)
            }
            return
        }
        guard destination.pastes else {
            panel.close()
            if !copyValue.isEmpty { copyText(copyValue) }
            reset(cancelTranscription: false)
            return
        }
        if finalText.isEmpty {
            let lost = livePasted && liveDeliveryFailed
            reset(cancelTranscription: false)
            if destination.copies, !copyValue.isEmpty { copyText(copyValue) }
            if lost {
                showMessage(String(localized: "Couldn't paste some dictation into this app"), .danger)
            }
            return
        }
        panel.close()
        injector.deliver(
            InjectedText(finalText), target: target, expectedKeyword: nil,
            keywordLength: 0, automaticGeneration: nil,
            isValid: { [weak self] in self?.token == current },
            onDelivered: { [weak self] in
                guard let self, token == current else { return }
                if destination.copies, !copyValue.isEmpty { copyText(copyValue) }
                let lost = livePasted && liveDeliveryFailed
                reset(cancelTranscription: false)
                if lost {
                    showMessage(String(localized: "Couldn't paste some dictation into this app"), .danger)
                }
            },
            onFailed: { [weak self] in
                guard let self, token == current else { return }
                reset(cancelTranscription: false)
                if destination.copies, !copyValue.isEmpty { copyText(copyValue) }
                showMessage(String(localized: "Couldn't paste dictation into this app"), .danger)
            })
    }

    /// Chunk context: pasted chunks use the caret, preview-only chunks follow the preview text.
    private func liveChunkContext() -> DictationTextFormatter.Context? {
        if !livePasted, !liveText.isEmpty {
            return DictationTextFormatter.Context(before: liveText.suffix(512), after: Substring())
        }
        guard livePasted || sessionPastes else { return nil }
        return insertionContext(for: target)
    }

    private func tailContext(
        target: InjectionTarget?, destination: DictationDestination
    ) -> DictationTextFormatter.Context? {
        if !livePasted, !liveText.isEmpty {
            return DictationTextFormatter.Context(before: liveText.suffix(512), after: Substring())
        }
        guard destination.pastes else { return nil }
        return insertionContext(for: target)
    }

    private func formatted(
        _ text: String, destination: DictationDestination, target: InjectionTarget?
    ) -> String {
        let context = destination.pastes ? DictationInsertionContext.read(in: target) : nil
        return DictationTextFormatter.format(
            text, context: context,
            adaptCapitalization: settings.dictationAdaptsCapitalization)
    }

    /// Chunk spacing from the caret, else from pasted text, so chunks never glue without a space.
    private func insertionContext(for target: InjectionTarget?) -> DictationTextFormatter.Context? {
        if let context = DictationInsertionContext.read(in: target) { return context }
        guard !liveText.isEmpty else { return nil }
        return DictationTextFormatter.Context(before: liveText.suffix(512), after: Substring())
    }

    private func startLiveTranscription(token current: UUID) {
        guard livePastes || livePreviews else { return }
        liveTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await wait(.seconds(2))
                guard !Task.isCancelled, token == current, phase == .listening else { return }
                await flushLiveChunk(token: current)
            }
        }
    }

    private func flushLiveChunk(token current: UUID) async {
        let snapshot = capture.snapshot()
        guard token == current else { return }
        let fresh = snapshot.count - liveOffset
        guard fresh >= DictationAudioChunks.minimumLiveSamples else { return }
        guard
            fresh >= DictationAudioChunks.maximumLiveSamples
                || DictationAudioChunks.endsInPause(in: snapshot, from: liveOffset, to: snapshot.count)
        else { return }
        let end = DictationAudioChunks.liveCut(in: snapshot, from: liveOffset, to: snapshot.count)
        guard end > liveOffset else { return }
        let overlap = DictationAudioChunks.liveOverlapStart(in: snapshot, before: liveOffset)
        let segment = Array(snapshot[overlap..<end])
        do {
            let transcript = try await transcribe(
                segment, settings.dictationModel, settings.dictationLanguage)
            guard token == current else { return }
            liveOffset = end
            let text = DictationTextFormatter.format(
                transcript, context: liveChunkContext(),
                adaptCapitalization: settings.dictationAdaptsCapitalization)
            let stripped = DictationTextFormatter.stripEcho(text, after: liveText)
            guard !stripped.isEmpty else { return }
            liveText += stripped
            if livePreviews {
                panel.state.preview = liveText.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard livePastes else { return }
            livePasted = true
            let target = self.target
            injector.deliver(
                InjectedText(stripped), target: target, expectedKeyword: nil,
                keywordLength: 0, automaticGeneration: nil,
                isValid: { [weak self] in self?.token == current },
                onDelivered: {},
                onFailed: { [weak self] in
                    guard let self, token == current else { return }
                    liveDeliveryFailed = true
                })
        } catch {
            // The final pass starts at liveOffset, so it covers what this chunk left behind.
        }
    }

    func cancel(in editor: any InjectableTextView) {
        guard let target = target?.ownEditor, target === editor else { return }
        cancel()
    }

    func cancel() {
        guard phase != .stopping, phase != .idle || !settings.dictationEnabled else { return }
        let pendingStart = startTask
        let pendingTranscription = transcriptionTask
        let pendingLive = liveTask
        reset()
        phase = .stopping
        let current = token
        stopTask = Task { [weak self] in
            guard let self else { return }
            await pendingStart?.value
            _ = await capture.stop()
            await pendingTranscription?.value
            await pendingLive?.value
            if !settings.dictationEnabled { await models.stop() }
            if token == current { phase = .idle; stopTask = nil }
        }
    }

    func prepareForTermination() {
        enableTask?.cancel()
        cancel()
        cueTask?.cancel()
        audioDucker.restoreImmediately()
        models.prepareForTermination()
    }

    private func reset(cancelTranscription: Bool = true) {
        token = UUID()
        if cancelTranscription { transcriptionTask?.cancel() }
        liveTask?.cancel()
        liveTask = nil
        liveOffset = 0
        liveText = ""
        livePasted = false
        livePastes = false
        livePreviews = false
        liveInsertion = false
        sessionPastes = false
        liveDeliveryFailed = false
        startTask = nil
        transcriptionTask = nil
        phase = .idle
        target = nil
        field = nil
        panel.close()
        panel.state.preview = ""
        audioDucker.end()
    }
}

/// Which editor a mic session belongs to, so only that field's button shows it running.
struct DictationField: Equatable {
    let editor: ObjectIdentifier
    var isTranscribing = false
}

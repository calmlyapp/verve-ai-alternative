import AppKit
import SwiftUI
import Carbon.HIToolbox
import ScreenCaptureKit

// MARK: - State

struct Exchange: Identifiable { let id = UUID(); let question: String; var answer: String; var done = false }

@MainActor
final class Model: ObservableObject {
    @Published var exchanges: [Exchange] = []
    @Published var listening = false
    @Published var transcript = ""
    @Published var status = "Connecting…"
    @Published var outOfTime = false
    @Published var input = ""
    @Published var keyInput = ""
    @Published var showKey = false

    let listener = Listener()
    private var ticker: Timer?

    init() {
        listener.onTranscript = { [weak self] t in Task { @MainActor in self?.transcript = t } }
        listener.onQuestion = { [weak self] q in Task { @MainActor in self?.ask(q, mode: "interview") } }
        listener.onError = { [weak self] e in Task { @MainActor in self?.listening = false; self?.status = e } }
        Task { await refresh() }
    }

    func refresh() async {
        let r = await API.ensureKey()
        apply(r)
    }

    private func apply(_ r: API.Reply) {
        if let s = r.json["secondsRemaining"] as? Int {
            outOfTime = s <= 0
            let plan = (r.json["plan"] as? String) == "trial" ? " (free trial)" : ""
            status = s <= 0 ? "Out of time. Buy hours to keep going." : "\(s / 3600 > 0 ? "\(s / 3600)h " : "")\((s % 3600) / 60)m left\(plan)"
        } else if let e = r.json["error"] as? String {
            status = e
            outOfTime = r.status == 402
        }
    }

    func toggleListening() {
        if listening {
            listener.stop(); listening = false; ticker?.invalidate(); transcript = ""
            return
        }
        guard !outOfTime else { NSWorkspace.shared.open(API.buyURL); return }
        Task {
            await listener.start()
            listening = listener.isListening
            guard listening else { return }
            apply(await API.tick())
            ticker = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self = self, self.listening else { return }
                    let r = await API.tick()
                    self.apply(r)
                    if r.status == 402 { self.toggleListening() }
                }
            }
        }
    }

    func ask(_ question: String, image: Data? = nil, mode: String = "interview") {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        exchanges.append(Exchange(question: image == nil ? q : "🖥 " + q, answer: ""))
        let idx = exchanges.count - 1
        Task {
            let err = await API.ask(q, imageJPEG: image, mode: mode) { [weak self] piece in
                self?.exchanges[idx].answer += piece
            }
            if let err = err { exchanges[idx].answer += (exchanges[idx].answer.isEmpty ? "" : "\n\n") + "⚠️ " + err }
            exchanges[idx].done = true
            if !listening { apply(await API.post("/balance", ["licenseKey": API.licenseKey, "deviceHash": API.deviceHash])) }
        }
    }

    func solveScreen() {
        Task {
            guard let jpeg = await Screen.captureJPEG() else {
                status = "Allow Screen Recording for this app in System Settings → Privacy & Security."
                return
            }
            ask("Look at my screen and answer or solve what's on it.", image: jpeg, mode: "coding")
        }
    }

    func addKey() {
        let k = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !k.isEmpty else { return }
        Task {
            let r = await API.addKey(k)
            if r.status == 200 { keyInput = ""; showKey = false }
            apply(r)
        }
    }
}

// MARK: - Screenshot (for "solve my screen")

enum Screen {
    static func captureJPEG() async -> Data? {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
              let display = content.displays.first else { return nil }
        let mine = content.windows.filter { $0.owningApplication?.processID == ProcessInfo.processInfo.processIdentifier }
        let filter = SCContentFilter(display: display, excludingWindows: mine)
        let config = SCStreamConfiguration()
        config.width = min(display.width * 2, 2400)
        config.height = Int(Double(config.width) * Double(display.height) / Double(display.width))
        guard let cg = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.7])
    }
}

// MARK: - UI

struct PanelView: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(model.listening ? .green : .secondary).frame(width: 8, height: 8)
                Text(model.listening ? "Listening" : "Calmly Open").font(.headline)
                Spacer()
                Text(model.status).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(12)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if model.exchanges.isEmpty { empty }
                        ForEach(model.exchanges) { ex in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(ex.question).font(.caption).foregroundStyle(.secondary)
                                Text(ex.answer.isEmpty ? "…" : ex.answer).textSelection(.enabled)
                                if ex.done && !ex.answer.isEmpty {
                                    Button("Copy") {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(ex.answer, forType: .string)
                                    }.buttonStyle(.link).font(.caption)
                                }
                            }.id(ex.id)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                }
                .onChange(of: model.exchanges.count) { _, _ in
                    if let last = model.exchanges.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            if model.listening && !model.transcript.isEmpty {
                Text(model.transcript).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.bottom, 6)
            }
            Divider()
            if model.outOfTime || model.showKey { keyBar }
            HStack(spacing: 8) {
                Button(model.listening ? "Stop" : "Listen") { model.toggleListening() }
                Button("Solve screen") { model.solveScreen() }
                TextField("Ask anything…", text: $model.input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { model.ask(model.input, mode: "general"); model.input = "" }
            }
            .padding(12)
        }
        .frame(minWidth: 380, minHeight: 460)
        .background(.regularMaterial)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hidden from screen share and recordings.").font(.subheadline.bold())
            Text("⌘⇧L  listen to your interview. Answers appear when each question ends.")
            Text("⌘⇧↩  solve what's on your screen.")
            Text("⌥Space  show or hide this window.")
            Button("Have a key? Add it") { model.showKey = true }.buttonStyle(.link)
        }.font(.callout)
    }

    private var keyBar: some View {
        HStack(spacing: 8) {
            TextField("Paste your Calmly key", text: $model.keyInput).textFieldStyle(.roundedBorder)
                .onSubmit { model.addKey() }
            Button("Add") { model.addKey() }
            Button("Buy hours") { NSWorkspace.shared.open(API.buyURL) }
        }.padding([.horizontal, .top], 12)
    }
}

// MARK: - The invisible window

final class InvisiblePanel: NSPanel {
    init(model: Model) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 520),
                   styleMask: [.titled, .closable, .resizable, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        sharingType = .none                       // the trick: screen share & recordings can't see it
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: PanelView(model: model))
        center()
    }
    override var canBecomeKey: Bool { true }
}

// MARK: - Global shortcuts (no Accessibility permission needed)

final class HotKeys {
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef?] = []

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, ctx in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let me = Unmanaged<HotKeys>.fromOpaque(ctx!).takeUnretainedValue()
            DispatchQueue.main.async { me.handlers[id.id]?() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    func add(_ key: Int, _ mods: Int, _ action: @escaping () -> Void) {
        let id = UInt32(handlers.count + 1)
        handlers[id] = action
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(key), UInt32(mods), EventHotKeyID(signature: OSType(0x434C4D59), id: id),
                            GetApplicationEventTarget(), 0, &ref)
        refs.append(ref)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: InvisiblePanel!
    var model: Model!
    let hotKeys = HotKeys()
    var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ note: Notification) {
        model = MainActor.assumeIsolated { Model() }
        panel = InvisiblePanel(model: model)
        panel.orderFrontRegardless()

        hotKeys.add(kVK_Space, optionKey) { [weak self] in self?.togglePanel() }
        hotKeys.add(kVK_ANSI_L, cmdKey | shiftKey) { [weak self] in MainActor.assumeIsolated { self?.model.toggleListening() } }
        hotKeys.add(kVK_Return, cmdKey | shiftKey) { [weak self] in MainActor.assumeIsolated { self?.model.solveScreen() } }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "◐"
        let menu = NSMenu()
        menu.addItem(withTitle: "Show / Hide  (⌥Space)", action: #selector(togglePanel), keyEquivalent: "")
        menu.addItem(withTitle: "Buy hours…", action: #selector(buy), keyEquivalent: "")
        menu.addItem(withTitle: "Get the full Calmly app…", action: #selector(full), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc func togglePanel() { panel.isVisible ? panel.orderOut(nil) : panel.orderFrontRegardless() }
    @objc func buy() { NSWorkspace.shared.open(API.buyURL) }
    @objc func full() { NSWorkspace.shared.open(URL(string: "https://www.calmly.website")!) }
}

@main
struct Main {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

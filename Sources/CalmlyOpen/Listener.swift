import Foundation
import ScreenCaptureKit
import Speech
import AVFoundation

/// Hears the other side of the call (system audio, via ScreenCaptureKit) and
/// turns it into text on this Mac with Apple's on-device speech recognition.
/// Audio never leaves the Mac. When a question ends, `onQuestion` fires.
final class Listener: NSObject, SCStreamOutput, SCStreamDelegate {
    var onQuestion: ((String) -> Void)?
    var onTranscript: ((String) -> Void)?
    var onError: ((String) -> Void)?
    private(set) var isListening = false

    private var stream: SCStream?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var text = ""
    private var lastChange = Date()
    private var timer: Timer?
    private let queue = DispatchQueue(label: "calmly.audio")

    func start() async {
        guard !isListening else { return }
        let auth = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        guard auth == .authorized else { onError?("Allow Speech Recognition in System Settings → Privacy & Security."); return }
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first else { onError?("No display found."); return }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 16_000
            config.channelCount = 1
            config.width = 2; config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
            let s = SCStream(filter: filter, configuration: config, delegate: self)
            try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
            try await s.startCapture()
            stream = s
            isListening = true
            restartRecognition()
            await MainActor.run {
                timer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in self?.checkPause() }
            }
        } catch {
            onError?("Allow Screen & System Audio Recording for this app in System Settings → Privacy & Security, then try again.")
        }
    }

    func stop() {
        isListening = false
        timer?.invalidate(); timer = nil
        task?.cancel(); task = nil; request = nil
        if let s = stream { Task { try? await s.stopCapture() } }
        stream = nil
        text = ""
    }

    // MARK: Audio in

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid else { return }
        request?.appendAudioSampleBuffer(sampleBuffer)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async { self.stop(); self.onError?("Listening stopped: \(error.localizedDescription)") }
    }

    private func restartRecognition() {
        task?.cancel()
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.shouldReportPartialResults = true
        if recognizer?.supportsOnDeviceRecognition == true { r.requiresOnDeviceRecognition = true }
        request = r
        text = ""
        task = recognizer?.recognitionTask(with: r) { [weak self] result, error in
            guard let self = self else { return }
            if let result = result {
                DispatchQueue.main.async {
                    let t = result.bestTranscription.formattedString
                    if t != self.text { self.text = t; self.lastChange = Date(); self.onTranscript?(t) }
                }
            }
            if error != nil || result?.isFinal == true {
                DispatchQueue.main.async { if self.isListening && self.text.isEmpty { self.restartRecognition() } }
            }
        }
    }

    // MARK: When did they stop talking?

    private func checkPause() {
        guard isListening, !text.isEmpty else { return }
        let quiet = Date().timeIntervalSince(lastChange)
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = said.split(separator: " ").count
        let wait: TimeInterval = Self.trailsOff(said) ? 2.5 : (Self.isQuestion(said) ? 1.1 : (words >= 6 ? 2.5 : .infinity))
        if quiet >= wait {
            onQuestion?(said)
            restartRecognition()
        } else if quiet > 8 {
            restartRecognition()   // short remark, nobody asked anything
        }
    }

    static func isQuestion(_ s: String) -> Bool {
        let t = s.lowercased()
        if t.hasSuffix("?") { return true }
        let first = t.split(separator: " ").first.map(String.init) ?? ""
        let starters: Set<String> = ["what", "why", "how", "when", "where", "who", "which", "can", "could", "would",
                                     "should", "do", "does", "did", "is", "are", "have", "explain", "describe",
                                     "tell", "walk", "define", "compare", "write", "design", "implement", "give"]
        return starters.contains(first) || ["tell me about", "walk me through", "difference between"].contains { t.contains($0) }
    }

    /// Paused mid-sentence ("explain me about…"): wait for the rest.
    static func trailsOff(_ s: String) -> Bool {
        let last = s.lowercased().split(separator: " ").last.map(String.init) ?? ""
        return ["about", "the", "a", "an", "of", "to", "and", "or", "your", "my", "like", "with", "for", "in", "um", "uh", "so", "between", "this", "that"].contains(last)
    }
}

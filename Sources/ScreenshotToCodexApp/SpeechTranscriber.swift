import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechTranscriber {
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    func start(onText: @escaping (String) -> Void, onStop: @escaping () -> Void) async throws {
        guard let recognizer, recognizer.isAvailable else {
            throw SpeechError.unavailable
        }
        let speechStatus = await requestSpeechAuthorization()
        guard speechStatus == .authorized else {
            throw SpeechError.notAuthorized
        }
        let microphoneAllowed = await requestMicrophoneAccess()
        guard microphoneAllowed else {
            throw SpeechError.microphoneDenied
        }

        stop()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()

        recognitionTask = recognizer.recognitionTask(with: request) { result, error in
            Task { @MainActor in
                if let result {
                    onText(result.bestTranscription.formattedString)
                    if result.isFinal {
                        self.stop()
                        onStop()
                    }
                }
                if error != nil {
                    self.stop()
                    onStop()
                }
            }
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
    }

    private func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private func requestMicrophoneAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { allowed in
                continuation.resume(returning: allowed)
            }
        }
    }
}

enum SpeechError: LocalizedError {
    case unavailable
    case notAuthorized
    case microphoneDenied

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Speech recognition is not available right now."
        case .notAuthorized:
            return "Speech recognition permission is needed for dictation."
        case .microphoneDenied:
            return "Microphone permission is needed for dictation."
        }
    }
}

//
//  MockTranscriptionProvider.swift
//  leanring-buddy
//
//  Push-to-talk without AssemblyAI — returns a canned transcript on key-up.
//

import AVFoundation
import Foundation

private final class MockStreamingTranscriptionSession: BuddyStreamingTranscriptionSession {
    let finalTranscriptFallbackDelaySeconds: TimeInterval = 0.2

    private let onTranscriptUpdate: (String) -> Void
    private let onFinalTranscriptReady: (String) -> Void
    private var hasDeliveredFinalTranscript = false

    init(
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void
    ) {
        self.onTranscriptUpdate = onTranscriptUpdate
        self.onFinalTranscriptReady = onFinalTranscriptReady
    }

    func appendAudioBuffer(_ audioBuffer: AVAudioPCMBuffer) {
        guard !hasDeliveredFinalTranscript else { return }
        onTranscriptUpdate("…")
    }

    func requestFinalTranscript() {
        guard !hasDeliveredFinalTranscript else { return }
        hasDeliveredFinalTranscript = true
        let transcript = ClickyMockResponses.defaultUserTranscript
        onTranscriptUpdate(transcript)
        onFinalTranscriptReady(transcript)
    }

    func cancel() {
        hasDeliveredFinalTranscript = true
    }
}

final class MockTranscriptionProvider: BuddyTranscriptionProvider {
    let displayName = "Mock"
    let requiresSpeechRecognitionPermission = false
    var isConfigured: Bool { true }
    var unavailableExplanation: String? { nil }

    func startStreamingSession(
        keyterms: [String],
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) async throws -> any BuddyStreamingTranscriptionSession {
        MockStreamingTranscriptionSession(
            onTranscriptUpdate: onTranscriptUpdate,
            onFinalTranscriptReady: onFinalTranscriptReady
        )
    }
}

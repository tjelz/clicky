//
//  ClickyMockResponses.swift
//  leanring-buddy
//
//  Canned transcripts and Claude-style replies for ClickyMockConfiguration.
//

import Foundation

enum ClickyMockResponses {
    static let defaultUserTranscript = "help me create a story in storystitch step by step"

    static func mockTranscript(fallbackWhenEmpty userTranscript: String) -> String {
        let trimmed = userTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return defaultUserTranscript
        }
        return trimmed
    }

    static func looksTaskLike(_ transcript: String) -> Bool {
        let lowercased = transcript.lowercased()
        let taskHints = [
            "help me", "how do i", "walk me", "step by step", "install",
            "setup", "set up", "fix", "debug", "run", "build", "deploy",
            "click", "where is", "stuck", "error",
            "story", "storystitch", "prompt", "submit"
        ]
        return taskHints.contains { lowercased.contains($0) }
    }

    /// Simulated Claude reply (optional mission block + spoken line + point tag).
    static func claudeResponseText(
        userTranscript: String,
        includeAdventureMission: Bool
    ) -> String {
        if includeAdventureMission {
            return """
            [MISSION]
            title: Create Story in StoryStitch
            objective: Create your first story on StoryStitch
            intro: We'll walk through StoryStitch together — one step at a time.
            steps: Go to storystitch.ai | Enter a prompt on the website | Press submit | You're done
            [/MISSION]
            [POINT:none]
            """
        }

        return """
        mock mode is on — i'm not calling the real api. you asked about \(userTranscript.prefix(80)). \
        turn on adventure mode and ask for step-by-step help on screen to see the mission card. [POINT:none]
        """
    }
}

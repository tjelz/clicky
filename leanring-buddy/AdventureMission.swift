//
//  AdventureMission.swift
//  leanring-buddy
//
//  Structured guided workflow shown in Adventure Mode (Clicky x StoryStitch).
//

import Foundation

/// A short, task-focused narrative workflow derived from the user's on-screen task.
struct AdventureMission: Equatable {
    let title: String
    let objective: String
    let steps: [String]
    let narrativeIntro: String
    /// Zero-based index of the step the user is currently on.
    var progressState: Int?

    func withProgressState(_ progressState: Int) -> AdventureMission {
        AdventureMission(
            title: title,
            objective: objective,
            steps: steps,
            narrativeIntro: narrativeIntro,
            progressState: progressState
        )
    }
}

//
//  AdventureMissionGenerator.swift
//  leanring-buddy
//
//  Builds TTS scripts and merges parsed missions with turn-based step progress.
//

import Foundation

enum AdventureMissionGenerator {

    /// Spoken text for ElevenLabs: short intro + current step, or Claude's spoken line after [/MISSION].
    static func spokenTextForTTS(
        missionParseResult: AdventureMissionParseResult,
        activeMission: AdventureMission?,
        currentStepIndex: Int,
        pointingSpokenText: String
    ) -> String {
        guard let mission = missionParseResult.mission ?? activeMission else {
            return pointingSpokenText
        }

        let clampedStepIndex = min(max(0, currentStepIndex), max(0, mission.steps.count - 1))
        let currentStepText = mission.steps[clampedStepIndex]
        let lastStepIndex = max(0, mission.steps.count - 1)

        var spokenParts: [String] = []
        if clampedStepIndex == 0, !mission.narrativeIntro.isEmpty {
            spokenParts.append(mission.narrativeIntro)
        }

        if !currentStepText.isEmpty {
            let stepNumberSpoken = clampedStepIndex + 1
            if clampedStepIndex == 0 {
                spokenParts.append("step \(stepNumberSpoken) — \(currentStepText.lowercased()).")
            } else if clampedStepIndex >= lastStepIndex {
                spokenParts.append("last step — \(currentStepText.lowercased()).")
            } else {
                spokenParts.append("step \(stepNumberSpoken) — \(currentStepText.lowercased()).")
            }
        }

        let stepBasedSpokenText = spokenParts.joined(separator: " ")
        if !stepBasedSpokenText.isEmpty {
            return stepBasedSpokenText
        }

        if let spokenLine = missionParseResult.spokenLineOutsideMissionBlock,
           !spokenLine.isEmpty {
            return spokenLine
        }

        return pointingSpokenText
    }

    /// Merges a newly parsed mission with session step index.
    static func missionWithCurrentStepIndex(
        parsedMission: AdventureMission,
        currentStepIndex: Int
    ) -> AdventureMission {
        parsedMission.withProgressState(currentStepIndex)
    }

    /// True when the user has finished the final step and this turn did not continue the mission.
    static func shouldClearMissionAfterResponse(
        previousMission: AdventureMission?,
        previousStepIndex: Int,
        newMissionFromParser: AdventureMission?
    ) -> Bool {
        guard let previousMission = previousMission else { return false }
        guard newMissionFromParser == nil else { return false }

        let lastStepIndex = max(0, previousMission.steps.count - 1)
        return previousStepIndex >= lastStepIndex
    }
}

//
//  AdventureMissionParser.swift
//  leanring-buddy
//
//  Parses [MISSION]...[/MISSION] blocks from Claude responses.
//

import Foundation

struct AdventureMissionParseResult {
    let mission: AdventureMission?
    /// Text with the mission block removed, used for [POINT:...] parsing.
    let textWithMissionBlockRemoved: String
    /// Short spoken line between [/MISSION] and [POINT:...], if Claude provided one.
    let spokenLineOutsideMissionBlock: String?
}

enum AdventureMissionParser {

    private static let missionBlockPattern = #"\[MISSION\](.*?)\[/MISSION\]"#

    static func parse(_ responseText: String) -> AdventureMissionParseResult {
        guard let regex = try? NSRegularExpression(pattern: missionBlockPattern, options: [.dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: responseText, range: NSRange(responseText.startIndex..., in: responseText)),
              let missionBodyRange = Range(match.range(at: 1), in: responseText) else {
            return AdventureMissionParseResult(
                mission: nil,
                textWithMissionBlockRemoved: responseText,
                spokenLineOutsideMissionBlock: nil
            )
        }

        let missionBody = String(responseText[missionBodyRange])
        let mission = parseMissionFields(from: missionBody)

        let fullBlockRange = Range(match.range, in: responseText)!
        let textAfterMissionBlock = String(responseText[fullBlockRange.upperBound...])
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let spokenLine = extractSpokenLineBeforePointTag(from: textAfterMissionBlock)

        return AdventureMissionParseResult(
            mission: mission,
            textWithMissionBlockRemoved: textAfterMissionBlock,
            spokenLineOutsideMissionBlock: spokenLine
        )
    }

    private static func parseMissionFields(from missionBody: String) -> AdventureMission? {
        var title: String?
        var objective: String?
        var intro: String?
        var stepsLine: String?

        for line in missionBody.components(separatedBy: .newlines) {
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            guard !trimmedLine.isEmpty else { continue }

            if trimmedLine.lowercased().hasPrefix("title:") {
                title = String(trimmedLine.dropFirst("title:".count)).trimmingCharacters(in: .whitespaces)
            } else if trimmedLine.lowercased().hasPrefix("objective:") {
                objective = String(trimmedLine.dropFirst("objective:".count)).trimmingCharacters(in: .whitespaces)
            } else if trimmedLine.lowercased().hasPrefix("intro:") {
                intro = String(trimmedLine.dropFirst("intro:".count)).trimmingCharacters(in: .whitespaces)
            } else if trimmedLine.lowercased().hasPrefix("steps:") {
                stepsLine = String(trimmedLine.dropFirst("steps:".count)).trimmingCharacters(in: .whitespaces)
            }
        }

        guard let title, !title.isEmpty,
              let objective, !objective.isEmpty,
              let intro, !intro.isEmpty,
              let stepsLine, !stepsLine.isEmpty else {
            return nil
        }

        let steps = stepsLine
            .split(separator: "|")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard !steps.isEmpty else { return nil }

        return AdventureMission(
            title: title,
            objective: objective,
            steps: steps,
            narrativeIntro: intro,
            progressState: 0
        )
    }

    /// Returns spoken text before a trailing [POINT:...] tag, if any.
    private static func extractSpokenLineBeforePointTag(from textAfterMissionBlock: String) -> String? {
        let pointPattern = #"\[POINT:(?:none|\d+\s*,\s*\d+.*)\]\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pointPattern, options: []),
              let match = regex.firstMatch(in: textAfterMissionBlock, range: NSRange(textAfterMissionBlock.startIndex..., in: textAfterMissionBlock)),
              let tagRange = Range(match.range, in: textAfterMissionBlock) else {
            let trimmed = textAfterMissionBlock.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        let spoken = String(textAfterMissionBlock[..<tagRange.lowerBound])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return spoken.isEmpty ? nil : spoken
    }

    /// Strips mission block and point tag for conversation history storage.
    static func assistantTextForConversationHistory(
        missionParseResult: AdventureMissionParseResult,
        pointingSpokenText: String
    ) -> String {
        if let mission = missionParseResult.mission {
            let stepSummary = mission.steps.enumerated()
                .map { index, step in "\(index + 1). \(step)" }
                .joined(separator: " ")
            return "\(mission.narrativeIntro) \(stepSummary) \(pointingSpokenText)"
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return pointingSpokenText
    }
}

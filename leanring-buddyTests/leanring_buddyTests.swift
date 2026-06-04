//
//  leanring_buddyTests.swift
//  leanring-buddyTests
//
//  Created by thorfinn on 3/2/26.
//

import Testing
@testable import leanring_buddy

struct leanring_buddyTests {

    @Test func firstPermissionRequestUsesSystemPromptOnly() async throws {
        let presentationDestination = WindowPositionManager.permissionRequestPresentationDestination(
            hasPermissionNow: false,
            hasAttemptedSystemPrompt: false
        )

        #expect(presentationDestination == .systemPrompt)
    }

    @Test func repeatedPermissionRequestOpensSystemSettings() async throws {
        let presentationDestination = WindowPositionManager.permissionRequestPresentationDestination(
            hasPermissionNow: false,
            hasAttemptedSystemPrompt: true
        )

        #expect(presentationDestination == .systemSettings)
    }

    @Test func mockClaudeResponseIncludesMissionWhenAdventureTaskLike() async throws {
        let response = ClickyMockResponses.claudeResponseText(
            userTranscript: "help me install dependencies",
            includeAdventureMission: true
        )
        let parsed = AdventureMissionParser.parse(response)
        #expect(parsed.mission != nil)
    }

    @Test func adventureMissionParserExtractsMissionBlock() async throws {
        let response = """
        [MISSION]
        title: Create Story in StoryStitch
        objective: Create your first story on StoryStitch
        intro: We'll walk through StoryStitch together — one step at a time.
        steps: Go to storystitch.ai | Enter a prompt on the website | Press submit | You're done
        [/MISSION]
        we're going to walk through this one step at a time. [POINT:none]
        """

        let result = AdventureMissionParser.parse(response)

        #expect(result.mission?.title == "Create Story in StoryStitch")
        #expect(result.mission?.steps.count == 4)
        #expect(result.spokenLineOutsideMissionBlock?.contains("walk through") == true)
    }

    @Test func adventureMissionGeneratorBuildsSpokenTextFromCurrentStep() async throws {
        let mission = AdventureMission(
            title: "Test",
            objective: "Done",
            steps: ["Open terminal", "Run install"],
            narrativeIntro: "Let's stabilize your setup.",
            progressState: 1
        )
        let parseResult = AdventureMissionParseResult(
            mission: mission,
            textWithMissionBlockRemoved: "",
            spokenLineOutsideMissionBlock: "step one — stale line from model"
        )

        let spoken = AdventureMissionGenerator.spokenTextForTTS(
            missionParseResult: parseResult,
            activeMission: mission,
            currentStepIndex: 1,
            pointingSpokenText: "fallback"
        )

        #expect(spoken.contains("step 2"))
        #expect(spoken.contains("Run install"))
        #expect(!spoken.contains("step one"))
    }

    @Test func knownGrantedScreenRecordingPermissionSkipsTheGate() async throws {
        let shouldTreatPermissionAsGranted = WindowPositionManager.shouldTreatScreenRecordingPermissionAsGrantedForSessionLaunch(
            hasScreenRecordingPermissionNow: false,
            hasPreviouslyConfirmedScreenRecordingPermission: true
        )

        #expect(shouldTreatPermissionAsGranted)
    }

}

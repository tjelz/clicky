//
//  ElementLocationDetectorTests.swift
//  leanring-buddyTests
//
//  Tests for ElementLocationDetector's pure-logic helpers:
//  aspect-ratio-based resolution selection, Computer Use API
//  response coordinate parsing, and image MIME type detection.
//

import Foundation
import Testing
@testable import leanring_buddy

struct ElementLocationDetectorTests {

    // A detector instance for calling instance methods.
    // The API key is unused — these tests never hit the network.
    private let detector = ElementLocationDetector(apiKey: "test-key-unused")

    // MARK: - bestComputerUseResolution

    @Test func macBookPro16by10DisplaySelectsMatchingResolution() {
        let resolution = detector.bestComputerUseResolution(
            forDisplayWidth: 1440,
            displayHeight: 900
        )
        #expect(resolution.width == 1280)
        #expect(resolution.height == 800)
    }

    @Test func legacyFourByThreeDisplaySelectsMatchingResolution() {
        let resolution = detector.bestComputerUseResolution(
            forDisplayWidth: 1024,
            displayHeight: 768
        )
        #expect(resolution.width == 1024)
        #expect(resolution.height == 768)
    }

    @Test func externalSixteenByNineDisplaySelectsMatchingResolution() {
        let resolution = detector.bestComputerUseResolution(
            forDisplayWidth: 1920,
            displayHeight: 1080
        )
        #expect(resolution.width == 1366)
        #expect(resolution.height == 768)
    }

    @Test func retinaFiveKDisplaySelectsSixteenByTenResolution() {
        // 5120x2880 is a 5K Retina display at 16:9 — but in points
        // macOS reports as 2560x1440 which is still 16:9
        let resolution = detector.bestComputerUseResolution(
            forDisplayWidth: 2560,
            displayHeight: 1440
        )
        #expect(resolution.width == 1366)
        #expect(resolution.height == 768)
    }

    @Test func macBookAirDisplaySelectsSixteenByTenResolution() {
        // MacBook Air default resolution in points: 1470x956 (≈16:10)
        let resolution = detector.bestComputerUseResolution(
            forDisplayWidth: 1470,
            displayHeight: 956
        )
        #expect(resolution.width == 1280)
        #expect(resolution.height == 800)
    }

    @Test func zeroHeightDisplayDoesNotCrash() {
        // Edge case: zero height should not divide-by-zero
        let resolution = detector.bestComputerUseResolution(
            forDisplayWidth: 1920,
            displayHeight: 0
        )
        // Should still return a valid resolution (the one closest to the
        // clamped aspect ratio computed with max(1, 0) = 1)
        #expect(resolution.width > 0)
        #expect(resolution.height > 0)
    }

    // MARK: - parseCoordinateFromResponse

    @Test func validToolUseResponseReturnsCoordinate() {
        let responseJSON: [String: Any] = [
            "content": [
                [
                    "type": "tool_use",
                    "id": "toolu_123",
                    "name": "computer",
                    "input": [
                        "action": "left_click",
                        "coordinate": [512, 384]
                    ]
                ]
            ]
        ]
        let data = try! JSONSerialization.data(withJSONObject: responseJSON)

        let coordinate = detector.parseCoordinateFromResponse(data: data)
        #expect(coordinate != nil)
        #expect(coordinate!.x == 512)
        #expect(coordinate!.y == 384)
    }

    @Test func textOnlyResponseReturnsNil() {
        let responseJSON: [String: Any] = [
            "content": [
                [
                    "type": "text",
                    "text": "This is a conceptual question, no specific element."
                ]
            ]
        ]
        let data = try! JSONSerialization.data(withJSONObject: responseJSON)

        let coordinate = detector.parseCoordinateFromResponse(data: data)
        #expect(coordinate == nil)
    }

    @Test func emptyContentArrayReturnsNil() {
        let responseJSON: [String: Any] = [
            "content": [[String: Any]]()
        ]
        let data = try! JSONSerialization.data(withJSONObject: responseJSON)

        let coordinate = detector.parseCoordinateFromResponse(data: data)
        #expect(coordinate == nil)
    }

    @Test func malformedJSONReturnsNil() {
        let data = "not valid json".data(using: .utf8)!
        let coordinate = detector.parseCoordinateFromResponse(data: data)
        #expect(coordinate == nil)
    }

    @Test func toolUseWithMissingCoordinateReturnsNil() {
        let responseJSON: [String: Any] = [
            "content": [
                [
                    "type": "tool_use",
                    "id": "toolu_123",
                    "name": "computer",
                    "input": [
                        "action": "left_click"
                        // coordinate intentionally missing
                    ]
                ]
            ]
        ]
        let data = try! JSONSerialization.data(withJSONObject: responseJSON)

        let coordinate = detector.parseCoordinateFromResponse(data: data)
        #expect(coordinate == nil)
    }

    @Test func mixedContentBlocksFindsToolUseCoordinate() {
        let responseJSON: [String: Any] = [
            "content": [
                [
                    "type": "text",
                    "text": "I see the button you're asking about."
                ],
                [
                    "type": "tool_use",
                    "id": "toolu_456",
                    "name": "computer",
                    "input": [
                        "action": "left_click",
                        "coordinate": [100, 200]
                    ]
                ]
            ]
        ]
        let data = try! JSONSerialization.data(withJSONObject: responseJSON)

        let coordinate = detector.parseCoordinateFromResponse(data: data)
        #expect(coordinate != nil)
        #expect(coordinate!.x == 100)
        #expect(coordinate!.y == 200)
    }

    // MARK: - detectImageMediaType

    @Test func pngSignatureDetectedCorrectly() {
        // PNG magic bytes: 89 50 4E 47
        var pngData = Data([0x89, 0x50, 0x4E, 0x47])
        pngData.append(Data(repeating: 0, count: 100))

        let mediaType = detector.detectImageMediaType(for: pngData)
        #expect(mediaType == "image/png")
    }

    @Test func jpegDataDefaultsToJPEGMediaType() {
        // JPEG magic bytes: FF D8 FF
        let jpegData = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])

        let mediaType = detector.detectImageMediaType(for: jpegData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func emptyDataDefaultsToJPEGMediaType() {
        let emptyData = Data()
        let mediaType = detector.detectImageMediaType(for: emptyData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func shortDataDefaultsToJPEGMediaType() {
        // Less than 4 bytes — can't check PNG signature
        let shortData = Data([0x89, 0x50])
        let mediaType = detector.detectImageMediaType(for: shortData)
        #expect(mediaType == "image/jpeg")
    }

    // MARK: - supportedComputerUseResolutions

    @Test func supportedResolutionsContainsExpectedEntries() {
        let resolutions = ElementLocationDetector.supportedComputerUseResolutions
        #expect(resolutions.count == 3)

        // 4:3
        #expect(resolutions[0].width == 1024)
        #expect(resolutions[0].height == 768)

        // 16:10
        #expect(resolutions[1].width == 1280)
        #expect(resolutions[1].height == 800)

        // ~16:9
        #expect(resolutions[2].width == 1366)
        #expect(resolutions[2].height == 768)
    }
}

//
//  ClaudeAPITests.swift
//  leanring-buddyTests
//
//  Tests for ClaudeAPI's image MIME type detection logic.
//  This is the same byte-inspection algorithm used to set the
//  correct media_type when sending images to the Anthropic API.
//

import Foundation
import Testing
@testable import leanring_buddy

struct ClaudeAPITests {

    // Use a dummy proxy URL — these tests never make network requests
    private let claudeAPI = ClaudeAPI(proxyURL: "https://test.invalid/chat")

    // MARK: - detectImageMediaType

    @Test func pngMagicBytesReturnPNGMediaType() {
        // PNG signature: 89 50 4E 47 0D 0A 1A 0A
        let pngData = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let mediaType = claudeAPI.detectImageMediaType(for: pngData)
        #expect(mediaType == "image/png")
    }

    @Test func jpegMagicBytesReturnJPEGMediaType() {
        // JPEG signature: FF D8 FF
        let jpegData = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46])
        let mediaType = claudeAPI.detectImageMediaType(for: jpegData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func emptyDataDefaultsToJPEG() {
        let emptyData = Data()
        let mediaType = claudeAPI.detectImageMediaType(for: emptyData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func dataShorterThanFourBytesDefaultsToJPEG() {
        let shortData = Data([0x89, 0x50, 0x4E])
        let mediaType = claudeAPI.detectImageMediaType(for: shortData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func exactlyFourPNGBytesReturnsPNG() {
        let fourBytePNG = Data([0x89, 0x50, 0x4E, 0x47])
        let mediaType = claudeAPI.detectImageMediaType(for: fourBytePNG)
        #expect(mediaType == "image/png")
    }

    @Test func randomBytesDefaultToJPEG() {
        let randomData = Data([0x00, 0x01, 0x02, 0x03, 0x04, 0x05])
        let mediaType = claudeAPI.detectImageMediaType(for: randomData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func gifMagicBytesDefaultToJPEG() {
        // GIF89a signature — not handled, should default to JPEG
        let gifData = Data([0x47, 0x49, 0x46, 0x38, 0x39, 0x61])
        let mediaType = claudeAPI.detectImageMediaType(for: gifData)
        #expect(mediaType == "image/jpeg")
    }

    @Test func largePNGFileDetectedCorrectly() {
        // Simulate a large PNG file — only the first 4 bytes matter
        var largePNG = Data([0x89, 0x50, 0x4E, 0x47])
        largePNG.append(Data(repeating: 0xFF, count: 10_000))
        let mediaType = claudeAPI.detectImageMediaType(for: largePNG)
        #expect(mediaType == "image/png")
    }
}

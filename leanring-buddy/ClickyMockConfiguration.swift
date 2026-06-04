//
//  ClickyMockConfiguration.swift
//  leanring-buddy
//
//  Local development without Anthropic, AssemblyAI, or ElevenLabs keys.
//

import Foundation

enum ClickyMockConfiguration {
    /// Enable mock AI/voice pipeline (no paid API calls).
    ///
    /// Set any of:
    /// - Info.plist `ClickyMockMode` = true
    /// - Xcode scheme environment variable `CLICKY_MOCK_MODE` = 1
    /// - worker `.dev.vars` `MOCK_RESPONSES=true` (Worker-only mocks for HTTP routes)
    static var isMockModeEnabled: Bool {
        if isTruthy(ProcessInfo.processInfo.environment["CLICKY_MOCK_MODE"]) {
            return true
        }
        if AppBundleConfiguration.boolValue(forKey: "ClickyMockMode") == true {
            return true
        }
        if isTruthy(AppBundleConfiguration.stringValue(forKey: "ClickyMockMode")) {
            return true
        }
        return false
    }

    private static func isTruthy(_ value: String?) -> Bool {
        guard let value else { return false }
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "1", "true", "yes", "on":
            return true
        default:
            return false
        }
    }
}

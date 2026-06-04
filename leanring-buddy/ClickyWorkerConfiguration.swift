//
//  ClickyWorkerConfiguration.swift
//  leanring-buddy
//
//  Single place for the Cloudflare Worker proxy base URL (from Info.plist).
//

import Foundation

enum ClickyWorkerConfiguration {
    private static let placeholderWorkerBaseURL = "https://your-worker-name.your-subdomain.workers.dev"

    /// Base URL for the Cloudflare Worker (no trailing slash).
    /// Set `ClickyWorkerBaseURL` in Info.plist after `wrangler deploy`, or run `scripts/setup-clicky-worker.sh`.
    static var workerBaseURL: String {
        AppBundleConfiguration.stringValue(forKey: "ClickyWorkerBaseURL") ?? placeholderWorkerBaseURL
    }

    static var chatProxyURL: String {
        "\(workerBaseURL)/chat"
    }

    static var ttsProxyURL: String {
        "\(workerBaseURL)/tts"
    }

    static var transcribeTokenProxyURL: String {
        "\(workerBaseURL)/transcribe-token"
    }

    /// True when Info.plist still has the default placeholder URL.
    static var isUsingPlaceholderWorkerURL: Bool {
        workerBaseURL.contains("your-subdomain") || workerBaseURL.contains("your-worker-name")
    }
}

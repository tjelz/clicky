//
//  APISessionUtilities.swift
//  leanring-buddy
//
//  Shared networking utilities used by the API clients (ClaudeAPI, OpenAIAPI,
//  ElevenLabsTTSClient). Centralizes URLSession configuration and TLS warmup
//  so every client gets the same caching/timeout behavior without duplicating
//  the boilerplate.
//

import Foundation

enum APISessionUtilities {

    /// Creates a URLSession configured for large API payloads (images, audio).
    ///
    /// Uses .default (not .ephemeral) so TLS session tickets are cached across
    /// requests. Ephemeral sessions force a full TLS handshake every time,
    /// causing transient -1200 (errSSLPeerHandshakeFail) errors with large
    /// image payloads. URL and cookie caching are disabled so no responses
    /// or credentials are stored on disk.
    static func makeAPIURLSession(
        requestTimeoutSeconds: TimeInterval = 120,
        resourceTimeoutSeconds: TimeInterval = 300
    ) -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = requestTimeoutSeconds
        configuration.timeoutIntervalForResource = resourceTimeoutSeconds
        configuration.waitsForConnectivity = true
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration)
    }

    /// Fires a lightweight HEAD request to the given URL's host to pre-establish
    /// and cache a TLS session ticket. The response is ignored — the TLS
    /// handshake is the goal. Call this once at init time so the first real
    /// API call (often carrying a large image payload) doesn't need a cold
    /// TLS handshake.
    static func warmUpTLSConnection(for apiURL: URL, using session: URLSession) {
        guard var warmupURLComponents = URLComponents(url: apiURL, resolvingAgainstBaseURL: false) else {
            return
        }

        warmupURLComponents.path = "/"
        warmupURLComponents.query = nil
        warmupURLComponents.fragment = nil

        guard let warmupURL = warmupURLComponents.url else {
            return
        }

        var warmupRequest = URLRequest(url: warmupURL)
        warmupRequest.httpMethod = "HEAD"
        warmupRequest.timeoutInterval = 10
        session.dataTask(with: warmupRequest) { _, _, _ in
            // Response doesn't matter — the TLS handshake is the goal
        }.resume()
    }

    // MARK: - HTTP Response Validation

    /// Validates that an HTTP response has a 2xx status code.
    /// Throws a descriptive error including the response body on failure.
    static func validateHTTPResponse(
        _ response: URLResponse,
        data: Data,
        errorDomain: String
    ) throws {
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            let responseBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(
                domain: errorDomain,
                code: statusCode,
                userInfo: [NSLocalizedDescriptionKey: "API Error (\(statusCode)): \(responseBody)"]
            )
        }
    }
}

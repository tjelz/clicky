//
//  OpenAIAPI.swift
//  OpenAI API Implementation
//

import Foundation

/// OpenAI API helper for vision analysis
class OpenAIAPI {
    private let apiKey: String
    private let apiURL: URL
    private let model: String
    private let session: URLSession

    init(apiKey: String, model: String = "gpt-5.2-2025-12-11") {
        self.apiKey = apiKey
        self.apiURL = URL(string: "https://api.openai.com/v1/chat/completions")!
        self.model = model
        self.session = APISessionUtilities.makeAPIURLSession()
        APISessionUtilities.warmUpTLSConnection(for: apiURL, using: session)
    }

    /// Send a vision request to OpenAI with one or more labeled images.
    func analyzeImage(
        images: [(data: Data, label: String)],
        systemPrompt: String,
        conversationHistory: [(userPlaceholder: String, assistantResponse: String)] = [],
        userPrompt: String
    ) async throws -> (text: String, duration: TimeInterval) {
        let startTime = Date()

        // Build request
        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Build messages array
        var messages: [[String: Any]] = []

        // Add system message first
        messages.append([
            "role": "system",
            "content": systemPrompt
        ])

        // Add conversation history
        for (userPlaceholder, assistantResponse) in conversationHistory {
            messages.append(["role": "user", "content": userPlaceholder])
            messages.append(["role": "assistant", "content": assistantResponse])
        }

        // Build current message with all labeled images + prompt
        var contentBlocks: [[String: Any]] = []
        for image in images {
            contentBlocks.append([
                "type": "text",
                "text": image.label
            ])
            contentBlocks.append([
                "type": "image_url",
                "image_url": [
                    "url": "data:image/jpeg;base64,\(image.data.base64EncodedString())"
                ]
            ])
        }
        contentBlocks.append([
            "type": "text",
            "text": userPrompt
        ])
        messages.append(["role": "user", "content": contentBlocks])

        // Build request body
        let body: [String: Any] = [
            "model": model,
            // `max_tokens` is deprecated/incompatible for some newer OpenAI models.
            "max_completion_tokens": 600,
            "messages": messages
        ]

        let bodyData = try JSONSerialization.data(withJSONObject: body)
        request.httpBody = bodyData
        let payloadMB = Double(bodyData.count) / 1_048_576.0
        print("🌐 OpenAI request: \(String(format: "%.1f", payloadMB))MB, \(images.count) image(s)")

        // Send request
        let (data, response) = try await session.data(for: request)

        try APISessionUtilities.validateHTTPResponse(response, data: data, errorDomain: "OpenAIAPI")

        // Parse response
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let choices = json?["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let text = message["content"] as? String else {
            throw NSError(
                domain: "OpenAIAPI",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid response format"]
            )
        }

        let duration = Date().timeIntervalSince(startTime)
        return (text: text, duration: duration)
    }
}

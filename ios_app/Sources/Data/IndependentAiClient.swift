import Foundation
#if canImport(Security)
import Security
#endif

/// Secure iOS Keychain wrapper (CONST-15: zero API keys or Pair-Tokens stored in plaintext UserDefaults).
enum AppllamaKeychain {
    private static let service = "com.vietdung.personal.v2.vault"

    static func save(key: String, value: String) {
        #if canImport(Security)
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(insert as CFDictionary, nil)
        #endif
    }

    static func read(key: String) -> String? {
        #if canImport(Security)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
        #else
        return nil
        #endif
    }
}

private struct OpenAIChatRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }
    let model: String
    let messages: [Message]
    let temperature: Double
}

private struct OpenAIChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable { let content: String }
        let message: Message
    }
    let choices: [Choice]
}

/// Standalone AI Tutor ("Cún") working directly from iPad & iPhone even when PC is powered off.
/// Caches every completed feedback offline for instant review without burning tokens.
@MainActor
final class IndependentAiClient: ObservableObject {
    @Published var baseUrl: String
    @Published var modelName: String
    @Published var apiKeyInput: String
    @Published private(set) var isRequesting: Bool = false
    @Published private(set) var latestFeedback: String = ""
    @Published private(set) var statusNote: String = "Sẵn sàng chấm bài độc lập hoặc dùng bài mẫu Offline."
    @Published private(set) var cachedFeedbackByKey: [String: String] = [:]

    private var activeTask: Task<Void, Never>?
    private let cacheURL: URL

    init() {
        let ud = UserDefaults.standard
        self.baseUrl = ud.string(forKey: "vd2.ai.baseUrl") ?? "https://api.miraiapi.com/v1"
        self.modelName = ud.string(forKey: "vd2.ai.model") ?? "gpt-6-astra"
        self.apiKeyInput = AppllamaKeychain.read(key: "ai_api_key") ?? ""

        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("VietDung2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.cacheURL = dir.appendingPathComponent("ai-offline-cache.json")
        if let data = try? Data(contentsOf: cacheURL),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            self.cachedFeedbackByKey = saved
        }
    }

    var hasConfiguredKey: Bool {
        !apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func saveConfiguration() {
        let trimmedUrl = baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(trimmedUrl, forKey: "vd2.ai.baseUrl")
        UserDefaults.standard.set(trimmedModel, forKey: "vd2.ai.model")
        AppllamaKeychain.save(key: "ai_api_key", value: trimmedKey)
        AppllamaHaptics.success()
        statusNote = trimmedKey.isEmpty
            ? "Đã xóa khóa API khỏi Keychain (chế độ bài mẫu Offline)."
            : "Đã lưu khóa AI an toàn trong iOS Keychain."
    }

    func cancelActive() {
        activeTask?.cancel()
        activeTask = nil
        isRequesting = false
        statusNote = "Đã hủy yêu cầu AI đang chạy."
    }

    func evaluateStudyWork(cacheKey: String, systemRole: String, userPrompt: String, offlineFallback: String) {
        activeTask?.cancel()
        let key = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            latestFeedback = cachedFeedbackByKey[cacheKey] ?? offlineFallback
            statusNote = "Đang hiển thị đáp án chuẩn Offline (chưa nhập khóa API AI riêng)."
            return
        }

        isRequesting = true
        statusNote = "Đang gửi bài trực tiếp tới AI (\(modelName))..."
        let endpointStr = baseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")) + "/chat/completions"
        let selectedModel = modelName

        activeTask = Task {
            defer { self.isRequesting = false }
            guard let url = URL(string: endpointStr) else {
                self.statusNote = "Địa chỉ API không hợp lệ."
                return
            }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 25
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let body = OpenAIChatRequest(
                model: selectedModel,
                messages: [
                    .init(role: "system", content: systemRole),
                    .init(role: "user", content: userPrompt)
                ],
                temperature: 0.35
            )
            req.httpBody = try? JSONEncoder().encode(body)

            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                try Task.checkCancellation()
                guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let parsed = try? JSONDecoder().decode(OpenAIChatResponse.self, from: data),
                      let answer = parsed.choices.first?.message.content, !answer.isEmpty else {
                    self.latestFeedback = self.cachedFeedbackByKey[cacheKey] ?? offlineFallback
                    self.statusNote = "Máy chủ AI tạm bận — đã mở bản lưu Offline dự phòng."
                    return
                }
                self.latestFeedback = answer
                self.cachedFeedbackByKey[cacheKey] = answer
                if let encoded = try? JSONEncoder().encode(self.cachedFeedbackByKey) {
                    try? encoded.write(to: self.cacheURL, options: .atomic)
                }
                self.statusNote = "Đã chấm xong & lưu Offline trên thiết bị."
                AppllamaHaptics.success()
            } catch is CancellationError {
                return
            } catch {
                self.latestFeedback = self.cachedFeedbackByKey[cacheKey] ?? offlineFallback
                self.statusNote = "Không có mạng — đã mở đáp án mẫu Offline trên máy."
            }
        }
    }
}

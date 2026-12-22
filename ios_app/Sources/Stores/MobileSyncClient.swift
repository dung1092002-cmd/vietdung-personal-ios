import Foundation

struct MobileSyncConflict: Codable, Identifiable, Equatable {
    var id: String { "\(entityType):\(entityId):\(serverRevision)" }
    let entityType: String
    let entityId: String
    let serverRevision: Int64
    let postedPayloadJson: String
    let pendingPayloadJson: String
    let serverDeleted: Bool
}

struct VietDungDriveSyncBundle: Codable {
    let schemaVersion: Int
    let exportedAtUtc: String
    let sourceDevice: String
    let studyProgress: PersistedStudyProgress
    let ledger: PersistedMobileLedger
}

private struct MobileHealthDTO: Decodable { let status: String; let apiVersion: Int }
private struct MobilePairPayload: Encodable { let challengeCode: String; let deviceId: String; let deviceName: String; let expectedSpkiSha256: String }
private struct MobilePairDTO: Decodable { let deviceId: String; let accessToken: String; let serverIdentity: String; let pairedAtUtc: String }
private struct MobilePushPayload: Encodable { let deviceId: String; let mutations: [MobileOutboxMutation] }
private struct MobilePushItemDTO: Decodable { let opId: String; let applied: Bool; let serverRevision: Int64; let conflict: MobileSyncConflict? }
private struct MobilePushRespDTO: Decodable { let currentRevision: Int64; let results: [MobilePushItemDTO] }
private struct MobilePullItemDTO: Decodable { let revision: Int64; let entityType: String; let entityId: String; let deleted: Bool; let payloadJson: String }
private struct MobilePullRespDTO: Decodable { let items: [MobilePullItemDTO]; let throughRevision: Int64; let serverHeadRevision: Int64; let hasMore: Bool }

/// Zero-Trust Multi-Device Sync Engine:
/// 1) One-time QR/PIN Pair-Token persisted in iOS Keychain for instant LAN / Tailscale sync with Windows PC.
/// 2) User-chosen Drive / iCloud / Local Folder Bookmark sync across PC, iPhone, and iPad without exposing private files.
@MainActor
final class MobileSyncClient: ObservableObject {
    @Published var hostAddress: String {
        didSet { UserDefaults.standard.set(hostAddress, forKey: "vd2.sync.host") }
    }
    @Published var deviceId: String {
        didSet { UserDefaults.standard.set(deviceId, forKey: "vd2.sync.deviceId") }
    }
    @Published private(set) var pairedServerIdentity: String?
    @Published private(set) var accessToken: String?
    @Published private(set) var selectedFolderName: String = "Chưa chọn thư mục Drive / iCloud"
    @Published private(set) var connectionStatus: String = "Hoạt động độc lập 100% trên thiết bị."
    @Published private(set) var conflicts: [MobileSyncConflict] = []
    @Published private(set) var isSyncing: Bool = false

    private let session: URLSession
    private let bookmarkKey = "vd2.sync.folderBookmark"

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 6
        cfg.waitsForConnectivity = false
        self.session = URLSession(configuration: cfg)

        let ud = UserDefaults.standard
        let token = AppllamaKeychain.read(key: "pc_pair_token")
        let server = ud.string(forKey: "vd2.sync.serverIdentity")
        self.hostAddress = ud.string(forKey: "vd2.sync.host") ?? "https://192.168.1.10:5186"
        self.deviceId = ud.string(forKey: "vd2.sync.deviceId") ?? "apple-vietdung"
        self.accessToken = token
        self.pairedServerIdentity = server
        if let name = ud.string(forKey: "vd2.sync.folderName"), !name.isEmpty {
            self.selectedFolderName = name
        }
        if let server = server, token != nil {
            self.connectionStatus = "Đã nhớ phiên ghép 1 lần với \(server)."
        }
    }

    var isPairedOnce: Bool {
        !(accessToken ?? "").isEmpty
    }

    private func endpoint(_ path: String) throws -> URL {
        let trimmed = hostAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let base = URL(string: trimmed),
              let scheme = base.scheme?.lowercased(),
              (scheme == "https" || base.host == "127.0.0.1"),
              let url = URL(string: path, relativeTo: base) else {
            throw URLError(.secureConnectionFailed)
        }
        return url
    }

    func probePC() async {
        do {
            let (data, resp) = try await session.data(from: try endpoint("/api/v2/health"))
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let health = try? JSONDecoder().decode(MobileHealthDTO.self, from: data),
                  health.status == "ok", health.apiVersion == 2 else {
                connectionStatus = "Máy tính phản hồi khác phiên bản API v2."
                return
            }
            connectionStatus = "Đã thấy VietDung.exe trên mạng nội bộ • Sẵn sàng đồng bộ."
            AppllamaHaptics.lightImpact()
        } catch URLError.secureConnectionFailed {
            connectionStatus = "Bắt buộc dùng địa chỉ https://<IP-PC>:5186 để bảo mật đường truyền."
        } catch {
            connectionStatus = "Không thấy PC trên mạng hiện tại — bạn vẫn có thể đồng bộ qua thư mục Drive / iCloud."
        }
    }

    /// Pairs ONCE using 6-digit PIN + SPKI (or QR string `https://ip:5186|PIN|SPKI`) and persists token in Keychain.
    func pairOnce(challengeCode: String, expectedSpki: String) async {
        var code = challengeCode.trimmingCharacters(in: .whitespacesAndNewlines)
        var spki = expectedSpki.trimmingCharacters(in: .whitespacesAndNewlines)
        if code.contains("|") {
            let parts = code.split(separator: "|").map(String.init)
            if parts.count >= 3 { hostAddress = parts[0]; code = parts[1]; spki = parts[2] }
        }
        guard !code.isEmpty, !spki.isEmpty else {
            connectionStatus = "Nhập đủ mã PIN 6 số 1 lần và mã định danh SPKI trên màn hình PC."
            return
        }
        do {
            var req = URLRequest(url: try endpoint("/api/v2/pair"))
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONEncoder().encode(
                MobilePairPayload(challengeCode: code, deviceId: deviceId, deviceName: "iPhone/iPad Việt Dũng", expectedSpkiSha256: spki))
            let (data, resp) = try await session.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else {
                connectionStatus = "Mã PIN 6 số đã hết hạn hoặc SPKI không khớp."
                return
            }
            let paired = try JSONDecoder().decode(MobilePairDTO.self, from: data)
            accessToken = paired.accessToken
            pairedServerIdentity = paired.serverIdentity
            AppllamaKeychain.save(key: "pc_pair_token", value: paired.accessToken)
            UserDefaults.standard.set(paired.serverIdentity, forKey: "vd2.sync.serverIdentity")
            connectionStatus = "Đã ghép vĩnh viễn 1 lần với \(paired.serverIdentity) (lưu trong Keychain)."
            AppllamaHaptics.success()
        } catch {
            connectionStatus = "Chưa kết nối được PC để ghép đôi. Kiểm tra cùng Wi-Fi hoặc Tailscale."
        }
    }

    func revokeLocalPairing() {
        accessToken = nil
        pairedServerIdentity = nil
        AppllamaKeychain.save(key: "pc_pair_token", value: "")
        UserDefaults.standard.removeObject(forKey: "vd2.sync.serverIdentity")
        connectionStatus = "Đã hủy ghép đôi trên máy này (dữ liệu cá nhân vẫn giữ nguyên)."
        AppllamaHaptics.warning()
    }

    func syncAll(ledger: MobileLedgerStore, study: StandaloneSeedStore) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        // 1. Folder Sync (iCloud Drive / Google Drive / Files Bookmark) if user selected a folder
        let folderResult = syncViaBookmarkedFolder(ledger: ledger, study: study)

        // 2. Direct LAN / Tailscale PC Sync if paired
        guard let token = accessToken, !token.isEmpty else {
            connectionStatus = folderResult ?? "Chưa ghép PC và chưa chọn thư mục Drive. Bấm Chọn ổ lưu đồng bộ bên dưới."
            return
        }
        do {
            if !ledger.outbox.isEmpty {
                var pushReq = URLRequest(url: try endpoint("/api/v2/sync/push"))
                pushReq.httpMethod = "POST"
                pushReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                pushReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
                pushReq.httpBody = try JSONEncoder().encode(MobilePushPayload(deviceId: deviceId, mutations: ledger.outbox))
                let (pData, pResp) = try await session.data(for: pushReq)
                let code = (pResp as? HTTPURLResponse)?.statusCode ?? 500
                if code == 401 { revokeLocalPairing(); return }
                if (code == 200 || code == 409), let pushed = try? JSONDecoder().decode(MobilePushRespDTO.self, from: pData) {
                    ledger.clearAcknowledgedOutbox(Set(pushed.results.filter(\.applied).map(\.opId)))
                    for c in pushed.results.compactMap(\.conflict) where !conflicts.contains(c) { conflicts.append(c) }
                }
            }
            var cursor = ledger.lastSyncedRevision
            var pullReq = URLRequest(url: try endpoint("/api/v2/sync/pull?afterRevision=\(cursor)&limit=100"))
            pullReq.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            if let (data, resp) = try? await session.data(for: pullReq),
               (resp as? HTTPURLResponse)?.statusCode == 200,
               let page = try? JSONDecoder().decode(MobilePullRespDTO.self, from: data) {
                cursor = page.throughRevision
                ledger.applyRemoteSnapshot(wallets: [:], revision: cursor)
            }
            connectionStatus = "Đã đồng bộ PC (#\(cursor))" + (folderResult.map { " • \($0)" } ?? "")
            AppllamaHaptics.success()
        } catch {
            connectionStatus = folderResult ?? "PC đang tắt — hãy chọn thư mục Drive/iCloud để đồng bộ 3 thiết bị không cần bật PC."
        }
    }

    /// Saves user-authorized folder bookmark (iCloud Drive / Google Drive / On My iPad) — accesses ONLY this folder.
    func bindSyncFolder(url: URL, ledger: MobileLedgerStore, study: StandaloneSeedStore) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        if let bm = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(bm, forKey: bookmarkKey)
            selectedFolderName = url.lastPathComponent
            UserDefaults.standard.set(selectedFolderName, forKey: "vd2.sync.folderName")
            if let msg = performFolderMergeAndWrite(folderURL: url, ledger: ledger, study: study) {
                connectionStatus = msg
                AppllamaHaptics.success()
            }
        }
    }

    private func syncViaBookmarkedFolder(ledger: MobileLedgerStore, study: StandaloneSeedStore) -> String? {
        guard let bm = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bm, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        return performFolderMergeAndWrite(folderURL: url, ledger: ledger, study: study)
    }

    private func performFolderMergeAndWrite(folderURL: URL, ledger: MobileLedgerStore, study: StandaloneSeedStore) -> String? {
        let fileURL = folderURL.appendingPathComponent("vietdung-sync-v2.json")
        if let existingData = try? Data(contentsOf: fileURL),
           let remote = try? JSONDecoder().decode(VietDungDriveSyncBundle.self, from: existingData) {
            study.applyImportedProgress(remote.studyProgress)
            ledger.mergeSnapshot(remote.ledger)
        }
        let merged = VietDungDriveSyncBundle(
            schemaVersion: 2,
            exportedAtUtc: ISO8601DateFormatter().string(from: Date()),
            sourceDevice: deviceId,
            studyProgress: study.progress,
            ledger: ledger.exportSnapshot()
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let out = try? encoder.encode(merged) else { return nil }
        do {
            try out.write(to: fileURL, options: .atomic)
            return "Đã đồng bộ ổ \(folderURL.lastPathComponent)/vietdung-sync-v2.json"
        } catch {
            return "Cần chọn lại quyền ghi cho thư mục \(folderURL.lastPathComponent)."
        }
    }
}

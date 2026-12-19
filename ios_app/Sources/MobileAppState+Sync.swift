import Foundation
import UIKit

extension MobileAppState {

    var hasCloudKey: Bool {
        KeychainVault.load(account: "cloud_sync_key24").count >= 12
    }

    func pairWithQrJson(_ rawJson: String) async -> String {
        guard let data = rawJson.data(using: .utf8),
              let qr = try? JSONDecoder().decode(QrPairingPayloadDto.self, from: data) else {
            return "⚠ Mã QR không đúng định dạng ghép đôi Việt Dũng."
        }
        KeychainVault.save(qr.cloudKey, account: "cloud_sync_key24")
        KeychainVault.save(qr.otaSecret, account: "ota_signing_secret")
        vault.pcName = qr.pc
        vault.lanBaseUrl = qr.lan
        vault.tsBaseUrl = qr.ts
        saveLocalVault()

        for base in [qr.lan, qr.ts] where !base.isEmpty {
            if let url = URL(string: "\(base)/api/v1/pair") {
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.timeoutInterval = 3.5
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                let body = ["pin": qr.pin, "deviceId": deviceRoleId, "deviceName": UIDevice.current.name]
                req.httpBody = try? JSONSerialization.data(withJSONObject: body)
                if let (respData, _) = try? await URLSession.shared.data(for: req),
                   let obj = (try? JSONSerialization.jsonObject(with: respData)) as? [String: Any],
                   let tok = obj["token"] as? String {
                    KeychainVault.save(tok, account: "pc_auth_token")
                    isPcReachable = true
                    _ = await performThreeDeviceSync(notifyUser: false)
                    return "✓ Đã ghép đôi & đồng bộ không dây với PC \(qr.pc)!"
                }
            }
        }
        return "✓ Đã lưu Khóa Giải Mã Cloud từ QR (Đang dùng 5G nên hãy đồng bộ qua Google Drive / iCloud)!"
    }

    @discardableResult
    func performThreeDeviceSync(notifyUser: Bool = false) async -> String {
        isPcReachable = false
        var lanSynced = false
        var folderSynced = false

        vault.sequence += 1
        let localEnv = buildCurrentEnvelope()

        // Channel 1: Direct Wireless LAN / Tailscale 1-Click Sync
        let tok = KeychainVault.load(account: "pc_auth_token")
        let otaKey = KeychainVault.load(account: "ota_signing_secret")
        for base in [vault.lanBaseUrl, vault.tsBaseUrl] where !base.isEmpty && !tok.isEmpty {
            if let syncUrl = URL(string: "\(base)/api/v1/sync/delta") {
                var req = URLRequest(url: syncUrl)
                req.httpMethod = "POST"
                req.timeoutInterval = 2.8
                req.setValue(tok, forHTTPHeaderField: "X-VD-Token")
                req.httpBody = try? JSONEncoder().encode(localEnv)
                if let (d, r) = try? await URLSession.shared.data(for: req),
                   (r as? HTTPURLResponse)?.statusCode == 200,
                   let merged = try? JSONDecoder().decode(DeviceSyncEnvelopeDto.self, from: d) {
                    isPcReachable = true
                    lanSynced = true
                    applyMergedEnvelope(merged)
                    await fetchWirelessOtaBundle(baseUrl: base, token: tok, otaSecret: otaKey)
                    break
                }
            }
        }

        // Channel 2: Automatic Security-Scoped Cloud Folder (iCloud Drive / Local Drive)
        let cloudKey = KeychainVault.load(account: "cloud_sync_key24")
        if ScopedDriveFolderBookmark.shared.isAuthorized && !cloudKey.isEmpty {
            for peerData in ScopedDriveFolderBookmark.shared.readAllPeerMailboxes(excluding: ownMailboxFileName) {
                if let peerEnv = try? VdupkSwiftCrypto.decryptVdupkJson(DeviceSyncEnvelopeDto.self, data: peerData, secret: cloudKey) {
                    applyMergedEnvelope(peerEnv)
                }
            }
            if let otaData = ScopedDriveFolderBookmark.shared.readFile(named: "ota_bundle.vdupk"),
               let ota = try? VdupkSwiftCrypto.decryptVdupkJson(SignedOtaBundleDto.self, data: otaData, secret: cloudKey),
               (otaKey.isEmpty || VdupkSwiftCrypto.verifyOtaHmacHex(secret: otaKey, html: ota.HtmlPayload, expectedHex: ota.HmacSha256Hex)) {
                vault.otaVersion = ota.Version
                vault.verifiedOtaHtml = ota.HtmlPayload
            }
            if let encOwn = try? VdupkSwiftCrypto.encryptVdupkJson(buildCurrentEnvelope(), secret: cloudKey) {
                folderSynced = ScopedDriveFolderBookmark.shared.writeOwnMailbox(named: ownMailboxFileName, data: encOwn)
            }
        }

        let fmt = DateFormatter(); fmt.dateFormat = "HH:mm:ss"
        let nowStr = fmt.string(from: Date())
        let verdict: String

        if lanSynced {
            verdict = "✓ Đồng bộ Wi-Fi với PC lúc \(nowStr) (\(activeTransactions.count) GD)"
            vault.lastSyncSummary = verdict
        } else if folderSynced {
            verdict = "✓ Đồng bộ ổ '\(ScopedDriveFolderBookmark.shared.folderName)' lúc \(nowStr)"
            vault.lastSyncSummary = verdict
        } else if cloudKey.isEmpty && tok.isEmpty {
            verdict = "⚠ Chưa ghép đôi QR hoặc dán Khóa Giải Mã 24 ký tự từ PC!"
        } else {
            verdict = "ℹ Ngoài Wi-Fi PC (5G): Hãy bấm 'Nhận / Lưu Google Drive' hoặc chọn ổ iCloud!"
        }

        saveLocalVault()
        if notifyUser { toastBanner = verdict }
        return verdict
    }

    /// Channel 3: Google Drive File-Mode Import (Unlocks grayed-out Google Drive on iOS!)
    func importFromGoogleDriveFiles(_ urls: [URL]) -> String {
        let cloudKey = KeychainVault.load(account: "cloud_sync_key24")
        guard cloudKey.count >= 12 else {
            return "⚠ Chưa có Khóa Giải Mã 24 ký tự! Hãy Quét QR PC hoặc dán Khóa ở mục dưới trước."
        }
        let otaKey = KeychainVault.load(account: "ota_signing_secret")
        var imported = 0
        for u in urls {
            guard let raw = try? Data(contentsOf: u) else { continue }
            if let env = try? VdupkSwiftCrypto.decryptVdupkJson(DeviceSyncEnvelopeDto.self, data: raw, secret: cloudKey) {
                applyMergedEnvelope(env)
                imported += 1
            } else if let ota = try? VdupkSwiftCrypto.decryptVdupkJson(SignedOtaBundleDto.self, data: raw, secret: cloudKey),
                      (otaKey.isEmpty || VdupkSwiftCrypto.verifyOtaHmacHex(secret: otaKey, html: ota.HtmlPayload, expectedHex: ota.HmacSha256Hex)) {
                vault.otaVersion = ota.Version
                vault.verifiedOtaHtml = ota.HtmlPayload
                imported += 1
            }
        }
        guard imported > 0 else {
            return "⚠ Không giải mã được tệp (Hãy chọn đúng file .vdupk và kiểm tra Khóa 24 ký tự)."
        }
        let fmt = DateFormatter(); fmt.dateFormat = "HH:mm:ss"
        vault.lastSyncSummary = "Đồng bộ Google Drive lúc \(fmt.string(from: Date()))"
        saveLocalVault()
        return "✓ Đã gộp thành công \(imported) tệp đồng bộ từ Google Drive!"
    }

    func prepareGoogleDriveExportUrl() -> (url: URL?, error: String?) {
        let cloudKey = KeychainVault.load(account: "cloud_sync_key24")
        guard cloudKey.count >= 12 else {
            return (nil, "⚠ Chưa có Khóa Giải Mã 24 ký tự! Hãy Quét QR PC hoặc dán Khóa trước.")
        }
        vault.sequence += 1
        guard let enc = try? VdupkSwiftCrypto.encryptVdupkJson(buildCurrentEnvelope(), secret: cloudKey) else {
            return (nil, "⚠ Lỗi đóng gói hộp thư mã hóa.")
        }
        let outUrl = FileManager.default.temporaryDirectory.appendingPathComponent(ownMailboxFileName)
        do {
            try enc.write(to: outUrl, options: .atomic)
            saveLocalVault()
            return (outUrl, nil)
        } catch {
            return (nil, "⚠ Không thể tạo tệp tạm để xuất.")
        }
    }

    private func fetchWirelessOtaBundle(baseUrl: String, token: String, otaSecret: String) async {
        guard let u = URL(string: "\(baseUrl)/api/v1/ota/bundle") else { return }
        var req = URLRequest(url: u); req.timeoutInterval = 2.5
        req.setValue(token, forHTTPHeaderField: "X-VD-Token")
        guard let (d, _) = try? await URLSession.shared.data(for: req),
              let bundle = try? JSONDecoder().decode(SignedOtaBundleDto.self, from: d),
              (otaSecret.isEmpty || VdupkSwiftCrypto.verifyOtaHmacHex(secret: otaSecret, html: bundle.HtmlPayload, expectedHex: bundle.HmacSha256Hex)) else { return }
        vault.otaVersion = bundle.Version
        vault.verifiedOtaHtml = bundle.HtmlPayload
    }

    func buildCurrentEnvelope() -> DeviceSyncEnvelopeDto {
        DeviceSyncEnvelopeDto(
            Format: "VIETDUNG_SYNC_V4", DeviceId: deviceRoleId, Sequence: vault.sequence,
            ExportedAtUtc: ISO8601DateFormatter().string(from: Date()), OtaBundleVersion: vault.otaVersion,
            Transactions: vault.transactions, OpeningBalances: vault.openingBalances,
            MasteredTerms: Array(vault.masteredTerms), CompletedLessons: Array(vault.completedLessons))
    }

    func applyMergedEnvelope(_ incoming: DeviceSyncEnvelopeDto) {
        var map = Dictionary(uniqueKeysWithValues: vault.transactions.map { ($0.Id, $0) })
        for tx in incoming.Transactions {
            if let cur = map[tx.Id] {
                if tx.UpdatedAtUtc > cur.UpdatedAtUtc || (tx.UpdatedAtUtc == cur.UpdatedAtUtc && tx.IsDeleted) { map[tx.Id] = tx }
            } else { map[tx.Id] = tx }
        }
        vault.transactions = Array(map.values)
        vault.masteredTerms.formUnion(incoming.MasteredTerms.map { $0.lowercased() })
        vault.completedLessons.formUnion(incoming.CompletedLessons)
        for (k, v) in incoming.OpeningBalances { vault.openingBalances[k] = v }
    }
}

import Foundation
import UIKit

extension MobileAppState {

    func pairWithQrJson(_ rawJson: String) async -> String {
        guard let data = rawJson.data(using: .utf8),
              let qr = try? JSONDecoder().decode(QrPairingPayloadDto.self, from: data) else {
            return "Mã QR không đúng định dạng ghép đôi Việt Dũng."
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
                req.timeoutInterval = 3.0
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                let body = ["pin": qr.pin, "deviceId": deviceRoleId, "deviceName": UIDevice.current.name]
                req.httpBody = try? JSONSerialization.data(withJSONObject: body)
                if let (respData, _) = try? await URLSession.shared.data(for: req),
                   let obj = (try? JSONSerialization.jsonObject(with: respData)) as? [String: Any],
                   let tok = obj["token"] as? String {
                    KeychainVault.save(tok, account: "pc_auth_token")
                    isPcReachable = true
                    await performThreeDeviceSync()
                    return "✓ Đã ghép đôi bảo mật thành công với máy tính \(qr.pc)!"
                }
            }
        }
        return "✓ Đã nhận Khóa Giải Mã Google Drive & OTA từ QR!"
    }

    func performThreeDeviceSync() async {
        vault.sequence += 1
        let localEnv = buildCurrentEnvelope()

        // Channel 1: Direct Wireless LAN / Tailscale 1-Click Sync + Live Signed OTA Bundle
        let tok = KeychainVault.load(account: "pc_auth_token")
        let otaKey = KeychainVault.load(account: "ota_signing_secret")
        for base in [vault.lanBaseUrl, vault.tsBaseUrl] where !base.isEmpty && !tok.isEmpty {
            if let syncUrl = URL(string: "\(base)/api/v1/sync/delta") {
                var req = URLRequest(url: syncUrl)
                req.httpMethod = "POST"
                req.timeoutInterval = 2.5
                req.setValue(tok, forHTTPHeaderField: "X-VD-Token")
                req.httpBody = try? JSONEncoder().encode(localEnv)
                if let (d, r) = try? await URLSession.shared.data(for: req),
                   (r as? HTTPURLResponse)?.statusCode == 200,
                   let merged = try? JSONDecoder().decode(DeviceSyncEnvelopeDto.self, from: d) {
                    isPcReachable = true
                    applyMergedEnvelope(merged)
                    await fetchWirelessOtaBundle(baseUrl: base, token: tok, otaSecret: otaKey)
                }
            }
        }

        // Channel 2: 3-Device Encrypted Google Drive Mailboxes (.vdupk AES-256 + HMAC-SHA256)
        let cloudKey = KeychainVault.load(account: "cloud_sync_key24")
        if ScopedDriveFolderBookmark.shared.isAuthorized && !cloudKey.isEmpty {
            for peerData in ScopedDriveFolderBookmark.shared.readAllPeerMailboxes(excluding: ownMailboxFileName) {
                if let peerEnv = try? VdupkSwiftCrypto.decryptVdupkJson(DeviceSyncEnvelopeDto.self, data: peerData, secret: cloudKey) {
                    applyMergedEnvelope(peerEnv)
                }
            }
            if let otaData = ScopedDriveFolderBookmark.shared.readFile(named: "ota_bundle.vdupk"),
               let ota = try? VdupkSwiftCrypto.decryptVdupkJson(SignedOtaBundleDto.self, data: otaData, secret: cloudKey),
               VdupkSwiftCrypto.verifyOtaHmacHex(secret: otaKey, html: ota.HtmlPayload, expectedHex: ota.HmacSha256Hex) {
                vault.otaVersion = ota.Version
                vault.verifiedOtaHtml = ota.HtmlPayload
            }
            if let encOwn = try? VdupkSwiftCrypto.encryptVdupkJson(buildCurrentEnvelope(), secret: cloudKey) {
                _ = ScopedDriveFolderBookmark.shared.writeOwnMailbox(named: ownMailboxFileName, data: encOwn)
            }
        }

        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        vault.lastSyncSummary = "Đồng bộ lúc \(fmt.string(from: Date())) • OTA v\(vault.otaVersion)"
        saveLocalVault()
    }

    private func fetchWirelessOtaBundle(baseUrl: String, token: String, otaSecret: String) async {
        guard let u = URL(string: "\(baseUrl)/api/v1/ota/bundle") else { return }
        var req = URLRequest(url: u)
        req.timeoutInterval = 2.5
        req.setValue(token, forHTTPHeaderField: "X-VD-Token")
        guard let (d, _) = try? await URLSession.shared.data(for: req),
              let bundle = try? JSONDecoder().decode(SignedOtaBundleDto.self, from: d),
              VdupkSwiftCrypto.verifyOtaHmacHex(secret: otaSecret, html: bundle.HtmlPayload, expectedHex: bundle.HmacSha256Hex) else { return }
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

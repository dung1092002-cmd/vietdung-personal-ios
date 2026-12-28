import Foundation

struct SideStoreRemoteVersion {
    let version: String
    let buildVersion: String
    let downloadUrl: URL
    let localizedDescription: String
}

/// Wireless SideStore / AltStore feed checker (public GitHub source, zero personal Drive URLs).
@MainActor
final class SideStoreUpdateChecker: ObservableObject {
    static let feedUrlString = "https://raw.githubusercontent.com/dung1092002-cmd/vietdung-personal-ios/main/sidestore-source.json"
    static let fallbackIpaUrlString = "https://github.com/dung1092002-cmd/vietdung-personal-ios/releases/download/v2.11.0/VietDung2.ipa"

    @Published private(set) var isChecking: Bool = false
    @Published private(set) var remoteVersion: SideStoreRemoteVersion? = nil
    @Published private(set) var statusText: String = ""

    static func sidestoreSourceSchemeUrl() -> URL? {
        guard let encoded = feedUrlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "sidestore://source?url=\(encoded)")
    }

    static func sidestoreInstallSchemeUrl(ipaUrlString: String, scheme: String = "sidestore") -> URL? {
        guard let encoded = ipaUrlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "\(scheme)://install?url=\(encoded)")
    }

    func checkNow(currentVersion: String, currentBuild: String) async {
        guard !isChecking else { return }
        isChecking = true
        statusText = "Đang kiểm tra nguồn cập nhật không dây SideStore…"
        defer { isChecking = false }

        guard let url = URL(string: Self.feedUrlString) else {
            statusText = "Đường dẫn nguồn SideStore không hợp lệ."
            return
        }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                statusText = "Chưa đọc được nguồn SideStore (kiểm tra mạng hoặc chờ phát hành tag v2.4.0)."
                return
            }
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let apps = obj["apps"] as? [[String: Any]],
                  let first = apps.first,
                  let versions = first["versions"] as? [[String: Any]],
                  let latest = versions.first,
                  let ver = latest["version"] as? String,
                  let dlStr = latest["downloadURL"] as? String,
                  let dlUrl = URL(string: dlStr) else {
                statusText = "Nguồn SideStore chưa có bản phát hành hợp lệ."
                return
            }
            let bVer = (latest["buildVersion"] as? String) ?? ver
            let desc = (latest["localizedDescription"] as? String) ?? ""
            remoteVersion = SideStoreRemoteVersion(version: ver, buildVersion: bVer, downloadUrl: dlUrl, localizedDescription: desc)
            let isNewer = Self.isRemoteNewer(remoteVer: ver, remoteBuild: bVer, localVer: currentVersion, localBuild: currentBuild)
            statusText = isNewer
                ? "Đã có bản mới v\(ver) (build \(bVer))! Bấm Cập nhật ngay qua SideStore."
                : "Bạn đang dùng bản mới nhất v\(currentVersion) (build \(currentBuild))."
        } catch {
            statusText = "Không kết nối được nguồn SideStore: \(error.localizedDescription)"
        }
    }

    static func isRemoteNewer(remoteVer: String, remoteBuild: String, localVer: String, localBuild: String) -> Bool {
        if let rb = Int(remoteBuild), let lb = Int(localBuild), rb != lb { return rb > lb }
        return remoteVer.compare(localVer, options: .numeric) == .orderedDescending
    }
}

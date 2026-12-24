import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct AppUpdateSettingsCard: View {
    let onExportBackupNow: () -> Void

    private static let driveLinkStorageKey = "vd2.settings.privateDriveUpdateUrl"

    @StateObject private var checker = SideStoreUpdateChecker()
    @State private var driveUrlInput: String = UserDefaults.standard.string(forKey: driveLinkStorageKey) ?? ""
    @State private var savedDriveUrl: String = UserDefaults.standard.string(forKey: driveLinkStorageKey) ?? ""
    @State private var statusBanner: String = ""

    private var appMarketingVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.4.0"
    }

    private var appBuildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "240"
    }

    private var appBundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.vietdung.personal.v2"
    }

    private var validatedDriveUrl: URL? {
        Self.parsePrivateGoogleDriveUrl(savedDriveUrl)
    }

    static func parsePrivateGoogleDriveUrl(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              (host == "drive.google.com" || host.hasSuffix(".drive.google.com")) else {
            return nil
        }
        return url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Label("Cài đặt > Cập nhật không dây & Bảo toàn dữ liệu", systemImage: "arrow.down.app.fill")
                    .font(.headline)
                Spacer()
                Text("v\(appMarketingVersion) (\(appBuildNumber))")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(AppllamaTokens.Semantic.surfaceSubtle)
                    .clipShape(Capsule(style: .continuous))
                    .appllamaTabular()
            }

            Text("Bundle ID cố định: \(appBundleIdentifier) (cài đè không mất dữ liệu)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppllamaTokens.Semantic.accent)
                .textSelection(.enabled)

            sideStoreWirelessPanel
            privateDrivePanel
            backupGuidancePanel

            if !statusBanner.isEmpty {
                Text(statusBanner)
                    .font(.caption)
                    .foregroundStyle(AppllamaTokens.Semantic.positive)
            }
        }
        .appllamaCard()
    }

    private var sideStoreWirelessPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Cập nhật không dây 1 chạm qua SideStore (Không cần dây / PC)", systemImage: "wifi.circle.fill")
                .font(.caption.weight(.bold))
            Text("Chỉ cần bật VPN cục bộ SideStore (StosVPN/WireGuard) rồi nhấn nút dưới để cài đè bản mới giữ nguyên 100% dữ liệu.")
                .font(.caption2).foregroundStyle(.secondary)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { updateViaSideStoreBtn; addSourceBtn }
                VStack(alignment: .leading, spacing: 8) { updateViaSideStoreBtn; addSourceBtn }
            }

            HStack(spacing: 8) {
                Button {
                    Task { await checker.checkNow(currentVersion: appMarketingVersion, currentBuild: appBuildNumber) }
                } label: {
                    Label(checker.isChecking ? "Đang kiểm tra…" : "Kiểm tra bản mới", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }.buttonStyle(.bordered).disabled(checker.isChecking)

                Button {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = SideStoreUpdateChecker.feedUrlString
                    #endif
                    statusBanner = "Đã chép link nguồn SideStore vào bộ nhớ tạm."
                    AppllamaHaptics.selection()
                } label: {
                    Label("Chép link nguồn", systemImage: "doc.on.doc").font(.caption.weight(.semibold))
                }.buttonStyle(.bordered)
            }

            if !checker.statusText.isEmpty {
                Text(checker.statusText).font(.caption2).foregroundStyle(AppllamaTokens.Semantic.accent)
            }
        }
        .appllamaSubPanel()
    }

    private var updateViaSideStoreBtn: some View {
        Button { triggerWirelessInstall() } label: {
            Label("Cập nhật ngay qua SideStore", systemImage: "arrow.down.circle.fill")
                .font(.caption.weight(.bold))
        }.buttonStyle(.borderedProminent)
    }

    private var addSourceBtn: some View {
        Button {
            #if canImport(UIKit)
            if let srcUrl = SideStoreUpdateChecker.sidestoreSourceSchemeUrl() {
                UIApplication.shared.open(srcUrl) { ok in
                    statusBanner = ok
                        ? "Đang thêm nguồn tự động vào SideStore."
                        : "Chưa mở được SideStore — hãy bấm \"Chép link nguồn\" rồi dán vào mục Sources trong SideStore."
                }
            }
            #endif
        } label: {
            Label("Thêm Nguồn (1 lần)", systemImage: "plus.app").font(.caption.weight(.semibold))
        }.buttonStyle(.bordered)
    }

    private func triggerWirelessInstall() {
        let ipaUrl = checker.remoteVersion?.downloadUrl.absoluteString ?? SideStoreUpdateChecker.fallbackIpaUrlString
        #if canImport(UIKit)
        if let ssUrl = SideStoreUpdateChecker.sidestoreInstallSchemeUrl(ipaUrlString: ipaUrl, scheme: "sidestore") {
            UIApplication.shared.open(ssUrl) { ok in
                if ok {
                    statusBanner = "Đang chuyển bản VietDung2.ipa sang SideStore để cài đè không dây."
                    AppllamaHaptics.success()
                } else if let altUrl = SideStoreUpdateChecker.sidestoreInstallSchemeUrl(ipaUrlString: ipaUrl, scheme: "altstore") {
                    UIApplication.shared.open(altUrl) { altOk in
                        if !altOk, let webUrl = URL(string: ipaUrl) { UIApplication.shared.open(webUrl) }
                        statusBanner = altOk ? "Đang chuyển sang AltStore." : "Đã mở link tải VietDung2.ipa trực tiếp."
                    }
                }
            }
        }
        #endif
    }

    private var privateDrivePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Liên kết thư mục UPDATE VIETDUNG riêng (chỉ lưu cục bộ trên máy này):")
                .font(.caption.weight(.semibold))
            HStack(spacing: 8) {
                TextField("Dán liên kết https://drive.google.com/... riêng của anh", text: $driveUrlInput)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Lưu link") { savePrivateDriveLink() }
                    .buttonStyle(.bordered)
            }

            HStack(spacing: 8) {
                if let validUrl = validatedDriveUrl {
                    Button {
                        AppllamaHaptics.lightImpact()
                        #if canImport(UIKit)
                        UIApplication.shared.open(validUrl)
                        #endif
                    } label: {
                        Label("Mở Google Drive riêng", systemImage: "arrow.up.forward.app.fill")
                    }.buttonStyle(.bordered)

                    Button("Xóa link") {
                        driveUrlInput = ""
                        savedDriveUrl = ""
                        UserDefaults.standard.removeObject(forKey: Self.driveLinkStorageKey)
                        statusBanner = "Đã xóa liên kết Google Drive cục bộ trên thiết bị."
                        AppllamaHaptics.selection()
                    }.font(.caption).buttonStyle(.bordered)
                } else {
                    Text("0 URL cá nhân trong mã nguồn công khai — dán link Drive riêng nếu muốn mở nhanh.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .appllamaSubPanel()
    }

    private var backupGuidancePanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Bảo toàn 100% dữ liệu học tập, Piano & Sổ thu chi", systemImage: "shield.lefthalf.filled")
                .font(.caption.weight(.bold))
            Text("Không xóa ứng dụng cũ trước khi cài bản mới; giữ đúng Bundle ID com.vietdung.personal.v2 để iOS bảo toàn nguyên vẹn vùng dữ liệu.")
                .font(.caption2).foregroundStyle(.secondary)
            Button { onExportBackupNow() } label: {
                Label("Sao lưu dự phòng dữ liệu ngay (.json)", systemImage: "externaldrive.badge.checkmark")
                    .font(.caption.weight(.semibold))
            }.buttonStyle(.bordered)
        }
    }

    private func savePrivateDriveLink() {
        let trimmed = driveUrlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let valid = Self.parsePrivateGoogleDriveUrl(trimmed) else {
            statusBanner = "Liên kết chưa hợp lệ — hãy dán đúng địa chỉ bắt đầu bằng https://drive.google.com/..."
            AppllamaHaptics.warning()
            return
        }
        savedDriveUrl = valid.absoluteString
        driveUrlInput = valid.absoluteString
        UserDefaults.standard.set(valid.absoluteString, forKey: Self.driveLinkStorageKey)
        statusBanner = "Đã lưu liên kết thư mục Google Drive riêng cục bộ trên máy."
        AppllamaHaptics.success()
    }
}

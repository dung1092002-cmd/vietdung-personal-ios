import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct AppUpdateSettingsCard: View {
    let onExportBackupNow: () -> Void

    private static let driveLinkStorageKey = "vd2.settings.privateDriveUpdateUrl"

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
                Label("Cài đặt > Cập nhật ứng dụng & Bảo toàn dữ liệu", systemImage: "arrow.down.app.fill")
                    .font(.headline)
                Spacer()
                Text("v\(appMarketingVersion) (\(appBuildNumber))")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(AppllamaTokens.Semantic.surfaceSubtle)
                    .clipShape(Capsule(style: .continuous))
                    .appllamaTabular()
            }

            Text("Định danh gói cố định (Bundle ID): \(appBundleIdentifier)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppllamaTokens.Semantic.accent)
                .textSelection(.enabled)

            VStack(alignment: .leading, spacing: 8) {
                Text("Liên kết thư mục UPDATE VIETDUNG riêng (Google Drive của chủ app — chỉ lưu cục bộ trên máy này):")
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
                            Label("Mở thư mục Google Drive riêng", systemImage: "arrow.up.forward.app.fill")
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Xóa link") {
                            driveUrlInput = ""
                            savedDriveUrl = ""
                            UserDefaults.standard.removeObject(forKey: Self.driveLinkStorageKey)
                            statusBanner = "Đã xóa liên kết Google Drive cục bộ trên thiết bị."
                            AppllamaHaptics.selection()
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)
                    } else {
                        Text("Chưa gắn liên kết Drive riêng (không nhúng sẵn URL cá nhân vào mã nguồn công khai). Dán link thư mục UPDATE VIETDUNG của anh ở trên để mở nhanh 1 chạm.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .appllamaSubPanel()

            VStack(alignment: .leading, spacing: 6) {
                Label("Hướng dẫn cập nhật giữ nguyên 100% dữ liệu học tập, Piano & Sổ thu chi", systemImage: "shield.lefthalf.filled")
                    .font(.caption.weight(.bold))
                Text("1. Không xóa ứng dụng Việt Dũng cũ trên iPad/iPhone trước khi cài bản mới.\n2. Tải tệp VietDung2.ipa từ thư mục UPDATE VIETDUNG riêng và cài đè trực tiếp qua SideStore / AltStore / Sideloadly (giữ đúng Bundle ID com.vietdung.personal.v2 để iOS bảo toàn nguyên vẹn vùng dữ liệu).\n3. Khuyến nghị bấm Sao lưu dự phòng trước mỗi lần nâng cấp lớn.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Button {
                    onExportBackupNow()
                } label: {
                    Label("Sao lưu dự phòng dữ liệu ngay (.json)", systemImage: "externaldrive.badge.checkmark")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }

            if !statusBanner.isEmpty {
                Text(statusBanner)
                    .font(.caption)
                    .foregroundStyle(AppllamaTokens.Semantic.positive)
            }
        }
        .appllamaCard()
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

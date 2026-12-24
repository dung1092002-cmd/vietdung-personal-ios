#if canImport(UIKit)
import UIKit
#endif
import SwiftUI
import UniformTypeIdentifiers

struct SyncBundleFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { self.data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct SyncAndSecurityView: View {
    @ObservedObject var sync: MobileSyncClient
    @ObservedObject var ledger: MobileLedgerStore
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient
    var openUtilities: (() -> Void)? = nil

    @AppStorage("vd2.settings.themeMode") private var themeMode: String = "system"
    @AppStorage("vd2.settings.keepScreenAwake") private var keepScreenAwake: Bool = true
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var pinInput: String = ""
    @State private var spkiInput: String = ""
    @State private var showFolderPicker: Bool = false
    @State private var showJsonImporter: Bool = false
    @State private var showJsonExporter: Bool = false
    @State private var exportDocument: SyncBundleFileDocument?
    @State private var confirmRevoke: Bool = false
    @State private var fileNotice: String = ""

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                displayAndAwakeCard
                AppUpdateSettingsCard { prepareExportBundle() }
                ContentUpdateCardView(study: study)
                syncStatusCard
                multiDeviceDriveSyncCard
                pcOneTimePairingCard
                independentAiVaultCard
            }
            .appllamaReadableColumn(isRegular: isRegular, maxWidth: 920)
        }
        .refreshable {
            await sync.syncAll(ledger: ledger, study: study)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Cài đặt & Đồng bộ")
        .navigationBarTitleDisplayMode(.large)
        .fileImporter(isPresented: $showFolderPicker, allowedContentTypes: [.folder]) { if case let .success(u) = $0 { sync.bindSyncFolder(url: u, ledger: ledger, study: study) } }
        .fileImporter(isPresented: $showJsonImporter, allowedContentTypes: [.json]) { if case let .success(u) = $0 { importPortableBundle(from: u) } }
        .fileExporter(isPresented: $showJsonExporter, document: exportDocument, contentType: .json, defaultFilename: "vietdung-sync-v2.json") { if case .success = $0 { fileNotice = "Đã xuất tệp đồng bộ an toàn lên ổ bạn chọn (Google Drive / iCloud)."; AppllamaHaptics.success() } }
        .confirmationDialog("Hủy ghép đôi 1 lần với máy tính này?", isPresented: $confirmRevoke, titleVisibility: .visible) {
            Button("Thu hồi phiên ghép PC", role: .destructive) { sync.revokeLocalPairing() }
            Button("Giữ nguyên", role: .cancel) {}
        }
    }

    private var displayAndAwakeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Giao diện & Giữ sáng màn hình", systemImage: "sun.max.fill").font(.headline)
            Picker("Chế độ màu", selection: $themeMode) {
                Text("Theo máy").tag("system")
                Text("Nền sáng").tag("light")
                Text("Nền tối").tag("dark")
            }.pickerStyle(.segmented)
            Toggle("Giữ màn hình luôn sáng khi mở app", isOn: $keepScreenAwake).font(.subheadline)
            if let openUtilities {
                Button { openUtilities() } label: { Label("Mở mục Tiện ích", systemImage: "slider.horizontal.3").font(.caption.weight(.semibold)) }.buttonStyle(.bordered)
            }
        }.appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private var syncStatusCard: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Text("Trạng thái Đồng bộ 3 Thiết bị").font(.headline)
            Text(sync.connectionStatus).font(.subheadline).foregroundStyle(.secondary)
            HStack {
                Button { Task { await sync.syncAll(ledger: ledger, study: study) } } label: { Label("Đồng bộ ngay", systemImage: "arrow.clockwise") }.buttonStyle(.borderedProminent).disabled(sync.isSyncing)
                Button("Kiểm tra PC") { Task { await sync.probePC() } }.buttonStyle(.bordered)
            }
        }
        .appllamaCard()
    }

    private var multiDeviceDriveSyncCard: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Chọn Ổ Lưu Đồng Bộ & Cập Nhật (iCloud Drive / Google Drive / Trên máy)", systemImage: "externaldrive.fill.badge.icloud")
                .font(.headline)
            Text("Ổ đang gắn: \(sync.selectedFolderName)")
                .font(.subheadline.weight(.semibold))
            Text("Lưu ý trên iOS: Ứng dụng chỉ đọc/ghi đúng thư mục hoặc tệp bạn chủ động chọn (Zero-Trust). Nếu mục Google Drive bị mờ khi chọn cả thư mục (do giới hạn trình cung cấp tệp của Google trên iOS), hãy dùng nút Lưu/Nạp tệp trực tiếp vào thư mục UPDATE VIETDUNG trên Google Drive.")
                .font(.caption).foregroundStyle(.secondary)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { folderBtn; exportDriveBtn; importDriveBtn }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) { folderBtn; exportDriveBtn }
                    importDriveBtn
                }
            }
            if !fileNotice.isEmpty {
                Text(fileNotice).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
            }
        }
        .appllamaCard()
    }

    private var pcOneTimePairingCard: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Ghép Đôi 1 Lần Duy Nhất Với Máy Tính (LAN / Tailscale)", systemImage: "desktopcomputer")
                .font(.headline)
            TextField("Địa chỉ PC (vd: https://192.168.1.10:5186)", text: $sync.hostAddress)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.URL)
                .autocorrectionDisabled()
            if sync.isPairedOnce {
                HStack {
                    Label("Đã lưu khóa ghép vĩnh viễn với \(sync.pairedServerIdentity ?? "PC") trong Keychain.", systemImage: "checkmark.seal.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.positive)
                    Spacer()
                    Button("Hủy ghép", role: .destructive) { confirmRevoke = true }.font(.caption).buttonStyle(.bordered)
                }
            } else {
                TextField("Mã PIN 6 số (hoặc chuỗi QR trên màn hình PC)", text: $pinInput)
                    .textFieldStyle(.roundedBorder).appllamaTabular()
                TextField("Mã định danh bảo mật SPKI của PC", text: $spkiInput)
                    .textFieldStyle(.roundedBorder)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { pairActionBtn; pastePairBtn }
                    VStack(alignment: .leading, spacing: 8) { pairActionBtn; pastePairBtn }
                }
            }
        }
        .appllamaCard()
    }

    private var pairActionBtn: some View {
        Button { Task { await sync.pairOnce(challengeCode: pinInput, expectedSpki: spkiInput) } } label: {
            Label("Ghép đôi 1 lần & Nhớ vào Keychain", systemImage: "link.badge.plus")
        }.buttonStyle(.borderedProminent)
    }
    private var pastePairBtn: some View {
        Button { pasteOneTapFromPC() } label: { Label("Dán chuỗi 1 chạm từ PC", systemImage: "doc.on.clipboard") }.buttonStyle(.bordered)
    }

    private func pasteOneTapFromPC() {
        #if canImport(UIKit)
        let raw = (UIPasteboard.general.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { fileNotice = "Bộ nhớ tạm đang trống — hãy bấm Sao chép trên PC trước."; return }
        if raw.contains("|") {
            let parts = raw.split(separator: "|").map(String.init)
            if parts.count >= 3 { sync.hostAddress = parts[0]; pinInput = parts[1]; spkiInput = parts[2]; fileNotice = "Đã điền sẵn địa chỉ PC, mã ghép & SPKI từ clipboard."; AppllamaHaptics.success(); return }
        }
        pinInput = raw; fileNotice = "Đã dán mã từ clipboard vào ô Mã PIN."
        AppllamaHaptics.selection()
        #endif
    }

    private var independentAiVaultCard: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Kết Nối AI Riêng Độc Lập (Hoạt động kể cả khi tắt PC)", systemImage: "brain.head.profile")
                .font(.headline)
            TextField("API Base URL", text: $ai.baseUrl)
                .textFieldStyle(.roundedBorder).autocorrectionDisabled()
            TextField("Tên Model (vd: gpt-6-astra)", text: $ai.modelName)
                .textFieldStyle(.roundedBorder).autocorrectionDisabled()
            SecureField("API Key (lưu mã hóa trong iOS Keychain)", text: $ai.apiKeyInput)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button { ai.saveConfiguration() } label: {
                    Label("Lưu khóa AI vào Keychain", systemImage: "key.fill")
                }.buttonStyle(.borderedProminent)
                Text(ai.hasConfiguredKey ? "Đã có khóa" : "Chế độ Offline").font(.caption).foregroundStyle(.secondary)
            }
            Text(ai.statusNote).font(.caption).foregroundStyle(.secondary)
        }
        .appllamaCard()
    }

    private var folderBtn: some View {
        Button { showFolderPicker = true } label: { Label("Chọn thư mục", systemImage: "folder.badge.gearshape") }
            .buttonStyle(.borderedProminent).fixedSize(horizontal: true, vertical: false)
    }

    private var exportDriveBtn: some View {
        Button { prepareExportBundle() } label: { Label("Lưu lên Drive", systemImage: "square.and.arrow.up") }
            .buttonStyle(.bordered).fixedSize(horizontal: true, vertical: false)
    }

    private var importDriveBtn: some View {
        Button { showJsonImporter = true } label: { Label("Nạp từ Drive", systemImage: "square.and.arrow.down") }
            .buttonStyle(.bordered).fixedSize(horizontal: true, vertical: false)
    }

    private func prepareExportBundle() {
        let bundle = VietDungDriveSyncBundle(
            schemaVersion: 2,
            exportedAtUtc: ISO8601DateFormatter().string(from: Date()),
            sourceDevice: sync.deviceId,
            studyProgress: study.progress,
            ledger: ledger.exportSnapshot()
        )
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(bundle) {
            exportDocument = SyncBundleFileDocument(data: data)
            showJsonExporter = true
        }
    }

    private func importPortableBundle(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let bundle = try? JSONDecoder().decode(VietDungDriveSyncBundle.self, from: data) else {
            fileNotice = "Tệp không đúng định dạng đồng bộ Việt Dũng v2."
            return
        }
        study.applyImportedProgress(bundle.studyProgress)
        ledger.mergeSnapshot(bundle.ledger)
        fileNotice = "Đã hợp nhất dữ liệu học tập & thu chi từ \(url.lastPathComponent)."
        AppllamaHaptics.success()
    }
}

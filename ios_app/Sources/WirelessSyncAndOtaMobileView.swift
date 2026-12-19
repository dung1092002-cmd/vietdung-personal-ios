import AVFoundation
import SwiftUI
import UIKit
import WebKit

struct WirelessSyncAndOtaMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @State private var showQrScanner = false
    @State private var showFolderPicker = false
    @State private var showGoogleDriveImporter = false
    @State private var exportFileUrl: URL? = nil
    @State private var showGoogleDriveExporter = false
    @State private var showOtaDashboard = false
    @State private var manualCloudKey = ""
    @State private var isSyncing = false
    @State private var syncFeedback = ""

    var body: some View {
        NavigationStack {
            Form {
                // 1. Direct Sync Trigger + Live Honest Feedback
                Section("1. Đồng Bộ Nhanh 3 Thiết Bị") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Bản OTA: v\(appState.vault.otaVersion)")
                                .font(.subheadline.bold()).lineLimit(1)
                            Text(appState.vault.lastSyncSummary)
                                .font(.caption2).foregroundColor(.secondary)
                        }
                        Spacer()
                        Circle()
                            .fill(appState.isPcReachable ? Color.green : Color.orange)
                            .frame(width: 10, height: 10)
                    }

                    Button {
                        isSyncing = true
                        Task {
                            syncFeedback = await appState.performThreeDeviceSync(notifyUser: true)
                            isSyncing = false
                        }
                    } label: {
                        Label(isSyncing ? "Đang đồng bộ..." : "🔄 Đồng Bộ Ngay (Wi-Fi PC / Ổ iCloud)",
                              systemImage: "bolt.horizontal.circle.fill")
                            .font(.subheadline.bold())
                            .lineLimit(1)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSyncing)

                    if !syncFeedback.isEmpty {
                        Text(syncFeedback)
                            .font(.caption.bold())
                            .foregroundColor(syncFeedback.hasPrefix("✓") ? .green : .orange)
                    }

                    if !appState.vault.verifiedOtaHtml.isEmpty {
                        Button {
                            showOtaDashboard = true
                        } label: {
                            Label("Mở Dashboard OTA Từ PC", systemImage: "sparkles.rectangle.stack.fill")
                                .lineLimit(1)
                        }
                    }
                }

                // 2. Google Drive & Cloud Drive Selection (Works on 5G & When PC is Off!)
                Section("2. Chọn Ổ Lưu Đồng Bộ (Google Drive • iCloud • Trên Máy)") {
                    Text("💡 Vì sao nãy mục Google Drive bị mờ? Trên iOS, Google Drive khóa chế độ 'Chọn cả thư mục' và chỉ sáng lên ở chế độ 'Nhận / Lưu tệp .vdupk' bên dưới (còn iCloud Drive thì cho chọn cả thư mục tự động):")
                        .font(.caption2).foregroundColor(.secondary)

                    Button {
                        showGoogleDriveImporter = true
                    } label: {
                        Label("📥 Nhận Dữ Liệu Từ Google Drive (.vdupk)", systemImage: "tray.and.arrow.down.fill")
                            .font(.subheadline.bold()).lineLimit(1)
                    }
                    .tint(.blue)

                    Button {
                        let prep = appState.prepareGoogleDriveExportUrl()
                        if let u = prep.url {
                            exportFileUrl = u
                            showGoogleDriveExporter = true
                        } else if let err = prep.error {
                            syncFeedback = err
                            appState.toastBanner = err
                        }
                    } label: {
                        Label("📤 Lưu Dữ Liệu Máy Này Lên Google Drive", systemImage: "icloud.and.arrow.up.fill")
                            .font(.subheadline.bold()).lineLimit(1)
                    }
                    .tint(.green)

                    Button {
                        showFolderPicker = true
                    } label: {
                        Label(ScopedDriveFolderBookmark.shared.isAuthorized
                              ? "📁 Ổ tự động: \(ScopedDriveFolderBookmark.shared.folderName) (Đổi ổ)"
                              : "📁 Chọn Ổ Tự Động Ngầm (iCloud Drive / Trên Máy)",
                              systemImage: "folder.badge.gearshape")
                            .font(.subheadline).lineLimit(1)
                    }
                    .tint(.indigo)
                }

                // 3. One-Time Pairing & 24-Char Encryption Key
                Section("3. Ghép Đôi QR & Khóa Mã Hóa 24 Ký Tự (Làm 1 Lần)") {
                    Button {
                        showQrScanner = true
                    } label: {
                        Label("📷 Quét Mã QR Trên Máy Tính", systemImage: "qrcode.viewfinder")
                            .font(.subheadline.bold()).lineLimit(1)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)

                    HStack {
                        Text(appState.hasCloudKey ? "✓ Đã có Khóa Giải Mã 24 ký tự" : "⚠ Chưa có Khóa Giải Mã (Quét QR hoặc dán bên dưới)")
                            .font(.caption.bold())
                            .foregroundColor(appState.hasCloudKey ? .green : .orange)
                    }

                    HStack {
                        SecureField("Dán Khóa 24 ký tự từ PC (nếu dùng 5G)...", text: $manualCloudKey)
                        Button("Lưu") {
                            let clean = manualCloudKey.trimmingCharacters(in: .whitespacesAndNewlines)
                            if clean.count >= 12 {
                                KeychainVault.save(clean, account: "cloud_sync_key24")
                                manualCloudKey = ""
                                syncFeedback = "✓ Đã lưu Khóa Giải Mã 24 ký tự!"
                                appState.objectWillChange.send()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .fixedSize()
                    }
                }

                Section("4. Bảo Mật") {
                    Toggle("Khóa ứng dụng bằng Face ID / Touch ID", isOn: $appState.requireBiometricLock)
                }
            }
            .navigationTitle("Đồng Bộ 3 Máy")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showFolderPicker) {
                DriveFolderPickerView { url in
                    _ = ScopedDriveFolderBookmark.shared.saveFolder(url)
                    Task { syncFeedback = await appState.performThreeDeviceSync(notifyUser: true) }
                }
            }
            .sheet(isPresented: $showGoogleDriveImporter) {
                CloudFileImporterView { urls in
                    let msg = appState.importFromGoogleDriveFiles(urls)
                    syncFeedback = msg
                    appState.toastBanner = msg
                }
            }
            .sheet(isPresented: $showGoogleDriveExporter) {
                if let u = exportFileUrl {
                    CloudFileExporterView(fileUrl: u) { ok in
                        if ok {
                            let msg = "✓ Đã lưu \(appState.ownMailboxFileName) lên Google Drive!"
                            syncFeedback = msg
                            appState.toastBanner = msg
                        }
                    }
                }
            }
            .sheet(isPresented: $showQrScanner) {
                QrCameraScannerSheet { scanned in
                    showQrScanner = false
                    Task {
                        let msg = await appState.pairWithQrJson(scanned)
                        syncFeedback = msg
                        appState.toastBanner = msg
                    }
                }
            }
            .sheet(isPresented: $showOtaDashboard) {
                NavigationStack {
                    VerifiedOtaWebView(verifiedHtml: appState.vault.verifiedOtaHtml)
                        .navigationTitle("OTA v\(appState.vault.otaVersion)")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { showOtaDashboard = false } } }
                }
            }
        }
    }
}

struct VerifiedOtaWebView: UIViewRepresentable {
    let verifiedHtml: String
    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.loadHTMLString(verifiedHtml, baseURL: nil)
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) { uiView.loadHTMLString(verifiedHtml, baseURL: nil) }
}

struct QrCameraScannerSheet: UIViewControllerRepresentable {
    let onFound: (String) -> Void
    func makeUIViewController(context: Context) -> ScannerVC { let vc = ScannerVC(); vc.onFound = onFound; return vc }
    func updateUIViewController(_ uiViewController: ScannerVC, context: Context) {}

    final class ScannerVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
        var onFound: ((String) -> Void)?
        private let session = AVCaptureSession()
        override func viewDidLoad() {
            super.viewDidLoad()
            guard let dev = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: dev), session.canAddInput(input) else { return }
            session.addInput(input)
            let out = AVCaptureMetadataOutput()
            if session.canAddOutput(out) { session.addOutput(out); out.setMetadataObjectsDelegate(self, queue: .main); out.metadataObjectTypes = [.qr] }
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.frame = view.bounds; layer.videoGravity = .resizeAspectFill; view.layer.addSublayer(layer)
            DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
        }
        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objs: [AVMetadataObject], from connection: AVCaptureConnection) {
            if let r = objs.first as? AVMetadataMachineReadableCodeObject, let s = r.stringValue { session.stopRunning(); onFound?(s) }
        }
    }
}

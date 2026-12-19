import AVFoundation
import SwiftUI
import UIKit
import WebKit

struct WirelessSyncAndOtaMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @State private var showQrScanner = false
    @State private var showFolderPicker = false
    @State private var showOtaDashboard = false
    @State private var manualCloudKey = ""
    @State private var isSyncing = false

    var body: some View {
        NavigationStack {
            Form {
                // 1. 1-Click Wireless OTA Live Feature View
                Section("⚡ Cập Nhật OTA & Đồng Bộ Không Dây") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Bản OTA: v\(appState.vault.otaVersion)")
                                .font(.subheadline.bold()).lineLimit(1)
                            Text(appState.vault.lastSyncSummary)
                                .font(.caption2).foregroundColor(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Circle()
                            .fill(appState.isPcReachable ? Color.green : Color.cyan)
                            .frame(width: 10, height: 10)
                    }

                    Button {
                        isSyncing = true
                        Task {
                            await appState.performThreeDeviceSync()
                            isSyncing = false
                        }
                    } label: {
                        Label(isSyncing ? "Đang đồng bộ..." : "🔄 Đồng Bộ 3 Máy Ngay",
                              systemImage: "bolt.horizontal.circle.fill")
                            .font(.subheadline.bold())
                            .lineLimit(1)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSyncing)

                    if !appState.vault.verifiedOtaHtml.isEmpty {
                        Button {
                            showOtaDashboard = true
                        } label: {
                            Label("Mở Dashboard OTA Từ PC", systemImage: "sparkles.rectangle.stack.fill")
                                .lineLimit(1)
                        }
                    }
                }

                // 2. One-Time QR Pairing with PC
                Section("🖥 Ghép Đôi Máy Tính (1 Lần)") {
                    Button {
                        showQrScanner = true
                    } label: {
                        Label("Quét Mã QR Máy Tính", systemImage: "qrcode.viewfinder")
                            .font(.subheadline.bold())
                            .lineLimit(1)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)

                    if !appState.vault.pcName.isEmpty {
                        Text("✓ Đã liên kết máy tính: \(appState.vault.pcName)")
                            .font(.caption).foregroundColor(.green)
                    }
                }

                // 3. 3-Device Encrypted Google Drive Folder (PC <-> iPhone <-> iPad)
                Section("☁ Hộp Thư Google Drive Mã Hóa") {
                    Button {
                        showFolderPicker = true
                    } label: {
                        Label(ScopedDriveFolderBookmark.shared.isAuthorized
                              ? "✓ Đã Nối VIETDUNG_SYNC (Đổi)"
                              : "Chọn Thư Mục VIETDUNG_SYNC",
                              systemImage: "folder.badge.gearshape")
                            .lineLimit(1)
                    }
                    .tint(ScopedDriveFolderBookmark.shared.isAuthorized ? .green : .blue)

                    SecureField("Hoặc dán Khóa Giải Mã 24 ký tự thủ công...", text: $manualCloudKey)
                        .onSubmit {
                            if manualCloudKey.count >= 12 {
                                KeychainVault.save(manualCloudKey, account: "cloud_sync_key24")
                            }
                        }

                    Text("Thiết bị này (\(appState.deviceRoleId)) ghi riêng hộp thư \(appState.ownMailboxFileName) mã hóa AES-256-CBC + HMAC-SHA256, không bao giờ ghi đè dữ liệu của thiết bị kia.")
                        .font(.caption2).foregroundColor(.secondary)
                }

                // 4. Biometric Security
                Section("🔒 Khóa Sinh Trắc Học") {
                    Toggle("Khóa ứng dụng bằng Face ID / Touch ID", isOn: $appState.requireBiometricLock)
                }
            }
            .navigationTitle("Đồng Bộ 3 Máy & OTA")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showFolderPicker) {
                DriveFolderPickerView { url in
                    _ = ScopedDriveFolderBookmark.shared.saveFolder(url)
                    Task { await appState.performThreeDeviceSync() }
                }
            }
            .sheet(isPresented: $showQrScanner) {
                QrCameraScannerSheet { scanned in
                    showQrScanner = false
                    Task {
                        let msg = await appState.pairWithQrJson(scanned)
                        appState.toastBanner = msg
                    }
                }
            }
            .sheet(isPresented: $showOtaDashboard) {
                NavigationStack {
                    VerifiedOtaWebView(verifiedHtml: appState.vault.verifiedOtaHtml)
                        .navigationTitle("OTA v\(appState.vault.otaVersion) • ✓ HMAC-256")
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
        let cfg = WKWebViewConfiguration()
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.loadHTMLString(verifiedHtml, baseURL: nil)
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        uiView.loadHTMLString(verifiedHtml, baseURL: nil)
    }
}

struct QrCameraScannerSheet: UIViewControllerRepresentable {
    let onFound: (String) -> Void
    func makeUIViewController(context: Context) -> ScannerVC {
        let vc = ScannerVC(); vc.onFound = onFound; return vc
    }
    func updateUIViewController(_ uiViewController: ScannerVC, context: Context) {}

    final class ScannerVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
        var onFound: ((String) -> Void)?
        private let session = AVCaptureSession()
        override func viewDidLoad() {
            super.viewDidLoad()
            guard let dev = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: dev),
                  session.canAddInput(input) else { return }
            session.addInput(input)
            let out = AVCaptureMetadataOutput()
            if session.canAddOutput(out) {
                session.addOutput(out)
                out.setMetadataObjectsDelegate(self, queue: .main)
                out.metadataObjectTypes = [.qr]
            }
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.frame = view.bounds; layer.videoGravity = .resizeAspectFill
            view.layer.addSublayer(layer)
            DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
        }
        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objs: [AVMetadataObject], from connection: AVCaptureConnection) {
            if let r = objs.first as? AVMetadataMachineReadableCodeObject, let s = r.stringValue {
                session.stopRunning(); onFound?(s)
            }
        }
    }
}

import SwiftUI
import UIKit

/// Zero-Trust VCB & MB Bank Notification Confirmation & iOS Shortcuts Local Setup Sheet.
/// Protects user banking credentials 100%: zero bank login, zero cloud third-party webhook,
/// authenticated locally by a per-device Keychain Shortcut Token.
struct VcbMbConfirmAndShortcutSheet: View {
    @EnvironmentObject var appState: MobileAppState
    @Environment(\.dismiss) private var dismiss
    @State private var pasteText: String = ""
    @State private var autoAdjustDelta: Bool = true
    @State private var statusFeedback: String = ""

    private var shortcutUrlTemplate: String {
        "vietdung://bank-ingest?token=\(appState.localShortcutToken)&text=[Nội_Dung_Đã_Mã_Hóa_URL]"
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. Pending Verification & Balance Reconciliation Queue
                Section("1. Hàng Đợi Xác Nhận & Đối Soát Số Dư Thực Tế VCB / MB") {
                    Toggle("Tự tạo bút toán khớp số dư nếu lệch Δ", isOn: $autoAdjustDelta)
                        .font(.caption)

                    if appState.pendingBankAlerts.isEmpty {
                        Text("✓ Tất cả biến động số dư VCB & MB đã được đối soát khớp sổ cái.")
                            .font(.subheadline).foregroundColor(.green)
                    } else {
                        ForEach(appState.pendingBankAlerts) { tx in
                            let prev = appState.walletBalance(tx.Account)
                            let chk = VcbMbAlertParserMobile.verifyDelta(prevBalance: prev, tx: tx)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("\(tx.accountLabel) \(tx.MaskedAccountNumber)")
                                        .font(.caption.bold())
                                    Spacer()
                                    Text((tx.Direction == 1 ? "+" : "-") + formatVnd(tx.AmountVnd))
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundColor(tx.Direction == 1 ? .green : .red)
                                }
                                Text(tx.Note).font(.caption).foregroundColor(.secondary)

                                if chk.hasSD {
                                    Text(chk.exact
                                         ? "✓ Khớp 100% số dư thực tế (\(formatVnd(tx.ReportedBalanceAfterVnd ?? 0)) • Δ = 0 đ)"
                                         : "⚠ Lệch số dư Δ = \(formatVnd(chk.delta)) so với sổ cái")
                                        .font(.caption2.bold())
                                        .foregroundColor(chk.exact ? .green : .orange)
                                }

                                HStack {
                                    Button("✓ Xác nhận vào sổ") {
                                        appState.confirmPendingAlert(id: tx.Id, createAdjustment: autoAdjustDelta)
                                    }
                                    .buttonStyle(.borderedProminent).tint(.green).font(.caption)

                                    Button("Bỏ qua", role: .destructive) {
                                        appState.softDeleteTransaction(id: tx.Id)
                                    }
                                    .buttonStyle(.bordered).font(.caption)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                // 2. 1-Tap Clipboard / Paste Box
                Section("2. Dán Nhanh Tin Nhắn / Thông Báo VCB & MB") {
                    Button {
                        if let clip = UIPasteboard.general.string, !clip.isEmpty {
                            let n = appState.ingestRawBankNotifications(clip)
                            statusFeedback = n > 0 ? "✓ Đã tách \(n) biến động từ Clipboard vào hàng đợi!" : "Không tìm thấy số tiền ngân hàng trong Clipboard."
                        }
                    } label: {
                        Label("Dán 1 Chạm Từ Clipboard Điện Thoại", systemImage: "doc.on.clipboard.fill")
                    }

                    TextEditor(text: $pasteText)
                        .frame(height: 80)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))

                    Button("Phân Tích & Đưa Vào Hàng Đợi Đối Soát") {
                        let n = appState.ingestRawBankNotifications(pasteText)
                        statusFeedback = n > 0 ? "✓ Đã nhận \(n) giao dịch chờ xác nhận!" : "Nội dung không hợp lệ hoặc đã tồn tại."
                        pasteText = ""
                    }
                    .buttonStyle(.borderedProminent)

                    if !statusFeedback.isEmpty {
                        Text(statusFeedback).font(.caption.bold()).foregroundColor(.green)
                    }
                }

                // 3. Maximum-Security Apple Shortcuts Automation Guide (SMS + App Push Vision OCR)
                Section("3. Tự Động Bắt Thông Báo VCB Digibank & MBBank Bảo Mật Nhất") {
                    Text("Xử lý 100% cục bộ ngay trên iPhone/iPad (0% qua máy chủ bên thứ 3, KHÔNG BAO GIỜ cấp mật khẩu ngân hàng, có khóa Token Keychain riêng chống giả mạo):")
                        .font(.caption).foregroundColor(.secondary)

                    Text("• Kênh A (SMS VCB/MB tự động ngầm): Phím tắt (Shortcuts) → Tự động hóa → Tin nhắn chứa 'VND' → Chạy ngay lập tức → Mã hóa URL (URL Encode) → Mở URL bên dưới.")
                        .font(.caption)
                    Text("• Kênh B (Thông báo Push miễn phí của App VCB Digibank / MBBank): Phím tắt → Tự động hóa 'Khi đóng ứng dụng VCB Digibank / MBBank' (hoặc Chạm 2 lần mặt lưng) → Chụp màn hình & Trích xuất văn bản (Apple Vision Live Text cục bộ) → Mã hóa URL → Mở URL:")
                        .font(.caption)

                    Text(shortcutUrlTemplate)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(8)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(8)

                    Button {
                        UIPasteboard.general.string = "vietdung://bank-ingest?token=\(appState.localShortcutToken)&text="
                        statusFeedback = "✓ Đã copy tiền tố URL bảo mật kèm khóa Keychain vào Clipboard!"
                    } label: {
                        Label("Copy Địa Chỉ URL Khóa Riêng Của Máy Này", systemImage: "key.fill")
                    }
                }
            }
            .navigationTitle("Bảo Mật VCB & MB Bank")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Đóng") { dismiss() } }
            }
        }
    }
}

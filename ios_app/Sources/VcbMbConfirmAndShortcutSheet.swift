import SwiftUI
import UIKit

/// Automatic VCB & MB Bank Balance Tracking & iOS Native AppIntent Automation Sheet.
struct VcbMbConfirmAndShortcutSheet: View {
    @EnvironmentObject var appState: MobileAppState
    @Environment(\.dismiss) private var dismiss
    @State private var pasteText: String = ""
    @State private var autoAdjustDelta: Bool = true
    @State private var statusFeedback: String = ""

    var body: some View {
        NavigationStack {
            List {
                // 1. Instant Automatic Mode Toggle (Default ON!)
                Section("1. Chế Độ Tự Động Cập Nhật Số Dư") {
                    Toggle("⚡ Tự động cộng/trừ số dư ngay khi nhận thông báo", isOn: Binding(
                        get: { appState.vault.autoConfirmBankAlerts },
                        set: { val in
                            appState.vault.autoConfirmBankAlerts = val
                            appState.saveLocalVault()
                        }
                    ))
                    .font(.subheadline.bold())

                    Toggle("Tự khớp đúng số dư thực tế (SD) trong thẻ", isOn: $autoAdjustDelta)
                        .font(.caption)

                    Text("Khi bật chế độ trên, mọi biến động trừ tiền / cộng tiền từ Tự động hóa iPhone hoặc Email Ngân hàng trên PC sẽ tự ghi thẳng vào sổ mà không cần duyệt hay copy thủ công.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                // 2. 15-Second One-Time Automatic Setup (Native AppIntent — Zero URL/Token!)
                Section("2. Kích Hoạt Tự Động Ngầm 100% (Chỉ Làm 1 Lần)") {
                    Text("Apple khóa không cho app đọc trộm thông báo của app ngân hàng nếu bạn chưa bật Tự động hóa hệ thống 1 lần (15 giây):")
                        .font(.caption).foregroundColor(.secondary)

                    Text("• Bước 1: Bấm nút Mở Phím Tắt bên dưới → Chọn tab 'Tự động hóa' → Bấm '+'.")
                        .font(.caption)
                    Text("• Bước 2: Chọn 'Tin nhắn' (Nội dung chứa: VND) hoặc 'Ứng dụng' (Khi đóng VCB Digibank / MBBank) → Chọn 'Chạy ngay lập tức'.")
                        .font(.caption)
                    Text("• Bước 3: Tìm từ khóa 'Việt Dũng' → Chọn khối có sẵn 'Tự Động Ghi Biến Động Ngân Hàng' → Xong 100% (Chạy ngầm hoàn toàn, không mở app, không copy-paste!).")
                        .font(.caption.bold())
                        .foregroundColor(.blue)

                    Button {
                        if let u = URL(string: "shortcuts://") {
                            UIApplication.shared.open(u)
                        }
                    } label: {
                        Label("🚀 Mở Phím Tắt Để Bật Tự Động Ngầm", systemImage: "bolt.badge.automatic.fill")
                            .font(.subheadline.bold())
                    }
                    .buttonStyle(.borderedProminent)

                    Text("💡 Nếu dùng thông báo App miễn phí (không dùng SMS ngân hàng): Bật thêm 'Tự Động Đọc Email Ngân Hàng 24/7' trên máy tính Việt Dũng để PC tự bắt biến động VCB/MB và đồng bộ sang iPhone!")
                        .font(.caption2)
                        .foregroundColor(.orange)
                }

                // 3. Pending Queue (if manual review mode is selected)
                if !appState.pendingBankAlerts.isEmpty {
                    Section("3. Khoản Chờ Xác Nhận (\(appState.pendingBankAlerts.count))") {
                        ForEach(appState.pendingBankAlerts) { tx in
                            let prev = appState.walletBalance(tx.Account)
                            let chk = VcbMbAlertParserMobile.verifyDelta(prevBalance: prev, tx: tx)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("\(tx.accountLabel) \(tx.MaskedAccountNumber)").font(.caption.bold())
                                    Spacer()
                                    Text((tx.Direction == 1 ? "+" : "-") + formatVnd(tx.AmountVnd))
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundColor(tx.Direction == 1 ? .green : .red)
                                }
                                Text(tx.Note).font(.caption).foregroundColor(.secondary)
                                if chk.hasSD {
                                    Text(chk.exact ? "✓ Khớp số dư SD" : "⚠ Lệch Δ = \(formatVnd(chk.delta))")
                                        .font(.caption2.bold()).foregroundColor(chk.exact ? .green : .orange)
                                }
                                HStack {
                                    Button("✓ Vào sổ") {
                                        appState.confirmPendingAlert(id: tx.Id, createAdjustment: autoAdjustDelta)
                                    }
                                    .buttonStyle(.borderedProminent).tint(.green).font(.caption).fixedSize()

                                    Button("Xóa", role: .destructive) {
                                        appState.softDeleteTransaction(id: tx.Id)
                                    }
                                    .buttonStyle(.bordered).font(.caption).fixedSize()
                                }
                            }
                        }
                    }
                }

                // 4. Backup Quick Paste (Optional Fallback)
                Section("Dự Phòng: Nhập Văn Bản Thông Báo") {
                    TextEditor(text: $pasteText)
                        .frame(height: 64)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))

                    Button("Ghi Sổ Ngay") {
                        let n = appState.ingestRawBankNotifications(pasteText)
                        statusFeedback = n > 0 ? "✓ Đã tự động cập nhật \(n) giao dịch!" : "Chưa nhận diện được số tiền hợp lệ."
                        pasteText = ""
                    }
                    .buttonStyle(.bordered)

                    if !statusFeedback.isEmpty {
                        Text(statusFeedback).font(.caption.bold()).foregroundColor(.green)
                    }
                }
            }
            .navigationTitle("Tự Động Ngân Hàng")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Đóng") { dismiss() } }
            }
        }
    }
}

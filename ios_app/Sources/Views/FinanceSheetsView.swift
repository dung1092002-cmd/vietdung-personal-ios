import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct AddTransactionSheet: View {
    @ObservedObject var ledger: MobileLedgerStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Int = 0 // 0: Income/Expense, 1: Internal Wallet Transfer
    @State private var wallet: String = "VCB"
    @State private var toWallet: String = "MB"
    @State private var isExpense: Bool = true
    @State private var amount: String = ""
    @State private var note: String = ""
    @State private var errorMsg: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Thao tác", selection: $mode) {
                        Text("Ghi Thu / Chi").tag(0)
                        Text("Chuyển ví nội bộ").tag(1)
                    }.pickerStyle(.segmented)
                }

                if mode == 0 {
                    Section("Chi tiết khoản Thu / Chi") {
                        Picker("Loại", selection: $isExpense) {
                            Text("Khoản Chi").tag(true)
                            Text("Khoản Thu").tag(false)
                        }.pickerStyle(.segmented)
                        Picker("Ví thanh toán", selection: $wallet) {
                            ForEach(MobileLedgerStore.walletIds, id: \.self) { Text($0).tag($0) }
                        }
                        TextField("Số tiền nguyên (₫)", text: $amount)
                            .keyboardType(.numberPad).appllamaTabular()
                        TextField("Ghi chú (vd: Ăn trưa, Xăng xe, Lương...)", text: $note)
                    }
                } else {
                    Section("Chuyển tiền giữa hai ví cá nhân") {
                        Picker("Từ ví", selection: $wallet) {
                            ForEach(MobileLedgerStore.walletIds, id: \.self) { Text($0).tag($0) }
                        }
                        Picker("Sang ví", selection: $toWallet) {
                            ForEach(MobileLedgerStore.walletIds, id: \.self) { Text($0).tag($0) }
                        }
                        TextField("Số tiền chuyển (₫)", text: $amount)
                            .keyboardType(.numberPad).appllamaTabular()
                    }
                }

                if !errorMsg.isEmpty {
                    Section { Text(errorMsg).font(.caption).foregroundStyle(AppllamaTokens.Semantic.danger) }
                }
            }
            .navigationTitle(mode == 0 ? "Thêm giao dịch" : "Chuyển ví")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        let res = mode == 0
                            ? ledger.recordEntry(wallet: wallet, isExpense: isExpense, rawAmount: amount, note: note)
                            : ledger.transferBetweenWallets(from: wallet, to: toWallet, rawAmount: amount)
                        if res.hasPrefix("Đã") { dismiss() } else { errorMsg = res }
                    }
                }
            }
        }
    }
}

struct ShortcutAutomationGuideSheet: View {
    @ObservedObject var ledger: MobileLedgerStore
    @Binding var rawSmsPaste: String
    @Environment(\.dismiss) private var dismiss
    @State private var copiedNotice: String = ""

    private let webhookTemplate = "vietdung://bank-alert?text="

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                    Label("Tự động cập nhật cộng / trừ tiền từ Ngân hàng (iOS Shortcuts)", systemImage: "bolt.shield.fill")
                        .font(.headline)
                    Text("Do cơ chế bảo mật Sandbox của Apple iOS không cho phép bất kỳ ứng dụng thứ ba nào tự ý đọc trộm SMS/Thông báo ngầm, cách chuẩn mực và an toàn 100% của Apple là gắn 1 lệnh Tự động hóa trong ứng dụng Phím tắt (Shortcuts) có sẵn trên iPhone/iPad (chỉ cài 1 lần duy nhất trong 30 giây):")
                        .font(.subheadline).foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("1. Mở app Phím tắt (Shortcuts) trên iPhone -> mục Tự động hóa (Automation) -> Tạo mới.")
                        Text("2. Chọn Tin nhắn (hoặc Giao dịch Ví / Email ngân hàng VCB, MB, TCB) có chứa chữ 'VND' hoặc 'SD TK' -> Chọn Chạy ngay lập tức (Run Immediately).")
                        Text("3. Thêm hành động Mở URL (Open URLs) và ghép đường dẫn:")
                        Text("\(webhookTemplate)[Nội dung Tin nhắn đã mã hóa URL]")
                            .font(.caption.monospaced()).padding(8).background(AppllamaTokens.Semantic.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .font(.caption)
                    .appllamaSubPanel()

                    Button {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = webhookTemplate
                        #endif
                        AppllamaHaptics.success()
                        copiedNotice = "Đã sao chép tiền tố URL: \(webhookTemplate)"
                    } label: {
                        Label("Sao chép đường dẫn Webhook tự động", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)

                    if !copiedNotice.isEmpty {
                        Text(copiedNotice).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
                    }

                    Divider()
                    Text("Thử nghiệm ngay bộ nhận diện thông báo ngân hàng:").font(.subheadline.weight(.semibold))
                    TextField("Ví dụ: SD TK VCB 0011001234 -65,000VND luc 12:30...", text: $rawSmsPaste)
                        .textFieldStyle(.roundedBorder)
                    Button("Phân tích & Ghi tự động") {
                        copiedNotice = ledger.ingestRawNotificationText(rawSmsPaste)
                        rawSmsPaste = ""
                    }
                    .buttonStyle(.bordered)
                }
                .padding(AppllamaTokens.Space.s24)
            }
            .navigationTitle("Tự động hóa Ngân hàng")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } } }
        }
    }
}

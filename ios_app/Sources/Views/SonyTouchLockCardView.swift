import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct SonyTouchLockCardView: View {
    @State private var feedback: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Khóa chạm tai trái Sony WF-1000XM5 (Tắt tự bật ANC)", systemImage: "earbuds.case.fill")
                .font(.headline)

            Text("Trên iOS, Apple chặn app ngoài ghi lệnh trực tiếp vào firmware tai nghe. Bạn có thể khóa vĩnh viễn vào bộ nhớ NVRAM tai nghe bằng 1 trong 2 cách dưới đây:")
                .font(.caption).foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Cách 1 — Nhanh nhất trên iPhone/iPad (Sony | Sound Connect):").font(.caption.weight(.bold))
                Text("1. System → Change the touch sensor function → Left earbud: chọn \"None / Not Assigned\".")
                    .font(.caption2).foregroundStyle(.secondary)
                Text("2. Sound → Adaptive Sound Control: TẮT (ngăn tự nhảy chế độ khi nối điện thoại).")
                    .font(.caption2).foregroundStyle(.secondary)
                Text("3. Sound → Speak-to-Chat: TẮT.")
                    .font(.caption2).foregroundStyle(.secondary)
            }.appllamaSubPanel()

            Text("Cách 2 — Trên PC Windows (VietDung.exe): Vào Tiện ích → Chuẩn hóa Âm thanh → bấm \"Gửi lệnh tắt cảm ứng tai trái (Bluetooth PC)\" khi mở nắp WF-1000XM5.")
                .font(.caption2).foregroundStyle(.secondary)

            Button { openSonyConnectApp() } label: {
                Label("Mở Sony | Sound Connect", systemImage: "arrow.up.forward.app.fill")
                    .font(.caption.weight(.bold))
            }.buttonStyle(.borderedProminent)

            if !feedback.isEmpty {
                Text(feedback).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
            }
        }
        .appllamaCard()
    }

    private func openSonyConnectApp() {
        #if canImport(UIKit)
        let appScheme = URL(string: "sonyheadphonesconnect://")
        let storeUrl = URL(string: "https://apps.apple.com/app/id1168502924")
        if let appScheme, UIApplication.shared.canOpenURL(appScheme) {
            UIApplication.shared.open(appScheme)
            feedback = "Đang mở ứng dụng Sony | Sound Connect."
        } else if let storeUrl {
            UIApplication.shared.open(storeUrl)
            feedback = "Không thấy app Sony cài sẵn — đang mở trang tải Sony | Sound Connect trên App Store."
        }
        #endif
    }
}

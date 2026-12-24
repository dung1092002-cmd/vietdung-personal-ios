import SwiftUI

/// Clean Utilities placeholder matching PC (obsolete audio utilities removed for future optimization).
struct SonyAudioUtilitiesView: View {
    @ObservedObject var synth: PolyphonicPianoSynth
    @ObservedObject var piano: PianoPracticeEngine
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.title2)
                        .foregroundStyle(AppllamaTokens.Semantic.accent)
                    Text("Khu vực Tiện ích đang trống")
                        .font(.headline)
                    Text("Các dữ liệu và công cụ cũ trong mục Tiện ích đã được dọn sạch đồng bộ với bản PC để bạn bổ sung các tiện ích mới gọn nhẹ hơn trong các bản cập nhật sau.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .appllamaCard(padding: AppllamaTokens.Space.s24)
            }
            .appllamaReadableColumn(isRegular: sizeClass == .regular, maxWidth: 820)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Tiện ích")
        .navigationBarTitleDisplayMode(.inline)
    }
}

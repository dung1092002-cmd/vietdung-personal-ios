import SwiftUI

struct CambridgeOfflineSubView: View {
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var query: String = "precision"
    @State private var hits: [MobileDictEntry] = []

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("Tra 51.177 từ Cambridge...", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .font(.body)
                    .onChange(of: query) { q in hits = OfflineDictionaryEngine.shared.search(q, limit: 25) }

                Button {
                    if let f = hits.first { audio.speakEnglish(f.headword) }
                } label: {
                    Label("Đọc", systemImage: "speaker.wave.2.fill")
                        .font(.caption.bold())
                        .lineLimit(1)
                }
                .buttonStyle(.borderedProminent)
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 12)
            .onAppear { hits = OfflineDictionaryEngine.shared.search(query, limit: 25) }

            List(hits, id: \.headword) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(item.headword).font(.headline)
                        if !item.ipa.isEmpty {
                            Text(item.ipa).font(.subheadline).foregroundColor(.blue)
                        }
                        Spacer(minLength: 4)
                        if !item.cefr.isEmpty {
                            Text(item.cefr)
                                .font(.caption2.bold())
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2)).cornerRadius(5)
                                .fixedSize()
                        }
                        Button { audio.speakEnglish(item.headword) } label: {
                            Image(systemName: "speaker.wave.2.circle.fill").font(.title3)
                        }
                        .buttonStyle(.borderless)
                    }

                    ForEach(item.senses.prefix(3)) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("• [\(s.pos)] \(s.meaningVi)")
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(.green)
                            if !s.defEn.isEmpty && s.defEn != s.meaningVi {
                                Text("  EN: \(s.defEn)")
                                    .font(.caption)
                                    .foregroundColor(.primary.opacity(0.85))
                            }
                            if !s.exampleEn.isEmpty {
                                Text("  VD: \(s.exampleEn)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(.vertical, 3)
            }
            .listStyle(.plain)
        }
    }
}

struct BilingualPapersSubView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var selected: Int = 0
    private var papers: [SeedPaperItem] { appState.seed?.papers ?? [] }

    var body: some View {
        if papers.isEmpty {
            Spacer(); ProgressView("Đang nạp 39 bài báo khoa học..."); Spacer()
        } else {
            let p = papers[min(selected, papers.count - 1)]
            VStack(spacing: 8) {
                Menu {
                    ForEach(0..<papers.count, id: \.self) { i in
                        let title = papers[i].titleVi.isEmpty ? papers[i].titleEn : papers[i].titleVi
                        Button("Bài \(i + 1): \(title)") { selected = i }
                    }
                } label: {
                    HStack {
                        Text("Bài \(selected + 1)/\(papers.count): \(p.titleVi.isEmpty ? p.titleEn : p.titleVi)")
                            .font(.subheadline.bold())
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.up.chevron.down").font(.caption.bold())
                    }
                    .padding(10)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(10)
                }
                .padding(.horizontal, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(0..<min(p.paragraphsEn.count, p.paragraphsVi.count), id: \.self) { i in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Đoạn #\(i + 1)").font(.caption.bold()).foregroundColor(.orange)
                                    Spacer()
                                    Button { audio.speakEnglish(p.paragraphsEn[i]) } label: {
                                        Label("Nghe", systemImage: "speaker.wave.2.fill").font(.caption.bold()).lineLimit(1)
                                    }
                                    .buttonStyle(.bordered)
                                    .fixedSize(horizontal: true, vertical: false)
                                }
                                Text(p.paragraphsEn[i]).font(.subheadline)
                                Divider()
                                Text(p.paragraphsVi[i]).font(.subheadline).foregroundColor(.secondary)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(12)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 16)
                }
            }
        }
    }
}

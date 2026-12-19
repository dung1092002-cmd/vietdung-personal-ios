import SwiftUI

struct CambridgeOfflineSubView: View {
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var query: String = "harmony"
    @State private var hits: [MobileDictEntry] = []

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Tra 51.177 từ Cambridge Offline...", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: query) { q in hits = OfflineDictionaryEngine.shared.search(q, limit: 25) }
                Button { if let f = hits.first { audio.speakEnglish(f.headword) } } label: { Image(systemName: "speaker.wave.2.fill") }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal)
            .onAppear { hits = OfflineDictionaryEngine.shared.search(query, limit: 25) }

            List(hits, id: \.headword) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.headword).font(.headline)
                        Text(item.ipa).font(.subheadline).foregroundColor(.blue)
                        Spacer()
                        Button { audio.speakEnglish(item.headword) } label: { Image(systemName: "speaker.wave.2.circle") }
                            .buttonStyle(.borderless)
                        Text(item.cefr).font(.caption2.bold()).padding(.horizontal, 6).background(Color.orange.opacity(0.2)).cornerRadius(4)
                    }
                    ForEach(item.senses.prefix(2)) { s in
                        Text("• \(s.meaningVi)").font(.subheadline).foregroundColor(.green)
                        if !s.exampleEn.isEmpty { Text("  \(s.exampleEn)").font(.caption).foregroundColor(.secondary) }
                    }
                }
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
        if papers.isEmpty { ProgressView() } else {
            let p = papers[min(selected, papers.count - 1)]
            VStack(spacing: 6) {
                Picker("Bài báo", selection: $selected) {
                    ForEach(0..<papers.count, id: \.self) { i in
                        Text(papers[i].titleVi.isEmpty ? papers[i].titleEn : papers[i].titleVi).tag(i)
                    }
                }.pickerStyle(.menu).padding(.horizontal)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(0..<min(p.paragraphsEn.count, p.paragraphsVi.count), id: \.self) { i in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Đoạn #\(i + 1)").font(.caption2.bold()).foregroundColor(.orange)
                                    Spacer()
                                    Button { audio.speakEnglish(p.paragraphsEn[i]) } label: { Label("Nghe đoạn này", systemImage: "speaker.wave.2.fill").font(.caption2) }
                                        .buttonStyle(.bordered)
                                }
                                Text(p.paragraphsEn[i]).font(.subheadline)
                                Divider()
                                Text(p.paragraphsVi[i]).font(.subheadline).foregroundColor(.secondary)
                            }
                            .padding(12).background(Color(.secondarySystemBackground)).cornerRadius(10)
                        }
                    }.padding(.horizontal)
                }
            }
        }
    }
}

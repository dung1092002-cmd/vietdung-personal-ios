import SwiftUI
import UniformTypeIdentifiers

struct ContentUpdateCardView: View {
    @ObservedObject var study: StandaloneSeedStore

    @State private var showPackImporter: Bool = false
    @State private var showXmlImporter: Bool = false
    @State private var showImageImporter: Bool = false
    @State private var showPackExporter: Bool = false
    @State private var exportDoc: SyncBundleFileDocument?
    @State private var statusMsg: String = ""
    @State private var showQuickAdd: Bool = false
    @State private var quickIsPiano: Bool = false
    @State private var quickTitle: String = ""
    @State private var quickGoal: String = ""
    @State private var quickBody: String = ""

    private var customScores: [IOSCustomScoreMeta] { IOSUserContentStore.loadCustomScoreMetas() }
    private var customEnglish: [SeedEnglishLesson] { IOSUserContentStore.loadCustomEnglishLessons() }
    private var customPiano: [SeedPianoLesson] { IOSUserContentStore.loadCustomPianoLessons() }

    private var xmlTypes: [UTType] {
        var list: [UTType] = [.xml]
        if let mxl = UTType(filenameExtension: "musicxml") { list.insert(mxl, at: 0) }
        return list
    }

    var body: some View {
        let rev = study.contentRevision
        let totalCustom = customScores.count + customEnglish.count + customPiano.count
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Label("Cập nhật dữ liệu (Nhạc, Tiếng Anh & Bài học)", systemImage: "tray.and.arrow.down.fill")
                    .font(.headline)
                Spacer()
                Text("+#\(rev)").font(.caption2).foregroundStyle(.secondary).opacity(0)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                statChip(title: "Nhạc", value: "5+\(customScores.count)")
                statChip(title: "Tiếng Anh", value: "360+\(customEnglish.count)")
                statChip(title: "Piano", value: "60+\(customPiano.count)")
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                Button { showPackImporter = true } label: {
                    Label("Nạp gói (.json)", systemImage: "doc.badge.plus").font(.caption.weight(.bold)).frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent)

                Button { showXmlImporter = true } label: {
                    Label("+ MusicXML", systemImage: "music.note").font(.caption.weight(.semibold)).frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)

                Button { showImageImporter = true } label: {
                    Label("+ Ảnh sheet", systemImage: "photo.on.rectangle.angled").font(.caption.weight(.semibold)).frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)

                Button { exportPack() } label: {
                    Label("Xuất gói (.json)", systemImage: "square.and.arrow.up").font(.caption.weight(.semibold)).frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)
            }

            DisclosureGroup("Thêm nhanh 1 bài học (Tiếng Anh / Piano)", isExpanded: $showQuickAdd) {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Loại bài", selection: $quickIsPiano) {
                        Text("Tiếng Anh mới").tag(false)
                        Text("Bài học Piano mới").tag(true)
                    }.pickerStyle(.segmented)
                    TextField("Tiêu đề bài học", text: $quickTitle).textFieldStyle(.roundedBorder)
                    TextField("Mục tiêu ngắn", text: $quickGoal).textFieldStyle(.roundedBorder)
                    TextEditor(text: $quickBody)
                        .frame(minHeight: 84)
                        .padding(6)
                        .background(AppllamaTokens.Semantic.surfaceSubtle)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Button { saveQuickLesson() } label: {
                        Label("Lưu bài học mới", systemImage: "checkmark.circle.fill").font(.caption.weight(.bold))
                    }.buttonStyle(.borderedProminent)
                }.padding(.top, 6)
            }

            if totalCustom > 0 {
                DisclosureGroup("Quản lý mục đã thêm (\(totalCustom))") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(customScores) { m in
                            manageRow(title: "Nhạc: \(m.title)", detail: m.keyAndMeter) {
                                IOSUserContentStore.removeItem(kind: "score", id: m.id); study.reloadCustomContent()
                                statusMsg = "Đã xóa bản nhạc \(m.title)."
                            }
                        }
                        ForEach(customEnglish) { e in
                            manageRow(title: "Anh #\(e.day): \(e.title)", detail: e.goal) {
                                IOSUserContentStore.removeItem(kind: "english", id: e.id); study.reloadCustomContent()
                                statusMsg = "Đã xóa bài Tiếng Anh #\(e.day)."
                            }
                        }
                        ForEach(customPiano) { p in
                            manageRow(title: "Piano #\(p.day): \(p.title)", detail: p.goal) {
                                IOSUserContentStore.removeItem(kind: "piano", id: p.id); study.reloadCustomContent()
                                statusMsg = "Đã xóa bài Piano #\(p.day)."
                            }
                        }
                    }.padding(.top, 6)
                }
            }

            if !statusMsg.isEmpty {
                Text(statusMsg).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
            }
        }
        .appllamaCard()
        .fileImporter(isPresented: $showPackImporter, allowedContentTypes: [.json]) { res in
            guard case let .success(url) = res else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let r = try IOSUserContentStore.importContentPack(from: url, maxEngDay: study.maxEnglishDay, maxPianoDay: study.maxPianoDay)
                study.reloadCustomContent()
                statusMsg = "Đã nạp \(url.lastPathComponent): +\(r.scores) nhạc, +\(r.english) Tiếng Anh, +\(r.piano) Piano."
                AppllamaHaptics.success()
            } catch { statusMsg = "Chưa nạp được gói: \(error.localizedDescription)"; AppllamaHaptics.warning() }
        }
        .fileImporter(isPresented: $showXmlImporter, allowedContentTypes: xmlTypes) { res in
            guard case let .success(url) = res else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let title = try IOSUserContentStore.addMusicXmlFile(from: url)
                study.reloadCustomContent()
                statusMsg = "Đã thêm bản nhạc MusicXML: \"\(title)\"."
                AppllamaHaptics.success()
            } catch { statusMsg = "Lỗi MusicXML: \(error.localizedDescription)"; AppllamaHaptics.warning() }
        }
        .fileImporter(isPresented: $showImageImporter, allowedContentTypes: [.image], allowsMultipleSelection: true) { res in
            guard case let .success(urls) = res, !urls.isEmpty else { return }
            let tokens = urls.map { $0.startAccessingSecurityScopedResource() }
            defer { for (u, ok) in zip(urls, tokens) where ok { u.stopAccessingSecurityScopedResource() } }
            do {
                let base = urls[0].deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
                let title = try IOSUserContentStore.addSheetImages(title: base, urls: urls)
                study.reloadCustomContent()
                statusMsg = "Đã thêm bộ sheet ảnh \"\(title)\" (\(urls.count) trang)."
                AppllamaHaptics.success()
            } catch { statusMsg = "Lỗi ảnh sheet: \(error.localizedDescription)"; AppllamaHaptics.warning() }
        }
        .fileExporter(isPresented: $showPackExporter, document: exportDoc, contentType: .json, defaultFilename: "VietDung_ContentPack.json") { res in
            if case .success = res { statusMsg = "Đã xuất gói dữ liệu VietDung_ContentPack.json."; AppllamaHaptics.success() }
        }
    }

    private func statChip(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.weight(.bold)).appllamaTabular()
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func manageRow(title: String, detail: String, onDelete: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold)).lineLimit(1)
                Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Button("Xóa", role: .destructive, action: onDelete).font(.caption2.weight(.semibold)).buttonStyle(.bordered)
        }
        .appllamaSubPanel()
    }

    private func saveQuickLesson() {
        guard !quickTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !quickBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            statusMsg = "Hãy nhập đủ Tiêu đề và Nội dung bài học."; return
        }
        do {
            let day = try IOSUserContentStore.addQuickLesson(isPiano: quickIsPiano, title: quickTitle, goal: quickGoal, theory: quickBody, currentMaxDay: quickIsPiano ? study.maxPianoDay : study.maxEnglishDay)
            study.reloadCustomContent()
            statusMsg = "Đã thêm \(quickIsPiano ? "bài học Piano" : "bài Tiếng Anh") #\(day): \(quickTitle)."
            quickTitle = ""; quickGoal = ""; quickBody = ""
            AppllamaHaptics.success()
        } catch { statusMsg = "Chưa lưu được bài học: \(error.localizedDescription)" }
    }

    private func exportPack() {
        guard let data = IOSUserContentStore.exportContentPackData() else { statusMsg = "Không tạo được gói xuất."; return }
        exportDoc = SyncBundleFileDocument(data: data)
        showPackExporter = true
    }
}

import SwiftUI

enum VietDungSection: Int, CaseIterable, Identifiable {
    case today = 0
    case english = 1
    case dictionary = 2
    case piano = 3
    case finance = 4
    case sync = 5

    var id: Int { rawValue }

    var shortLabel: String {
        switch self {
        case .today: return "Hôm nay"
        case .english: return "Tiếng Anh"
        case .dictionary: return "Từ điển"
        case .piano: return "Piano"
        case .finance: return "Thu chi"
        case .sync: return "Cài đặt"
        }
    }

    func symbol(selected: Bool) -> String {
        switch self {
        case .today: return selected ? "sparkles.rectangle.stack.fill" : "sparkles.rectangle.stack"
        case .english: return selected ? "book.fill" : "book"
        case .dictionary: return selected ? "character.book.closed.fill" : "character.book.closed"
        case .piano: return "pianokeys.inverse"
        case .finance: return selected ? "chart.bar.doc.horizontal.fill" : "chart.bar.doc.horizontal"
        case .sync: return selected ? "checkmark.shield.fill" : "checkmark.shield"
        }
    }
}

@main
struct VietDungIosApp: App {
    @StateObject private var study = StandaloneSeedStore()
    @StateObject private var ai = IndependentAiClient()
    @StateObject private var midi = CoreMIDIService()
    @StateObject private var piano = PianoPracticeEngine()
    @StateObject private var ledger = MobileLedgerStore()
    @StateObject private var sync = MobileSyncClient()

    var body: some Scene {
        WindowGroup {
            AdaptiveRootShellView(study: study, ai: ai, midi: midi, piano: piano, ledger: ledger, sync: sync)
                .onAppear {
                    piano.midiOut = midi
                    midi.onEvent = { [weak piano] ev in
                        Task { @MainActor in piano?.handleMIDIEvent(ev) }
                    }
                    midi.onDisconnect = { [weak piano] in
                        Task { @MainActor in
                            piano?.stopAllPlaybackAndNotes()
                            if piano?.armed == true { piano?.finishTake(interrupted: true) }
                        }
                    }
                }
                .onOpenURL { url in
                    _ = ledger.handleIncomingWebhookUrl(url)
                }
        }
    }
}

struct AdaptiveRootShellView: View {
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var ledger: MobileLedgerStore
    @ObservedObject var sync: MobileSyncClient

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase

    @State private var activeSection: VietDungSection = .today
    @State private var showCommandSheet: Bool = false

    private static let compactTabs: [VietDungSection] = [.today, .english, .piano, .finance, .sync]

    var body: some View {
        Group {
            if sizeClass == .regular {
                ipadSplitShell
            } else {
                iphoneTabShell
            }
        }
        .background(AppllamaTokens.Semantic.canvas.ignoresSafeArea())
        .sheet(isPresented: $showCommandSheet) {
            QuickCommandSheet(activeSection: $activeSection, study: study)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: scenePhase) { nextPhase in
            if nextPhase != .active {
                ledger.lockImmediately()
                piano.stopAllPlaybackAndNotes()
                if piano.armed { piano.finishTake(interrupted: true) }
            }
        }
        .background(keyboardShortcutsBridge)
    }

    private var ipadSplitShell: some View {
        let selectionBinding = Binding<VietDungSection?>(
            get: { activeSection },
            set: { if let next = $0 { activeSection = next } }
        )
        return NavigationSplitView {
            List(VietDungSection.allCases, selection: selectionBinding) { sec in
                Label(sec.shortLabel, systemImage: sec.symbol(selected: activeSection == sec))
                    .symbolRenderingMode(.hierarchical)
                    .tag(sec)
            }
            .navigationTitle("Việt Dũng")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Image("BrandLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        AppllamaHaptics.selection()
                        showCommandSheet = true
                    } label: { Image(systemName: "command") }
                    .accessibilityLabel("Bảng lệnh nhanh")
                }
            }
        } detail: {
            NavigationStack { destinationView(for: activeSection) }
        }
    }

    private var iphoneTabShell: some View {
        TabView(selection: Binding(
            get: { activeSection == .dictionary ? .english : activeSection },
            set: { AppllamaHaptics.selection(); activeSection = $0 }
        )) {
            ForEach(Self.compactTabs) { tab in
                NavigationStack { destinationView(for: tab) }
                    .tabItem { Label(tab.shortLabel, systemImage: tab.symbol(selected: activeSection == tab)) }
                    .tag(tab)
            }
        }
    }

    @ViewBuilder
    private func destinationView(for section: VietDungSection) -> some View {
        switch section {
        case .today:
            TodayDashboardView(study: study, piano: piano, midi: midi, ledger: ledger, sync: sync,
                               openSection: { activeSection = $0 }, openCommand: { showCommandSheet = true })
        case .english:
            EnglishHubView(study: study, piano: piano, ai: ai, openDictionary: { activeSection = .dictionary })
        case .dictionary:
            DictionaryAndPapersView(study: study)
        case .piano:
            PianoStudioView(piano: piano, midi: midi, study: study, ai: ai)
        case .finance:
            FinanceVaultView(ledger: ledger)
        case .sync:
            SyncAndSecurityView(sync: sync, ledger: ledger, study: study, ai: ai)
        }
    }

    private var keyboardShortcutsBridge: some View {
        HStack(spacing: 0) {
            Button("") { showCommandSheet = true }.keyboardShortcut("k", modifiers: .command)
            Button("") { activeSection = .today }.keyboardShortcut("1", modifiers: .command)
            Button("") { activeSection = .english }.keyboardShortcut("2", modifiers: .command)
            Button("") { activeSection = .dictionary }.keyboardShortcut("3", modifiers: .command)
            Button("") { activeSection = .piano }.keyboardShortcut("4", modifiers: .command)
            Button("") { activeSection = .finance }.keyboardShortcut("5", modifiers: .command)
        }
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }
}

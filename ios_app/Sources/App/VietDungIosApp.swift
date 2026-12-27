import SwiftUI
import Combine
#if canImport(UIKit)
import UIKit
#endif

enum VietDungSection: Int, CaseIterable, Identifiable {
    case today = 0, english = 1, dictionary = 2, piano = 3, finance = 4, sync = 5, utilities = 6
    var id: Int { rawValue }

    var shortLabel: String {
        switch self {
        case .today: return "Hôm nay"
        case .english: return "Tiếng Anh"
        case .dictionary: return "Từ điển"
        case .piano: return "Piano"
        case .finance: return "Thu chi"
        case .sync: return "Cài đặt"
        case .utilities: return "Tiện ích"
        }
    }

    func symbol(selected: Bool) -> String {
        switch self {
        case .today: return selected ? "sparkles.rectangle.stack.fill" : "sparkles.rectangle.stack"
        case .english: return selected ? "book.fill" : "book"
        case .dictionary: return selected ? "character.book.closed.fill" : "character.book.closed"
        case .piano: return "pianokeys.inverse"
        case .finance: return selected ? "chart.bar.doc.horizontal.fill" : "chart.bar.doc.horizontal"
        case .sync: return selected ? "gearshape.fill" : "gearshape"
        case .utilities: return "slider.horizontal.3"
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
                    midi.onEvent = { [weak piano] ev in Task { @MainActor in piano?.handleMIDIEvent(ev) } }
                    midi.onDisconnect = { [weak piano] in
                        Task { @MainActor in
                            piano?.stopAllPlaybackAndNotes()
                            if piano?.armed == true { piano?.finishTake(interrupted: true) }
                        }
                    }
                }
                .onOpenURL { url in _ = ledger.handleIncomingWebhookUrl(url) }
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

    @AppStorage("vd2.settings.keepScreenAwake") private var keepScreenAwake: Bool = true
    @AppStorage("vd2.settings.themeMode") private var themeMode: String = "system"
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase
    @State private var activeSection: VietDungSection = .today
    @State private var showCommandSheet: Bool = false
    @State private var splitVisibility: NavigationSplitViewVisibility = .all

    private static let compactTabs: [VietDungSection] = [.today, .english, .piano, .finance, .sync]
    private let keepAwakeTimer = Timer.publish(every: 25, on: .main, in: .common).autoconnect()

    private var resolvedColorScheme: ColorScheme? {
        switch themeMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        GeometryReader { geo in
            let useWideSplit = sizeClass == .regular && geo.size.width >= 860 && geo.size.width > geo.size.height
            Group {
                if useWideSplit { ipadSplitShell } else { portraitTabShell }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(AppllamaTokens.Semantic.canvas.ignoresSafeArea())
        .preferredColorScheme(resolvedColorScheme)
        .sheet(isPresented: $showCommandSheet) {
            QuickCommandSheet(activeSection: $activeSection, study: study)
                .preferredColorScheme(resolvedColorScheme)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            applyKeepAwake()
            applyWindowUserInterfaceStyle()
        }
        .onChange(of: themeMode) { _ in applyWindowUserInterfaceStyle() }
        .onChange(of: keepScreenAwake) { _ in applyKeepAwake() }
        .onChange(of: scenePhase) { nextPhase in
            applyKeepAwake(isActive: nextPhase == .active)
            if nextPhase != .active {
                ledger.lockImmediately()
                if !piano.isPlayingDemo && !ExpressiveScorePlayer.shared.isPlaying && !IOSCleanMusicPlayer.shared.isPlaying {
                    piano.stopAllPlaybackAndNotes()
                }
                if piano.armed { piano.finishTake(interrupted: true) }
            }
        }
        .onReceive(keepAwakeTimer) { _ in applyKeepAwake() }
        #if canImport(UIKit)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            applyKeepAwake(isActive: true)
        }
        #endif
        .background(keyboardShortcutsBridge)
    }

    private func applyWindowUserInterfaceStyle() {
        #if canImport(UIKit)
        let style: UIUserInterfaceStyle
        switch themeMode {
        case "light": style = .light
        case "dark": style = .dark
        default: style = .unspecified
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let winScene = scene as? UIWindowScene else { continue }
            for win in winScene.windows where win.overrideUserInterfaceStyle != style {
                win.overrideUserInterfaceStyle = style
            }
        }
        #endif
    }

    private func applyKeepAwake(isActive: Bool? = nil) {
        #if canImport(UIKit)
        let active = isActive ?? (scenePhase == .active)
        let wantAwake = keepScreenAwake && active
        if UIApplication.shared.isIdleTimerDisabled != wantAwake {
            UIApplication.shared.isIdleTimerDisabled = wantAwake
        }
        #endif
    }

    private var ipadSplitShell: some View {
        let selectionBinding = Binding<VietDungSection?>(
            get: { activeSection },
            set: { if let next = $0 { activeSection = next } }
        )
        return NavigationSplitView(columnVisibility: $splitVisibility) {
            List(VietDungSection.allCases, selection: selectionBinding) { sec in
                Label(sec.shortLabel, systemImage: sec.symbol(selected: activeSection == sec))
                    .symbolRenderingMode(.hierarchical)
                    .tag(sec)
            }
            .navigationTitle("Việt Dũng")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Image("BrandLogo").resizable().scaledToFit().frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { AppllamaHaptics.selection(); showCommandSheet = true } label: { Image(systemName: "command") }
                        .accessibilityLabel("Bảng lệnh nhanh")
                }
            }
        } detail: {
            NavigationStack { destinationView(for: activeSection) }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var portraitTabShell: some View {
        let mappedTab: VietDungSection = activeSection == .dictionary ? .english : (activeSection == .utilities ? .sync : activeSection)
        return TabView(selection: Binding(
            get: { mappedTab },
            set: { next in
                guard next != mappedTab else { return }
                AppllamaHaptics.selection(); activeSection = next
            }
        )) {
            ForEach(Self.compactTabs) { tab in
                NavigationStack { destinationView(for: tabContent(for: tab)) }
                    .tabItem { Label(tab.shortLabel, systemImage: tab.symbol(selected: mappedTab == tab)) }
                    .tag(tab)
            }
        }
    }

    private func tabContent(for tab: VietDungSection) -> VietDungSection {
        if tab == .english && activeSection == .dictionary { return .dictionary }
        if tab == .sync && activeSection == .utilities { return .utilities }
        return tab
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
            SyncAndSecurityView(sync: sync, ledger: ledger, study: study, ai: ai, openUtilities: { activeSection = .utilities })
        case .utilities:
            SonyAudioUtilitiesView(synth: piano.synth, piano: piano)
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
            Button("") { activeSection = .sync }.keyboardShortcut("6", modifiers: .command)
            Button("") { activeSection = .utilities }.keyboardShortcut("7", modifiers: .command)
        }
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }
}

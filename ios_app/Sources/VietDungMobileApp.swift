import SwiftUI

enum MainMobileSection: String, CaseIterable, Identifiable {
    case learning = "Học Tập"
    case finance = "Thu Chi VCB/MB"
    case syncOta = "Đồng Bộ & OTA"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .learning: return "book.closed.fill"
        case .finance: return "chart.line.uptrend.xyaxis"
        case .syncOta: return "bolt.horizontal.icloud.fill"
        }
    }
}

@main
struct VietDungMobileApp: App {
    @StateObject private var appState = MobileAppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                AdaptiveRootShellView()
                    .environmentObject(appState)
                    .blur(radius: (appState.requireBiometricLock && !appState.isUnlocked) ? 18 : 0)
                    .disabled(appState.requireBiometricLock && !appState.isUnlocked)

                if appState.requireBiometricLock && !appState.isUnlocked {
                    VStack(spacing: 16) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 52))
                            .foregroundColor(.blue)
                        Text("Việt Dũng Đang Khóa Bảo Mật")
                            .font(.title3.bold())
                        Button {
                            appState.unlockWithBiometrics()
                        } label: {
                            Label("Mở Khóa Face ID / Touch ID", systemImage: "faceid")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(28)
                    .background(.ultraThickMaterial)
                    .cornerRadius(20)
                }
            }
            .onAppear {
                Task { await appState.performThreeDeviceSync() }
            }
            .onChange(of: scenePhase) { phase in
                if phase == .background && appState.requireBiometricLock {
                    appState.isUnlocked = false
                } else if phase == .active {
                    appState.loadLocalVault()
                    if appState.requireBiometricLock && !appState.isUnlocked {
                        appState.unlockWithBiometrics()
                    }
                    Task { await appState.performThreeDeviceSync() }
                }
            }
            .onOpenURL { url in
                appState.handleIncomingUrl(url)
            }
        }
    }
}

struct AdaptiveRootShellView: View {
    @EnvironmentObject var appState: MobileAppState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selected: MainMobileSection = .learning

    var body: some View {
        Group {
            if sizeClass == .regular {
                // iPad Quiet Luxury Split View
                NavigationSplitView {
                    List {
                        ForEach(MainMobileSection.allCases) { sec in
                            Button {
                                selected = sec
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: sec.symbol)
                                        .foregroundColor(selected == sec ? .white : .blue)
                                    Text(sec.rawValue)
                                        .foregroundColor(selected == sec ? .white : .primary)
                                    Spacer()
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 10).fill(selected == sec ? Color.blue : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .navigationTitle("Việt Dũng")
                } detail: {
                    sectionContent(selected)
                }
            } else {
                // iPhone Tab Layout (Học Tập First)
                TabView(selection: $selected) {
                    ForEach(MainMobileSection.allCases) { sec in
                        sectionContent(sec)
                            .tabItem { Label(sec.rawValue, systemImage: sec.symbol) }
                            .tag(sec)
                    }
                }
            }
        }
        .overlay(alignment: .top) {
            if !appState.toastBanner.isEmpty {
                Text(appState.toastBanner)
                    .font(.caption.bold())
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.ultraThickMaterial)
                    .cornerRadius(12)
                    .padding(.top, 8)
                    .onTapGesture { appState.toastBanner = "" }
            }
        }
    }

    @ViewBuilder
    private func sectionContent(_ sec: MainMobileSection) -> some View {
        switch sec {
        case .learning: LearningAcademyMobileView()
        case .finance: FinanceAndTrendMobileView()
        case .syncOta: WirelessSyncAndOtaMobileView()
        }
    }
}

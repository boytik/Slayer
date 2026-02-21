//
//  CoinQuestTabView.swift
//  BudgetFirst
//
//  Main navigation hub — 4 guild halls connected by TabView.
//  Dark theme with gold/green accents, custom tab styling.
//  iOS 16+ compatible, works well through iOS 26.
//

import CoreData
import SwiftUI

// MARK: - Active Realm (Tab Selection)

enum VaultRealm: Int, CaseIterable, Identifiable {
    case treasureHall  = 0  // Dashboard / Today
    case scrollArchive = 1  // Ledger / Journal
    case inflationDen  = 2  // Inflation Radar
    case guildQuarters = 3  // Settings / Guild Hall
    
    var id: Int { rawValue }
    
    var realmTitle: String {
        switch self {
        case .treasureHall:  return NSLocalizedString("tab.vault",     comment: "")
        case .scrollArchive: return NSLocalizedString("tab.ledger",    comment: "")
        case .inflationDen:  return NSLocalizedString("tab.inflation", comment: "")
        case .guildQuarters: return NSLocalizedString("tab.guild",     comment: "")
        }
    }
    
    var realmIcon: String {
        switch self {
        case .treasureHall:  return "building.columns.fill"
        case .scrollArchive: return "scroll.fill"
        case .inflationDen:  return "chart.line.uptrend.xyaxis"
        case .guildQuarters: return "gearshape.2.fill"
        }
    }
    
    var activeIcon: String {
        switch self {
        case .treasureHall:  return "building.columns.fill"
        case .scrollArchive: return "scroll.fill"
        case .inflationDen:  return "chart.line.uptrend.xyaxis.circle.fill"
        case .guildQuarters: return "gearshape.2.fill"
        }
    }
}

// MARK: - Main Tab View

struct CoinQuestTabView: View {
    
    @State private var activeRealm: VaultRealm = .treasureHall
    @State private var tabBounceScale: [VaultRealm: CGFloat] = [:]
    
    // Shield privacy overlay
    @Environment(\.scenePhase) private var scenePhase
    @State private var isVaultShielded = false
    
    var body: some View {
        ZStack {
            // Main tab content
            tabContent
            
            // Privacy shield when app goes background
            if isVaultShielded {
                PrivacyShieldOverlay()
                    .transition(.opacity)
                    .zIndex(999)
            }
        }
        .onChange(of: scenePhase) { newPhase in
            withAnimation(.easeInOut(duration: 0.2)) {
                isVaultShielded = (newPhase != .active)
            }
        }
    }
    
    // MARK: - Tab Content
    
    private var tabContent: some View {
        TabView(selection: $activeRealm) {
            
            // Tab 1: Vault Dashboard
            NavigationView {
                TreasureDashboardView()
            }
            .navigationViewStyle(.stack)
            .tag(VaultRealm.treasureHall)
            .tabItem {
                Label(
                    VaultRealm.treasureHall.realmTitle,
                    systemImage: activeRealm == .treasureHall
                        ? VaultRealm.treasureHall.activeIcon
                        : VaultRealm.treasureHall.realmIcon
                )
            }
            
            // Tab 2: Ledger Journal
            NavigationView {
                LedgerJournalView()
            }
            .navigationViewStyle(.stack)
            .tag(VaultRealm.scrollArchive)
            .tabItem {
                Label(
                    VaultRealm.scrollArchive.realmTitle,
                    systemImage: activeRealm == .scrollArchive
                        ? VaultRealm.scrollArchive.activeIcon
                        : VaultRealm.scrollArchive.realmIcon
                )
            }
            
            // Tab 3: Inflation Radar
            NavigationView {
                InflationRadarView()
            }
            .navigationViewStyle(.stack)
            .tag(VaultRealm.inflationDen)
            .tabItem {
                Label(
                    VaultRealm.inflationDen.realmTitle,
                    systemImage: activeRealm == .inflationDen
                        ? VaultRealm.inflationDen.activeIcon
                        : VaultRealm.inflationDen.realmIcon
                )
            }
            
            // Tab 4: Guild Settings
            NavigationView {
                GuildSettingsView()
            }
            .navigationViewStyle(.stack)
            .tag(VaultRealm.guildQuarters)
            .tabItem {
                Label(
                    VaultRealm.guildQuarters.realmTitle,
                    systemImage: activeRealm == .guildQuarters
                        ? VaultRealm.guildQuarters.activeIcon
                        : VaultRealm.guildQuarters.realmIcon
                )
            }
        }
        .tint(.sovereignGold)
        .onAppear {
            configureTabBarAppearance()
        }
    }
    
    // MARK: - Tab Bar Appearance (UIKit bridge)
    
    private func configureTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        
        // Dark background matching vault theme
        appearance.backgroundColor = UIColor(Color.obsidianVault)
        appearance.shadowColor = UIColor(Color.titaniumEdge.opacity(0.4))
        
        // Normal state
        let normalAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor(Color.pewterNote),
            .font: UIFont.systemFont(ofSize: 10, weight: .medium)
        ]
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = normalAttributes
        appearance.stackedLayoutAppearance.normal.iconColor = UIColor(Color.pewterNote)
        
        // Selected state
        let selectedAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor(Color.sovereignGold),
            .font: UIFont.systemFont(ofSize: 10, weight: .bold)
        ]
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = selectedAttributes
        appearance.stackedLayoutAppearance.selected.iconColor = UIColor(Color.sovereignGold)
        
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}

// MARK: - Privacy Shield Overlay

private struct PrivacyShieldOverlay: View {
    
    @State private var lockScale: CGFloat = 0.8
    @State private var lockOpacity: Double = 0
    
    var body: some View {
        ZStack {
            // Full blurred dark cover
            Color.obsidianVault
                .ignoresSafeArea()
            
            // Subtle gradient overlay
            RadialGradient(
                colors: [
                    Color.sovereignGold.opacity(0.05),
                    Color.clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 200
            )
            .ignoresSafeArea()
            
            // Lock emblem
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.ironSafe)
                        .frame(width: 90, height: 90)
                    
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(LinearGradient.treasureSheen)
                }
                .scaleEffect(lockScale)
                .opacity(lockOpacity)
                
                Text("Budget First")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                    .opacity(lockOpacity)
                
                Text("Vault Protected")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.pewterNote)
                    .opacity(lockOpacity)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                lockScale = 1.0
                lockOpacity = 1.0
            }
        }
    }
}

// MARK: - Placeholder Views (Temporary until real views are built)
// These will be replaced by actual files 10, 12, 14, 16

#if DEBUG
// Only needed if the actual view files haven't been created yet
// Remove these once real views exist

//struct TreasureDashboardView: View {
//    var body: some View {
//        Text("Vault").foregroundColor(.platinumInk)
//            .frame(maxWidth: .infinity, maxHeight: .infinity)
//            .background(Color.obsidianVault)
//    }
//}
//
//struct LedgerJournalView: View {
//    var body: some View {
//        Text("Ledger").foregroundColor(.platinumInk)
//            .frame(maxWidth: .infinity, maxHeight: .infinity)
//            .background(Color.obsidianVault)
//    }
//}
//
//struct InflationRadarView: View {
//    var body: some View {
//        Text("Inflation").foregroundColor(.platinumInk)
//            .frame(maxWidth: .infinity, maxHeight: .infinity)
//            .background(Color.obsidianVault)
//    }
//}
//
//struct GuildSettingsView: View {
//    var body: some View {
//        Text("Guild").foregroundColor(.platinumInk)
//            .frame(maxWidth: .infinity, maxHeight: .infinity)
//            .background(Color.obsidianVault)
//    }
//}
#endif

// MARK: - Preview

#if DEBUG
struct CoinQuestTabView_Previews: PreviewProvider {
    static var previews: some View {
        CoinQuestTabView()
            .environment(
                \.managedObjectContext,
                 GoldVaultContainer.shared.persistentVault.viewContext
            )
            .environmentObject(GoldVaultContainer.shared)
            .preferredColorScheme(.dark)
    }
}
#endif

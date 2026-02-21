//
//  CoinQuestApp.swift
//  CoinQuest
//
//  Financial Literacy Gamified Tracker
//

import CoreData
import SwiftUI

@main
struct CoinQuestApp: App {
    
    // MARK: - Persistent Vault (Core Data)
    
    @StateObject private var vaultKeeper = GoldVaultContainer.shared
    
    // MARK: - App Lifecycle State
    
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var isVaultUnlocking = true // Loading screen flag
    
    var body: some Scene {
        WindowGroup {
            ZStack {
                // Layer 1: Dark foundation
                Color.obsidianVault
                    .ignoresSafeArea()
                
                // Layer 2: Content routing
                if isVaultUnlocking {
                    VaultLoadingView {
                        withAnimation(.easeInOut(duration: 0.6)) {
                            isVaultUnlocking = false
                        }
                    }
                    .transition(.opacity)
                } else if !hasCompletedOnboarding {
                    WealthOnboardingView {
                        withAnimation(.easeInOut(duration: 0.5)) {
                            hasCompletedOnboarding = true
                        }
                    }
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing),
                        removal: .opacity
                    ))
                } else {
                    CoinQuestTabView()
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: isVaultUnlocking)
            .animation(.easeInOut(duration: 0.4), value: hasCompletedOnboarding)
            .environment(\.managedObjectContext, vaultKeeper.persistentVault.viewContext)
            .environmentObject(vaultKeeper)
            .preferredColorScheme(.dark)
        }
    }
}

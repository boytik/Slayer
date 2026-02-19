//
//  VaultPalette.swift
//  BudgetFirst
//
//  Color palette with financial-gamified naming convention
//  All colors designed for dark theme with gold & green accents
//

import SwiftUI

// MARK: - Vault Palette (Core Colors)

extension Color {
    
    // ── Foundations (Backgrounds) ──
    
    /// Deep black-charcoal — the main vault floor
    static let obsidianVault = Color(red: 0.07, green: 0.07, blue: 0.09)
    
    /// Slightly lighter dark — card surfaces, elevated layers
    static let ironSafe = Color(red: 0.12, green: 0.12, blue: 0.15)
    
    /// Mid-dark surface — secondary panels, grouped backgrounds
    static let steelLedger = Color(red: 0.17, green: 0.17, blue: 0.21)
    
    /// Subtle separator / border tint
    static let titaniumEdge = Color(red: 0.25, green: 0.25, blue: 0.30)
    
    // ── Gold Accent Family ──
    
    /// Primary gold — achievements, highlights, XP bars
    static let sovereignGold = Color(red: 0.97, green: 0.82, blue: 0.20)
    
    /// Muted gold — secondary emphasis, inactive gold elements
    static let dustyDoubloon = Color(red: 0.75, green: 0.63, blue: 0.18)
    
    /// Light gold shimmer — subtle glow, progress trail
    static let bullionGlow = Color(red: 1.0, green: 0.91, blue: 0.50)
    
    // ── Green Accent Family ──
    
    /// Vibrant green — income, positive balance, growth
    static let emeraldProfit = Color(red: 0.18, green: 0.80, blue: 0.44)
    
    /// Deep green — backgrounds for positive indicators
    static let mintVault = Color(red: 0.10, green: 0.55, blue: 0.32)
    
    /// Soft green tint — subtle positive highlight
    static let jadeLedger = Color(red: 0.20, green: 0.90, blue: 0.55).opacity(0.15)
    
    // ── Risk & Warning ──
    
    /// Amber warning — risk categories, attention states
    static let amberAlert = Color(red: 1.0, green: 0.72, blue: 0.20)
    
    /// Red danger — deficit, overspending, critical risk
    static let rubyDebt = Color(red: 0.92, green: 0.26, blue: 0.28)
    
    /// Soft red tint — background for negative indicators
    static let debtShadow = Color(red: 0.92, green: 0.26, blue: 0.28).opacity(0.12)
    
    // ── Text Hierarchy ──
    
    /// Primary text — bright white for headings, key numbers
    static let platinumInk = Color(red: 0.96, green: 0.96, blue: 0.98)
    
    /// Secondary text — descriptions, labels
    static let silverScript = Color(red: 0.68, green: 0.68, blue: 0.73)
    
    /// Tertiary text — hints, timestamps, disabled
    static let pewterNote = Color(red: 0.45, green: 0.45, blue: 0.50)
    
    // ── Special Surfaces ──
    
    /// Frosted glass card overlay
    static let frostVeil = Color.white.opacity(0.06)
    
    /// Highlight surface behind active tab / selected item
    static let glowForge = Color(red: 0.97, green: 0.82, blue: 0.20).opacity(0.10)
}

// MARK: - Gradient Presets

extension LinearGradient {
    
    /// Gold shimmer gradient — for headers, achievement banners
    static let treasureSheen = LinearGradient(
        colors: [.sovereignGold, .dustyDoubloon],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    /// Green prosperity gradient — income cards, positive states
    static let prosperityFlow = LinearGradient(
        colors: [.emeraldProfit, .mintVault],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    /// Dark depth gradient — card backgrounds with subtle depth
    static let vaultDepth = LinearGradient(
        colors: [.ironSafe, .obsidianVault],
        startPoint: .top,
        endPoint: .bottom
    )
    
    /// Risk warning gradient — attention banners
    static let cautionBand = LinearGradient(
        colors: [.amberAlert, .sovereignGold],
        startPoint: .leading,
        endPoint: .trailing
    )
    
    /// Danger gradient — deficit / overspend indicators
    static let debtFlame = LinearGradient(
        colors: [.rubyDebt, Color(red: 0.70, green: 0.15, blue: 0.18)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Shadow Presets

extension View {
    
    /// Soft gold glow beneath achievement elements
    func sovereignShadow(radius: CGFloat = 12) -> some View {
        self.shadow(color: .sovereignGold.opacity(0.25), radius: radius, x: 0, y: 4)
    }
    
    /// Subtle dark lift for cards
    func vaultElevation(radius: CGFloat = 8) -> some View {
        self.shadow(color: .black.opacity(0.35), radius: radius, x: 0, y: 4)
    }
    
    /// Green glow for positive balance elements
    func profitGlow(radius: CGFloat = 10) -> some View {
        self.shadow(color: .emeraldProfit.opacity(0.20), radius: radius, x: 0, y: 3)
    }
}

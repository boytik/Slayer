//
//  VaultHaptics.swift
//  BudgetFirst
//
//  Tactile feedback (3.2) — UIImpactFeedbackGenerator for key actions.
//

import UIKit

/// Central haptics service for consistent tactile feedback.
enum VaultHaptics {
    
    /// Success — e.g. saving expense, completing action
    static func success() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }
    
    /// Light — e.g. earning XP
    static func light() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
    
    /// Warning — e.g. deleting entry
    static func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }
    
    /// Heavy — e.g. new rank achieved
    static func heavy() {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()
    }
    
    /// Selection — e.g. swipe in Ledger
    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }
}

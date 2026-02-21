//
//  WealthOnboardingViewModel.swift
//  BudgetFirst
//
//  ViewModel for the onboarding quest — guides the new Guardian
//  through vault setup: welcome, diagnostic explanation,
//  inflation radar intro, gamification preview, and initial config.
//

import SwiftUI
import CoreData
import Combine

// MARK: - Onboarding Scroll Steps

enum ScrollChapter: Int, CaseIterable {
    case welcomeGate     = 0  // Welcome, Guardian
    case diagnosticPact  = 1  // 7-Day Diagnostic explanation
    case inflationMap    = 2  // Inflation Radar intro
    case rankReveal      = 3  // Gamification / XP / Ranks
    case vaultConfig     = 4  // Income + dates setup
    case guildPledge     = 5  // Choose risk categories
    case finalSeal       = 6  // Confirmation & enter
    
    var isInfoSlide: Bool {
        switch self {
        case .welcomeGate, .diagnosticPact, .inflationMap, .rankReveal:
            return true
        case .vaultConfig, .guildPledge, .finalSeal:
            return false
        }
    }
    
    var progressFraction: CGFloat {
        CGFloat(self.rawValue) / CGFloat(ScrollChapter.allCases.count - 1)
    }
}

// MARK: - Spending Path (How user spends)

enum CoinPath: String, CaseIterable, Identifiable {
    case card   = "card"
    case cash   = "cash"
    case mixed  = "mixed"
    
    var id: String { rawValue }
    
    var displayTitle: String {
        switch self {
        case .card:  return "Mostly Card"
        case .cash:  return "Often Cash"
        case .mixed: return "Mixed"
        }
    }
    
    var emblemIcon: String {
        switch self {
        case .card:  return "creditcard.fill"
        case .cash:  return "banknote.fill"
        case .mixed: return "arrow.triangle.branch"
        }
    }
}

// MARK: - Default Guild Blueprint

struct GuildBlueprint: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let icon: String
    let defaultShare: Double
    var isPatrolled: Bool = false // risk-watched
    
    static let defaultRoster: [GuildBlueprint] = [
        GuildBlueprint(title: "Food",           icon: "fork.knife",          defaultShare: 0.25),
        GuildBlueprint(title: "Transport",       icon: "car.fill",            defaultShare: 0.10),
        GuildBlueprint(title: "Home",            icon: "house.fill",          defaultShare: 0.15),
        GuildBlueprint(title: "Utilities",       icon: "bolt.fill",           defaultShare: 0.08),
        GuildBlueprint(title: "Subscriptions",   icon: "repeat.circle.fill",  defaultShare: 0.05),
        GuildBlueprint(title: "Health",          icon: "heart.fill",          defaultShare: 0.07),
        GuildBlueprint(title: "Entertainment",   icon: "gamecontroller.fill", defaultShare: 0.10),
        GuildBlueprint(title: "Shopping",        icon: "bag.fill",            defaultShare: 0.10),
        GuildBlueprint(title: "Family",          icon: "person.2.fill",       defaultShare: 0.07),
        GuildBlueprint(title: "Other",           icon: "ellipsis.circle.fill",defaultShare: 0.03),
    ]
}

// MARK: - Wealth Onboarding ViewModel

final class WealthOnboardingViewModel: ObservableObject {
    
    // MARK: - Navigation State
    
    @Published var currentChapter: ScrollChapter = .welcomeGate
    @Published var scrollDirection: Edge = .trailing  // animation hint
    @Published var isTransitioning = false
    
    // MARK: - Vault Config (Step: vaultConfig)
    
    @Published var incomeBountyText: String = ""
    @Published var originDate: Date = Date()
    @Published var useCalendarMonth: Bool = true
    @Published var customHorizonDate: Date = Calendar.current.endOfMonth(for: Date())
    @Published var chosenCoinPath: CoinPath = .card
    
    // MARK: - Guild Pledge (Step: guildPledge)
    
    @Published var guildRoster: [GuildBlueprint] = GuildBlueprint.defaultRoster
    @Published var patrolledGuildIDs: Set<UUID> = []
    
    // MARK: - Validation
    
    @Published var bountyValidationNote: String? = nil
    
    // MARK: - Computed Properties
    
    var parsedBounty: Decimal? {
        let cleaned = incomeBountyText
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard let value = Decimal(string: cleaned), value > 0 else { return nil }
        return value
    }
    
    var isBountyValid: Bool {
        parsedBounty != nil
    }
    
    var horizonDate: Date {
        useCalendarMonth
            ? Calendar.current.endOfMonth(for: originDate)
            : customHorizonDate
    }
    
    var daysInEpoch: Int {
        max(1, Calendar.current.dateComponents([.day], from: originDate, to: horizonDate).day ?? 30)
    }
    
    var patrolledCount: Int {
        patrolledGuildIDs.count
    }
    
    var canProceedFromConfig: Bool {
        isBountyValid && daysInEpoch > 0
    }
    
    var canProceedFromPledge: Bool {
        patrolledGuildIDs.count >= 2 && patrolledGuildIDs.count <= 5
    }
    
    var isFirstChapter: Bool {
        currentChapter == .welcomeGate
    }
    
    var isLastChapter: Bool {
        currentChapter == .finalSeal
    }
    
    // MARK: - Navigation Actions
    
    func advanceChapter() {
        guard !isTransitioning else { return }
        guard let next = ScrollChapter(rawValue: currentChapter.rawValue + 1) else { return }
        
        // Validate before leaving config
        if currentChapter == .vaultConfig && !canProceedFromConfig {
            bountyValidationNote = "Enter a valid income amount"
            return
        }
        
        if currentChapter == .guildPledge && !canProceedFromPledge {
            return
        }
        
        bountyValidationNote = nil
        scrollDirection = .trailing
        isTransitioning = true
        
        withAnimation(.easeInOut(duration: 0.4)) {
            currentChapter = next
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            self?.isTransitioning = false
        }
    }
    
    func retreatChapter() {
        guard !isTransitioning else { return }
        guard let prev = ScrollChapter(rawValue: currentChapter.rawValue - 1) else { return }
        
        bountyValidationNote = nil
        scrollDirection = .leading
        isTransitioning = true
        
        withAnimation(.easeInOut(duration: 0.4)) {
            currentChapter = prev
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            self?.isTransitioning = false
        }
    }
    
    // MARK: - Guild Patrol Toggle
    
    func togglePatrol(for guildID: UUID) {
        if patrolledGuildIDs.contains(guildID) {
            patrolledGuildIDs.remove(guildID)
        } else {
            // Max 5 patrolled guilds
            guard patrolledGuildIDs.count < 5 else { return }
            patrolledGuildIDs.insert(guildID)
        }
    }
    
    func isPatrolled(_ guildID: UUID) -> Bool {
        patrolledGuildIDs.contains(guildID)
    }
    
    // MARK: - Validate Income Input
    
    func validateBountyInput() {
        if incomeBountyText.isEmpty {
            bountyValidationNote = nil
        } else if parsedBounty == nil {
            bountyValidationNote = "Enter a positive number"
        } else {
            bountyValidationNote = nil
        }
    }
    
    // MARK: - Seal the Vault (Persist to Core Data)
    
    func sealInitialVault(context: NSManagedObjectContext, completion: @escaping () -> Void) {
        let bounty = parsedBounty ?? Decimal(1000)
        
        context.perform { [weak self] in
            guard let self = self else { return }
            
            let now = Date()
            let localeCurrency = Locale.current.currency?.identifier ?? "USD"
            let currencyCode = localeCurrency == "RUB" ? "USD" : localeCurrency
            
            // 1) Create TreasureEpoch (Period)
            let epoch = NSEntityDescription.insertNewObject(
                forEntityName: "TreasureEpoch",
                into: context
            )
            let epochID = UUID()
            epoch.setValue(epochID,                      forKey: "epochID")
            epoch.setValue(self.originDate,              forKey: "originDate")
            epoch.setValue(self.horizonDate,             forKey: "horizonDate")
            epoch.setValue(bounty as NSDecimalNumber,    forKey: "incomeBounty")
            epoch.setValue(currencyCode,                 forKey: "currencyRune")
            epoch.setValue(now,                          forKey: "mintedAt")
            epoch.setValue(now,                          forKey: "revisedAt")
            epoch.setValue(self.useCalendarMonth ? "calendarMonth" : "custom",
                                                        forKey: "calculusMode")
            epoch.setValue(self.chosenCoinPath.rawValue, forKey: "spendingPath")
            epoch.setValue(true,                         forKey: "isReigning")
            
            // 2) Create SpendingGuilds (Categories)
            for (index, blueprint) in self.guildRoster.enumerated() {
                let guild = NSEntityDescription.insertNewObject(
                    forEntityName: "SpendingGuild",
                    into: context
                )
                guild.setValue(blueprint.id,                forKey: "guildID")
                guild.setValue(blueprint.title,             forKey: "guildTitle")
                guild.setValue(blueprint.icon,              forKey: "emblemIcon")
                guild.setValue(Int16(index),                forKey: "rankOrder")
                guild.setValue(false,                       forKey: "isCloaked")
                guild.setValue(false,                       forKey: "isPinned")
                guild.setValue(self.patrolledGuildIDs.contains(blueprint.id),
                                                           forKey: "isPatrolled")
                guild.setValue(blueprint.defaultShare,      forKey: "expectedTribute")
                guild.setValue(now,                         forKey: "mintedAt")
                guild.setValue(now,                         forKey: "revisedAt")
                guild.setValue(blueprint.title == "Other",  forKey: "isAncient")
            }
            
            // 3) Create GuildRulebook (Settings singleton)
            let rulebook = NSEntityDescription.insertNewObject(
                forEntityName: "GuildRulebook",
                into: context
            )
            rulebook.setValue(UUID(),  forKey: "rulebookID")
            rulebook.setValue(false,   forKey: "hideTreasures")
            rulebook.setValue(false,   forKey: "shieldInSwitcher")
            rulebook.setValue(false,   forKey: "heraldEnabled")
            rulebook.setValue(now,     forKey: "mintedAt")
            rulebook.setValue(now,     forKey: "revisedAt")
            
            // 4) Save
            do {
                try context.save()
                DispatchQueue.main.async {
                    completion()
                }
            } catch {
                #if DEBUG
                print("⚠️ Vault seal failed during onboarding: \(error)")
                #endif
                DispatchQueue.main.async {
                    completion()
                }
            }
        }
    }
}

// MARK: - Calendar Helpers

extension Calendar {
    
    /// Returns the last moment of the month containing `date`
    func endOfMonth(for date: Date) -> Date {
        guard let range = self.range(of: .day, in: .month, for: date),
              let lastDay = range.last else {
            // Fallback: 30 days from date
            return self.date(byAdding: .day, value: 30, to: date) ?? date
        }
        
        var components = self.dateComponents([.year, .month], from: date)
        components.day = lastDay
        components.hour = 23
        components.minute = 59
        components.second = 59
        
        return self.date(from: components) ?? date
    }
}

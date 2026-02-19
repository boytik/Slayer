//
//  TreasureDashboardViewModel.swift
//  BudgetFirst
//
//  ViewModel for the Vault Dashboard (Today screen).
//  Manages balance, forecast, risk guilds, 7-day diagnostic,
//  XP tracking, streaks, and quick expense logging.
//  All Core Data access via UUID — no direct relationships.
//

import SwiftUI
import CoreData
import Combine

// MARK: - Dashboard Loading State

enum VaultLoadingState<T> {
    case idle
    case loading
    case loaded(T)
    case empty
    case error(String)
}

// MARK: - Forecast Scenario

struct EpochForecast {
    let currentPaceBalance: Decimal
    let optimisticBalance: Decimal
    let pessimisticBalance: Decimal
    let zeroFundsDate: Date?
    let dailyBurnRate: Decimal
    let daysRemaining: Int
    let explanations: [String]
}

// MARK: - Risk Guild Model

struct RiskGuildReport: Identifiable {
    let id: UUID          // guildID
    let guildTitle: String
    let emblemIcon: String
    let spentAmount: Decimal
    let expectedByNow: Decimal
    let riskTier: RiskTier
    let reason: String
}

enum RiskTier: String, Comparable {
    case onTrack   = "onTrack"
    case caution   = "caution"
    case highRisk  = "highRisk"
    
    private var sortOrder: Int {
        switch self {
        case .highRisk: return 2
        case .caution:  return 1
        case .onTrack:  return 0
        }
    }
    
    static func < (lhs: RiskTier, rhs: RiskTier) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
    
    var accentColor: Color {
        switch self {
        case .onTrack:  return .emeraldProfit
        case .caution:  return .amberAlert
        case .highRisk: return .rubyDebt
        }
    }
    
    var displayLabel: String {
        switch self {
        case .onTrack:  return NSLocalizedString("risk.normal",    comment: "")
        case .caution:  return NSLocalizedString("risk.attention", comment: "")
        case .highRisk: return NSLocalizedString("risk.high",      comment: "")
        }
    }
}

// MARK: - Dashboard Snapshot

struct VaultDashboardSnapshot {
    let epochID: UUID
    let incomeBounty: Decimal
    let originDate: Date
    let horizonDate: Date
    let currencyRune: String
    let totalSpent: Decimal
    let remainingBalance: Decimal
    let diagnosticDay: Int?        // 1-7 or nil if past diagnostic
    let isDiagnosticMode: Bool
    let forecast: EpochForecast
    let riskGuilds: [RiskGuildReport]
    let dailyLimit: Decimal
    let streakDays: Int
    let totalXP: Int
    let guardianRank: GuardianRank
}

// MARK: - Guardian Ranks (Gamification)

enum GuardianRank: String, CaseIterable {
    case apprentice  = "apprentice"
    case keeper      = "keeper"
    case treasurer   = "treasurer"
    case vaultMaster = "vaultMaster"
    case sovereign   = "sovereign"
    
    var displayTitle: String {
        switch self {
        case .apprentice:  return NSLocalizedString("gamification.rank.apprentice",  comment: "")
        case .keeper:      return NSLocalizedString("gamification.rank.keeper",      comment: "")
        case .treasurer:   return NSLocalizedString("gamification.rank.treasurer",   comment: "")
        case .vaultMaster: return NSLocalizedString("gamification.rank.vaultMaster", comment: "")
        case .sovereign:   return NSLocalizedString("gamification.rank.sovereign",   comment: "")
        }
    }
    
    var emblemIcon: String {
        switch self {
        case .apprentice:  return "shield"
        case .keeper:      return "shield.lefthalf.filled"
        case .treasurer:   return "shield.fill"
        case .vaultMaster: return "shield.checkered"
        case .sovereign:   return "crown.fill"
        }
    }
    
    var xpThreshold: Int {
        switch self {
        case .apprentice:  return 0
        case .keeper:      return 500
        case .treasurer:   return 2000
        case .vaultMaster: return 5000
        case .sovereign:   return 10000
        }
    }
    
    static func rank(forXP xp: Int) -> GuardianRank {
        let sorted = allCases.sorted { $0.xpThreshold > $1.xpThreshold }
        return sorted.first { xp >= $0.xpThreshold } ?? .apprentice
    }
    
    var nextRank: GuardianRank? {
        let all = GuardianRank.allCases
        guard let index = all.firstIndex(of: self),
              index + 1 < all.count else { return nil }
        return all[index + 1]
    }
}

// MARK: - Quick Expense Draft

struct CoinFlowDraft {
    var amountText: String = ""
    var selectedGuildID: UUID? = nil
    var scrollMemo: String = ""
    var ledgerDate: Date = Date()
    
    var parsedAmount: Decimal? {
        let cleaned = amountText
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard let val = Decimal(string: cleaned), val > 0 else { return nil }
        return val
    }
    
    var isValid: Bool {
        parsedAmount != nil && selectedGuildID != nil
    }
    
    mutating func reset() {
        amountText = ""
        selectedGuildID = nil
        scrollMemo = ""
        ledgerDate = Date()
    }
}

// MARK: - Guild Quick Pick (for expense sheet)

struct GuildQuickPick: Identifiable, Hashable {
    let id: UUID
    let title: String
    let icon: String
    let isPinned: Bool
    let isPatrolled: Bool
}

// MARK: - Treasure Dashboard ViewModel

final class TreasureDashboardViewModel: ObservableObject {
    
    // MARK: - Published State
    
    @Published var vaultState: VaultLoadingState<VaultDashboardSnapshot> = .idle
    @Published var expenseDraft = CoinFlowDraft()
    @Published var quickGuilds: [GuildQuickPick] = []
    @Published var isExpenseSheetOpen = false
    @Published var isIncomeSheetOpen = false
    @Published var hideTreasures = false
    @Published var toastMessage: String? = nil
    @Published var xpJustEarned: Int = 0
    @Published var showXPToast = false
    
    // MARK: - Private
    
    private var viewContext: NSManagedObjectContext
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - XP Constants
    
    private let xpPerExpense: Int = 10
    private let xpPerStreak: Int = 25
    private let xpDiagnosticBonus: Int = 50
    
    // MARK: - Init
    
    init(context: NSManagedObjectContext) {
        self.viewContext = context
    }
    
    // MARK: - Load Dashboard
    
    func summonVaultData() {
        vaultState = .loading
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            // 1) Fetch active epoch
            guard let epoch = self.fetchReigningEpoch() else {
                DispatchQueue.main.async {
                    self.vaultState = .empty
                }
                return
            }
            
            let epochID = epoch.value(forKey: "epochID") as! UUID
            let income = epoch.value(forKey: "incomeBounty") as! NSDecimalNumber
            let origin = epoch.value(forKey: "originDate") as! Date
            let horizon = epoch.value(forKey: "horizonDate") as! Date
            let currency = epoch.value(forKey: "currencyRune") as! String
            
            // 2) Fetch all expenses for this epoch
            let flows = self.fetchCoinFlows(epochID: epochID, kind: "expense")
            let totalSpent = flows.reduce(Decimal.zero) { sum, flow in
                sum + (flow.value(forKey: "treasure") as! NSDecimalNumber).decimalValue
            }
            
            let remaining = income.decimalValue - totalSpent
            
            // 3) Diagnostic mode check
            let calendar = Calendar.current
            let daysSinceOrigin = calendar.dateComponents([.day], from: origin, to: Date()).day ?? 0
            let isDiagnostic = daysSinceOrigin < 7
            let diagnosticDay: Int? = isDiagnostic ? min(daysSinceOrigin + 1, 7) : nil
            
            // 4) Calculate forecast
            let daysTotal = max(1, calendar.dateComponents([.day], from: origin, to: horizon).day ?? 30)
            let daysElapsed = max(1, daysSinceOrigin)
            let daysRemaining = max(0, daysTotal - daysElapsed)
            
            let forecast = self.forgeForecast(
                income: income.decimalValue,
                totalSpent: totalSpent,
                daysElapsed: daysElapsed,
                daysTotal: daysTotal,
                daysRemaining: daysRemaining,
                horizon: horizon
            )
            
            let dailyLimit: Decimal = daysRemaining > 0
                ? remaining / Decimal(daysRemaining)
                : 0
            
            // 5) Evaluate risk guilds
            let riskGuilds = self.evaluateGuildRisks(
                epochID: epochID,
                flows: flows,
                daysElapsed: daysElapsed,
                daysTotal: daysTotal
            )
            
            // 6) Calculate streak & XP
            let streak = self.calculateStreak(epochID: epochID, from: origin)
            let totalXP = self.calculateTotalXP(
                flowCount: flows.count,
                streakDays: streak,
                isDiagnosticComplete: !isDiagnostic && daysSinceOrigin >= 7
            )
            let rank = GuardianRank.rank(forXP: totalXP)
            
            // 7) Load quick guilds
            let guilds = self.fetchQuickGuilds()
            
            // 8) Load privacy setting
            let hideAmounts = self.fetchHideTreasures()
            
            // Build snapshot
            let snapshot = VaultDashboardSnapshot(
                epochID: epochID,
                incomeBounty: income.decimalValue,
                originDate: origin,
                horizonDate: horizon,
                currencyRune: currency,
                totalSpent: totalSpent,
                remainingBalance: remaining,
                diagnosticDay: diagnosticDay,
                isDiagnosticMode: isDiagnostic,
                forecast: forecast,
                riskGuilds: Array(riskGuilds.prefix(3)),
                dailyLimit: dailyLimit,
                streakDays: streak,
                totalXP: totalXP,
                guardianRank: rank
            )
            
            DispatchQueue.main.async {
                self.vaultState = .loaded(snapshot)
                self.quickGuilds = guilds
                self.hideTreasures = hideAmounts
            }
        }
    }
    
    // MARK: - Seal Expense (Save)
    
    func sealExpense() {
        guard let amount = expenseDraft.parsedAmount,
              let guildID = expenseDraft.selectedGuildID else { return }
        
        // Get epochID from current state
        guard case .loaded(let snapshot) = vaultState else { return }
        
        let now = Date()
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let flow = NSEntityDescription.insertNewObject(
                forEntityName: "CoinFlow",
                into: self.viewContext
            )
            
            flow.setValue(UUID(),                        forKey: "flowID")
            flow.setValue(snapshot.epochID,              forKey: "epochID")
            flow.setValue("expense",                     forKey: "flowKind")
            flow.setValue(amount as NSDecimalNumber,     forKey: "treasure")
            flow.setValue(self.expenseDraft.ledgerDate,  forKey: "ledgerDate")
            flow.setValue(guildID,                       forKey: "guildID")
            flow.setValue(self.expenseDraft.scrollMemo.isEmpty
                         ? nil : self.expenseDraft.scrollMemo,
                                                        forKey: "scrollMemo")
            flow.setValue("manual",                      forKey: "originSource")
            flow.setValue(now,                           forKey: "mintedAt")
            flow.setValue(now,                           forKey: "revisedAt")
            flow.setValue(false,                         forKey: "isBanished")
            
            do {
                try self.viewContext.save()
                
                DispatchQueue.main.async {
                    self.expenseDraft.reset()
                    self.isExpenseSheetOpen = false
                    
                    // XP reward
                    self.xpJustEarned = self.xpPerExpense
                    self.showXPToast = true
                    
                    // Dismiss toast after delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        withAnimation { self.showXPToast = false }
                    }
                    
                    // Reload dashboard
                    self.summonVaultData()
                }
            } catch {
                DispatchQueue.main.async {
                    self.toastMessage = NSLocalizedString("common.error", comment: "")
                }
                #if DEBUG
                print("⚠️ Failed to seal expense: \(error)")
                #endif
            }
        }
    }
    
    // MARK: - Toggle Privacy
    
    func toggleTreasureVisibility() {
        hideTreasures.toggle()
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            if let rulebook = self.fetchGuildRulebook() {
                rulebook.setValue(self.hideTreasures, forKey: "hideTreasures")
                rulebook.setValue(Date(),             forKey: "revisedAt")
                try? self.viewContext.save()
            }
        }
    }
    
    // MARK: - Format Helpers
    
    func formatTreasure(_ value: Decimal, currency: String = "USD") -> String {
        if hideTreasures { return "•••" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        formatter.maximumFractionDigits = 0
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }
    
    func formatTreasureCompact(_ value: Decimal) -> String {
        if hideTreasures { return "•••" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }
}

// MARK: - Core Data Fetch Helpers

extension TreasureDashboardViewModel {
    
    private func fetchReigningEpoch() -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TreasureEpoch")
        request.predicate = NSPredicate(format: "isReigning == YES")
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }
    
    private func fetchCoinFlows(epochID: UUID, kind: String) -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "epochID == %@", epochID as CVarArg),
            NSPredicate(format: "flowKind == %@", kind),
            NSPredicate(format: "isBanished == NO")
        ])
        request.sortDescriptors = [NSSortDescriptor(key: "ledgerDate", ascending: false)]
        return (try? viewContext.fetch(request)) ?? []
    }
    
    private func fetchQuickGuilds() -> [GuildQuickPick] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        request.predicate = NSPredicate(format: "isCloaked == NO")
        request.sortDescriptors = [
            NSSortDescriptor(key: "isPinned", ascending: false),
            NSSortDescriptor(key: "rankOrder", ascending: true)
        ]
        
        guard let results = try? viewContext.fetch(request) else { return [] }
        
        return results.map { guild in
            GuildQuickPick(
                id: guild.value(forKey: "guildID") as! UUID,
                title: guild.value(forKey: "guildTitle") as! String,
                icon: guild.value(forKey: "emblemIcon") as! String,
                isPinned: guild.value(forKey: "isPinned") as! Bool,
                isPatrolled: guild.value(forKey: "isPatrolled") as! Bool
            )
        }
    }
    
    private func fetchGuildRulebook() -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "GuildRulebook")
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }
    
    private func fetchHideTreasures() -> Bool {
        guard let rulebook = fetchGuildRulebook() else { return false }
        return rulebook.value(forKey: "hideTreasures") as? Bool ?? false
    }
}

// MARK: - Forecast Engine

extension TreasureDashboardViewModel {
    
    private func forgeForecast(
        income: Decimal,
        totalSpent: Decimal,
        daysElapsed: Int,
        daysTotal: Int,
        daysRemaining: Int,
        horizon: Date
    ) -> EpochForecast {
        
        let remaining = income - totalSpent
        let dailyRate: Decimal = daysElapsed > 0
            ? totalSpent / Decimal(daysElapsed)
            : 0
        
        // Current pace: extrapolate daily rate
        let projectedTotalSpend = dailyRate * Decimal(daysTotal)
        let currentPaceBalance = income - projectedTotalSpend
        
        // Optimistic: 20% less spending going forward
        let optimisticDailyRate = dailyRate * Decimal(0.8)
        let optimisticFutureSpend = optimisticDailyRate * Decimal(daysRemaining)
        let optimisticBalance = remaining - optimisticFutureSpend
        
        // Pessimistic: 30% more spending going forward
        let pessimisticDailyRate = dailyRate * Decimal(1.3)
        let pessimisticFutureSpend = pessimisticDailyRate * Decimal(daysRemaining)
        let pessimisticBalance = remaining - pessimisticFutureSpend
        
        // Zero funds date estimate
        var zeroDate: Date? = nil
        if dailyRate > 0 && remaining > 0 {
            let daysUntilZero = Int((remaining as NSDecimalNumber).doubleValue
                                    / (dailyRate as NSDecimalNumber).doubleValue)
            zeroDate = Calendar.current.date(byAdding: .day, value: daysUntilZero, to: Date())
            
            // Only show if before horizon
            if let zd = zeroDate, zd > horizon {
                zeroDate = nil
            }
        }
        
        // Explanations
        var explanations: [String] = []
        if dailyRate > 0 {
            let dailyFormatted = formatTreasureCompact(dailyRate)
            explanations.append("You spend about \(dailyFormatted) per day on average.")
        }
        if currentPaceBalance < 0 {
            explanations.append("At this pace, you'll exceed your budget before month end.")
        } else if daysRemaining > 0 {
            let safeDaily = formatTreasureCompact(remaining / Decimal(daysRemaining))
            explanations.append("Safe daily limit: \(safeDaily) for the remaining \(daysRemaining) days.")
        }
        if let zd = zeroDate {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            explanations.append("Funds may reach zero around \(formatter.string(from: zd)).")
        }
        
        return EpochForecast(
            currentPaceBalance: currentPaceBalance,
            optimisticBalance: optimisticBalance,
            pessimisticBalance: pessimisticBalance,
            zeroFundsDate: zeroDate,
            dailyBurnRate: dailyRate,
            daysRemaining: daysRemaining,
            explanations: explanations
        )
    }
}

// MARK: - Risk Evaluation Engine

extension TreasureDashboardViewModel {
    
    private func evaluateGuildRisks(
        epochID: UUID,
        flows: [NSManagedObject],
        daysElapsed: Int,
        daysTotal: Int
    ) -> [RiskGuildReport] {
        
        // Group spending by guild
        var guildSpending: [UUID: Decimal] = [:]
        for flow in flows {
            guard let guildID = flow.value(forKey: "guildID") as? UUID else { continue }
            let amount = (flow.value(forKey: "treasure") as! NSDecimalNumber).decimalValue
            guildSpending[guildID, default: .zero] += amount
        }
        
        // Fetch guild metadata
        let guildRequest = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        guildRequest.predicate = NSPredicate(format: "isCloaked == NO")
        guard let guilds = try? viewContext.fetch(guildRequest) else { return [] }
        
        let totalSpent = guildSpending.values.reduce(Decimal.zero, +)
        let elapsedFraction = Double(daysElapsed) / Double(max(1, daysTotal))
        
        var reports: [RiskGuildReport] = []
        
        for guild in guilds {
            let guildID = guild.value(forKey: "guildID") as! UUID
            let title = guild.value(forKey: "guildTitle") as! String
            let icon = guild.value(forKey: "emblemIcon") as! String
            let expectedShare = guild.value(forKey: "expectedTribute") as! Double
            let isPatrolled = guild.value(forKey: "isPatrolled") as! Bool
            
            let spent = guildSpending[guildID] ?? .zero
            guard spent > 0 else { continue }
            
            // Expected spending by now
            let expectedByNow = Decimal(expectedShare * elapsedFraction)
                * (totalSpent > 0 ? totalSpent / Decimal(expectedShare > 0 ? expectedShare : 1.0) : .zero)
            
            let actualShare = totalSpent > 0
                ? (spent as NSDecimalNumber).doubleValue / (totalSpent as NSDecimalNumber).doubleValue
                : 0.0
            
            // Risk evaluation
            let overShareRatio = expectedShare > 0 ? actualShare / expectedShare : 0
            
            var tier: RiskTier = .onTrack
            var reason = NSLocalizedString("risk.normal", comment: "")
            
            if overShareRatio > 1.8 || (isPatrolled && overShareRatio > 1.3) {
                tier = .highRisk
                reason = "Spending \(Int(overShareRatio * 100))% of expected share"
            } else if overShareRatio > 1.2 || (isPatrolled && overShareRatio > 1.0) {
                tier = .caution
                reason = "Slightly above expected pace"
            }
            
            reports.append(RiskGuildReport(
                id: guildID,
                guildTitle: title,
                emblemIcon: icon,
                spentAmount: spent,
                expectedByNow: expectedByNow,
                riskTier: tier,
                reason: reason
            ))
        }
        
        // Sort: high risk first, then caution, then on track
        return reports.sorted { $0.riskTier > $1.riskTier }
    }
}

// MARK: - Streak & XP Engine

extension TreasureDashboardViewModel {
    
    private func calculateStreak(epochID: UUID, from origin: Date) -> Int {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "epochID == %@", epochID as CVarArg),
            NSPredicate(format: "flowKind == %@", "expense"),
            NSPredicate(format: "isBanished == NO")
        ])
        request.sortDescriptors = [NSSortDescriptor(key: "ledgerDate", ascending: false)]
        
        guard let flows = try? viewContext.fetch(request), !flows.isEmpty else { return 0 }
        
        let calendar = Calendar.current
        
        // Collect unique days with expenses
        var loggedDays = Set<DateComponents>()
        for flow in flows {
            let date = flow.value(forKey: "ledgerDate") as! Date
            let components = calendar.dateComponents([.year, .month, .day], from: date)
            loggedDays.insert(components)
        }
        
        // Count consecutive days backwards from today
        var streak = 0
        var checkDate = Date()
        
        for _ in 0..<365 {
            let components = calendar.dateComponents([.year, .month, .day], from: checkDate)
            if loggedDays.contains(components) {
                streak += 1
                checkDate = calendar.date(byAdding: .day, value: -1, to: checkDate) ?? checkDate
            } else {
                break
            }
        }
        
        return streak
    }
    
    private func calculateTotalXP(
        flowCount: Int,
        streakDays: Int,
        isDiagnosticComplete: Bool
    ) -> Int {
        var xp = flowCount * xpPerExpense
        xp += streakDays * xpPerStreak
        if isDiagnosticComplete {
            xp += xpDiagnosticBonus
        }
        return xp
    }
}

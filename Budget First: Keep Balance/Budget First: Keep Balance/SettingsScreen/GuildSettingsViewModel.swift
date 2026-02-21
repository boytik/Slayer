//
//  GuildSettingsViewModel.swift
//  BudgetFirst
//
//  ViewModel for the Guild Hall (Settings) tab — manages player profile,
//  avatar emoji, guardian stats, privacy settings, category management,
//  mandatory bills, data export, and reset functionality.
//  All Core Data access via UUID — no direct relationships.
//

import SwiftUI
import CoreData
import Combine

// MARK: - Player Profile

struct GuardianProfile {
    var playerEmoji: String
    var playerAlias: String
    var guardianRank: GuardianRank
    var totalXP: Int
    var currentStreak: Int
}

// MARK: - Vault Lifetime Stats

struct VaultLifetimeStats {
    let totalEntriesLogged: Int
    let totalEpochs: Int
    let longestStreak: Int
    let totalDaysTracked: Int
    let topGuildName: String?
    let topGuildSpent: Decimal?
    let averageMonthlySpend: Decimal?
    let totalInflationItems: Int
    let totalPriceStamps: Int
}

// MARK: - Managed Guild Row

struct ManagedGuildRow: Identifiable {
    let id: UUID
    var guildTitle: String
    var emblemIcon: String
    var rankOrder: Int16
    var isCloaked: Bool
    var isPinned: Bool
    var isPatrolled: Bool
    var isAncient: Bool         // system — can't delete
    var transactionCount: Int
}

// MARK: - Managed Tithe Row

struct ManagedTitheRow: Identifiable {
    let id: UUID
    var titheTitle: String
    var tithedAmount: Decimal
    var dueDay: Int16
    var guildID: UUID
    var guildTitle: String
    var guildIcon: String
    var isEnforced: Bool
    var isHonored: Bool
}

// MARK: - Guild Draft (для добавления категории)

struct GuildDraft {
    var guildTitle: String = ""
    var selectedIcon: String = "folder.fill"
    
    var isValid: Bool {
        !guildTitle.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    mutating func reset() {
        guildTitle = ""
        selectedIcon = "folder.fill"
    }
    
    static let availableIcons: [String] = [
        "fork.knife", "car.fill", "house.fill", "bolt.fill",
        "repeat.circle.fill", "heart.fill", "gamecontroller.fill",
        "bag.fill", "person.2.fill", "ellipsis.circle.fill",
        "cart.fill", "cup.and.saucer.fill", "fuelpump.fill",
        "tshirt.fill", "book.fill", "lightbulb.fill", "folder.fill"
    ]
}

// MARK: - Tithe Draft

struct TitheDraft {
    var titheID: UUID? = nil    // nil = new
    var titheTitle: String = ""
    var amountText: String = ""
    var dueDay: Int = 1
    var guildID: UUID? = nil
    var isEnforced: Bool = true
    
    var parsedAmount: Decimal? {
        let cleaned = amountText
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard let val = Decimal(string: cleaned), val > 0 else { return nil }
        return val
    }
    
    var isValid: Bool {
        !titheTitle.trimmingCharacters(in: .whitespaces).isEmpty
        && parsedAmount != nil
        && guildID != nil
    }
    
    mutating func reset() {
        titheID = nil
        titheTitle = ""
        amountText = ""
        dueDay = 1
        guildID = nil
        isEnforced = true
    }
}

// MARK: - Export Format

enum ScrollExportFormat: String, CaseIterable, Identifiable {
    case csv  = "csv"
    case json = "json"
    
    var id: String { rawValue }
    
    var displayLabel: String {
        switch self {
        case .csv:  return "CSV"
        case .json: return "JSON"
        }
    }
    
    var fileExtension: String { rawValue }
    
    var mimeType: String {
        switch self {
        case .csv:  return "text/csv"
        case .json: return "application/json"
        }
    }
}

// MARK: - Available Emoji Avatars

struct AvatarEmojiPack {
    static let collection: [[String]] = [
        // Guardians & Warriors
        ["🛡️", "⚔️", "🏰", "👑", "🧙", "🦁"],
        // Finance & Wealth
        ["💰", "💎", "🪙", "📈", "🏦", "💵"],
        // Nature & Elements
        ["🔥", "⚡", "🌊", "🌟", "❄️", "🌙"],
        // Animals
        ["🦅", "🐉", "🦊", "🐺", "🦉", "🐻"],
        // Fun & Creative
        ["🎯", "🚀", "🎮", "🧩", "🎪", "🤖"],
    ]
    
    static var flat: [String] {
        collection.flatMap { $0 }
    }
}

// MARK: - Guild Settings ViewModel

final class GuildSettingsViewModel: ObservableObject {
    
    // MARK: - Published State
    
    @Published var profile = GuardianProfile(
        playerEmoji: "🛡️",
        playerAlias: "Guardian",
        guardianRank: .apprentice,
        totalXP: 0,
        currentStreak: 0
    )
    
    @Published var lifetimeStats = VaultLifetimeStats(
        totalEntriesLogged: 0, totalEpochs: 0, longestStreak: 0,
        totalDaysTracked: 0, topGuildName: nil, topGuildSpent: nil,
        averageMonthlySpend: nil, totalInflationItems: 0, totalPriceStamps: 0
    )
    
    @Published var managedGuilds: [ManagedGuildRow] = []
    @Published var managedTithes: [ManagedTitheRow] = []
    @Published var availableGuilds: [GuildQuickPick] = []
    
    // Privacy
    @Published var hideTreasures: Bool = false
    @Published var shieldInSwitcher: Bool = false
    
    // Sheets
    @Published var isAvatarPickerOpen = false
    @Published var isAliasEditorOpen = false
    @Published var isStatsSheetOpen = false
    @Published var isGuildManagerOpen = false
    @Published var isAddGuildSheetOpen = false
    @Published var isTitheManagerOpen = false
    @Published var isTitheEditorOpen = false
    @Published var isExportSheetOpen = false
    @Published var isResetConfirmOpen = false
    @Published var isShareSheetOpen = false
    @Published var guildToDelete: UUID? = nil
    
    // Drafts
    @Published var guildDraft = GuildDraft()
    @Published var titheDraft = TitheDraft()
    @Published var aliasText: String = ""
    
    // Export
    @Published var exportFormat: ScrollExportFormat = .csv
    @Published var exportedFileURL: URL? = nil
    
    // Toast
    @Published var toastMessage: String? = nil
    
    // MARK: - Private
    
    private var viewContext: NSManagedObjectContext
    
    // MARK: - Init
    
    init(context: NSManagedObjectContext) {
        self.viewContext = context
    }
    
    // MARK: - Load All Settings Data
    
    func summonGuildHall() {
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let profile = self.loadProfile()
            let stats = self.computeLifetimeStats()
            let guilds = self.loadManagedGuilds()
            let tithes = self.loadManagedTithes()
            let quickGuilds = self.loadQuickGuilds()
            let (hide, shield) = self.loadPrivacySettings()
            
            DispatchQueue.main.async {
                self.profile = profile
                self.lifetimeStats = stats
                self.managedGuilds = guilds
                self.managedTithes = tithes
                self.availableGuilds = quickGuilds
                self.hideTreasures = hide
                self.shieldInSwitcher = shield
                self.aliasText = profile.playerAlias
            }
        }
    }
    
    // MARK: - Avatar
    
    func selectAvatar(_ emoji: String) {
        profile.playerEmoji = emoji
        persistRulebookField("playerEmoji", value: emoji)
    }
    
    // MARK: - Alias
    
    func sealAlias() {
        let trimmed = aliasText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        profile.playerAlias = trimmed
        persistRulebookField("playerAlias", value: trimmed)
        isAliasEditorOpen = false
    }
    
    // MARK: - Privacy Toggles
    
    func toggleHideTreasures() {
        hideTreasures.toggle()
        persistRulebookField("hideTreasures", value: hideTreasures)
    }
    
    func toggleShieldSwitcher() {
        shieldInSwitcher.toggle()
        persistRulebookField("shieldInSwitcher", value: shieldInSwitcher)
    }
    
    // MARK: - Guild Management
    
    func toggleGuildCloaked(_ guildID: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self,
                  let guild = self.fetchGuild(id: guildID) else { return }
            
            let current = guild.value(forKey: "isCloaked") as? Bool ?? false
            guild.setValue(!current, forKey: "isCloaked")
            guild.setValue(Date(),   forKey: "revisedAt")
            try? self.viewContext.save()
            
            DispatchQueue.main.async { self.summonGuildHall() }
        }
    }
    
    func toggleGuildPinned(_ guildID: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self,
                  let guild = self.fetchGuild(id: guildID) else { return }
            
            let current = guild.value(forKey: "isPinned") as? Bool ?? false
            guild.setValue(!current, forKey: "isPinned")
            guild.setValue(Date(),   forKey: "revisedAt")
            try? self.viewContext.save()
            
            DispatchQueue.main.async { self.summonGuildHall() }
        }
    }
    
    func toggleGuildPatrolled(_ guildID: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self,
                  let guild = self.fetchGuild(id: guildID) else { return }
            
            let current = guild.value(forKey: "isPatrolled") as? Bool ?? false
            guild.setValue(!current,  forKey: "isPatrolled")
            guild.setValue(Date(),    forKey: "revisedAt")
            try? self.viewContext.save()
            
            DispatchQueue.main.async { self.summonGuildHall() }
        }
    }
    
    func renameGuild(_ guildID: UUID, newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        viewContext.perform { [weak self] in
            guard let self = self,
                  let guild = self.fetchGuild(id: guildID) else { return }
            
            guild.setValue(trimmed, forKey: "guildTitle")
            guild.setValue(Date(),  forKey: "revisedAt")
            try? self.viewContext.save()
            
            DispatchQueue.main.async { self.summonGuildHall() }
        }
    }
    
    func beginNewGuild() {
        guildDraft.reset()
        isAddGuildSheetOpen = true
    }
    
    func requestDeleteGuild(_ guildID: UUID) {
        guildToDelete = guildID
    }
    
    func confirmDeleteGuild() {
        guard let id = guildToDelete else { return }
        guildToDelete = nil
        banishGuild(id: id)
    }
    
    func sealGuild() {
        guard guildDraft.isValid else { return }
        
        let title = guildDraft.guildTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let icon = guildDraft.selectedIcon
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
            request.sortDescriptors = [NSSortDescriptor(key: "rankOrder", ascending: false)]
            request.fetchLimit = 1
            let maxOrder = (try? self.viewContext.fetch(request).first)
                .flatMap { $0.value(forKey: "rankOrder") as? Int16 }
                .map { $0 + 1 } ?? 0
            
            let guild = NSEntityDescription.insertNewObject(
                forEntityName: "SpendingGuild",
                into: self.viewContext
            )
            let now = Date()
            guild.setValue(UUID(),           forKey: "guildID")
            guild.setValue(title,            forKey: "guildTitle")
            guild.setValue(icon,             forKey: "emblemIcon")
            guild.setValue(maxOrder,         forKey: "rankOrder")
            guild.setValue(false,            forKey: "isCloaked")
            guild.setValue(false,            forKey: "isPinned")
            guild.setValue(false,            forKey: "isPatrolled")
            guild.setValue(0.05,             forKey: "expectedTribute")
            guild.setValue(false,            forKey: "isAncient")
            guild.setValue(now,              forKey: "mintedAt")
            guild.setValue(now,              forKey: "revisedAt")
            
            do {
                try self.viewContext.save()
                DispatchQueue.main.async {
                    self.guildDraft.reset()
                    self.isAddGuildSheetOpen = false
                    self.summonGuildHall()
                }
            } catch {
                ErrorReporter.shared.report(error, context: "sealGuild")
            }
        }
    }
    
    // MARK: - Tithe Management
    
    func beginNewTithe() {
        titheDraft.reset()
        isTitheEditorOpen = true
    }
    
    func beginEditTithe(_ tithe: ManagedTitheRow) {
        titheDraft = TitheDraft(
            titheID: tithe.id,
            titheTitle: tithe.titheTitle,
            amountText: "\(tithe.tithedAmount)",
            dueDay: Int(tithe.dueDay),
            guildID: tithe.guildID,
            isEnforced: tithe.isEnforced
        )
        isTitheEditorOpen = true
    }
    
    func sealTithe() {
        guard titheDraft.isValid,
              let amount = titheDraft.parsedAmount,
              let guildID = titheDraft.guildID else { return }
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let now = Date()
            
            // Fetch active epoch
            guard let epoch = self.fetchReigningEpoch() else { return }
            let epochID = epoch.value(forKey: "epochID") as! UUID
            
            let tithe: NSManagedObject
            
            if let existingID = self.titheDraft.titheID {
                // Edit existing
                let request = NSFetchRequest<NSManagedObject>(entityName: "RecurringTithe")
                request.predicate = NSPredicate(format: "titheID == %@", existingID as CVarArg)
                request.fetchLimit = 1
                guard let existing = try? self.viewContext.fetch(request).first else { return }
                tithe = existing
            } else {
                // Create new
                tithe = NSEntityDescription.insertNewObject(
                    forEntityName: "RecurringTithe",
                    into: self.viewContext
                )
                tithe.setValue(UUID(),    forKey: "titheID")
                tithe.setValue(epochID,   forKey: "epochID")
                tithe.setValue(false,     forKey: "isHonored")
                tithe.setValue(now,       forKey: "mintedAt")
            }
            
            tithe.setValue(self.titheDraft.titheTitle.trimmed, forKey: "titheTitle")
            tithe.setValue(amount as NSDecimalNumber,          forKey: "tithedAmount")
            tithe.setValue(Int16(self.titheDraft.dueDay),      forKey: "dueDay")
            tithe.setValue(guildID,                            forKey: "guildID")
            tithe.setValue(self.titheDraft.isEnforced,         forKey: "isEnforced")
            tithe.setValue(now,                                forKey: "revisedAt")
            
            try? self.viewContext.save()
            
            DispatchQueue.main.async {
                self.titheDraft.reset()
                self.isTitheEditorOpen = false
                self.summonGuildHall()
            }
        }
    }
    
    func banishTithe(id: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let request = NSFetchRequest<NSManagedObject>(entityName: "RecurringTithe")
            request.predicate = NSPredicate(format: "titheID == %@", id as CVarArg)
            request.fetchLimit = 1
            
            if let tithe = try? self.viewContext.fetch(request).first {
                self.viewContext.delete(tithe)
                try? self.viewContext.save()
            }
            
            DispatchQueue.main.async { self.summonGuildHall() }
        }
    }
    
    func banishGuild(id: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self,
                  let guild = self.fetchGuild(id: id) else { return }
            
            let isAncient = guild.value(forKey: "isAncient") as? Bool ?? true
            guard !isAncient else { return }
            
            self.viewContext.delete(guild)
            try? self.viewContext.save()
            
            DispatchQueue.main.async { self.summonGuildHall() }
        }
    }
    
    // MARK: - Export
    
    func generateExport() {
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            guard let epoch = self.fetchReigningEpoch() else { return }
            let epochID = epoch.value(forKey: "epochID") as! UUID
            
            let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
            request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                NSPredicate(format: "epochID == %@", epochID as CVarArg),
                NSPredicate(format: "isBanished == NO")
            ])
            request.sortDescriptors = [NSSortDescriptor(key: "ledgerDate", ascending: true)]
            
            guard let flows = try? self.viewContext.fetch(request) else { return }
            
            // Build guild lookup
            let guildLookup = self.buildGuildLookup()
            
            let fileURL: URL?
            
            switch self.exportFormat {
            case .csv:
                fileURL = self.exportCSV(flows: flows, guildLookup: guildLookup)
            case .json:
                fileURL = self.exportJSON(flows: flows, guildLookup: guildLookup)
            }
            
            DispatchQueue.main.async {
                self.exportedFileURL = fileURL
                if fileURL != nil {
                    self.isShareSheetOpen = true
                }
            }
        }
    }
    
    // MARK: - Reset All Data
    
    func obliterateVault() {
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let entities = [
                "CoinFlow", "RecurringTithe", "DailyTally",
                "VaultChronicle", "TreasureEpoch", "SpendingGuild",
                "GuildRulebook", "MarketCommodity", "PriceStamp"
            ]
            
            for entityName in entities {
                let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
                if let objects = try? self.viewContext.fetch(request) {
                    objects.forEach { self.viewContext.delete($0) }
                }
            }
            
            try? self.viewContext.save()
            
            DispatchQueue.main.async {
                // Reset onboarding flag
                UserDefaults.standard.set(false, forKey: "hasCompletedOnboarding")
                self.isResetConfirmOpen = false
                self.toastMessage = "Vault obliterated. Restart the app."
            }
        }
    }
    
    // MARK: - Share Progress Text
    
    func generateShareText() -> String {
        var lines: [String] = []
        lines.append("🏰 Budget First: Keep Balance")
        lines.append("Guardian: \(profile.playerEmoji) \(profile.playerAlias)")
        lines.append("Rank: \(profile.guardianRank.displayTitle)")
        lines.append("XP: \(profile.totalXP)")
        lines.append("Streak: \(profile.currentStreak) days 🔥")
        lines.append("Entries logged: \(lifetimeStats.totalEntriesLogged)")
        if let topGuild = lifetimeStats.topGuildName {
            lines.append("Top spending guild: \(topGuild)")
        }
        lines.append("\nTrack your finances — keep balance!")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Core Data Loaders

extension GuildSettingsViewModel {
    
    private func loadProfile() -> GuardianProfile {
        let rulebook = fetchRulebook()
        let emoji = rulebook?.value(forKey: "playerEmoji") as? String ?? "🛡️"
        let alias = rulebook?.value(forKey: "playerAlias") as? String ?? "Guardian"
        
        // Calculate XP
        let flowCount = countAllFlows()
        let streak = calculateCurrentStreak()
        let hasDiagnostic = checkDiagnosticComplete()
        let xp = flowCount * 10 + streak * 25 + (hasDiagnostic ? 50 : 0)
        let rank = GuardianRank.rank(forXP: xp)
        
        return GuardianProfile(
            playerEmoji: emoji,
            playerAlias: alias,
            guardianRank: rank,
            totalXP: xp,
            currentStreak: streak
        )
    }
    
    private func computeLifetimeStats() -> VaultLifetimeStats {
        let totalFlows = countAllFlows()
        let totalEpochs = countEntity("TreasureEpoch")
        let streak = calculateLongestStreak()
        let daysTracked = calculateDaysTracked()
        let (topName, topSpent) = findTopGuild()
        let avgMonthly = calculateAverageMonthly()
        let inflationItems = countEntity("MarketCommodity")
        let priceStamps = countEntity("PriceStamp")
        
        return VaultLifetimeStats(
            totalEntriesLogged: totalFlows,
            totalEpochs: totalEpochs,
            longestStreak: streak,
            totalDaysTracked: daysTracked,
            topGuildName: topName,
            topGuildSpent: topSpent,
            averageMonthlySpend: avgMonthly,
            totalInflationItems: inflationItems,
            totalPriceStamps: priceStamps
        )
    }
    
    private func loadManagedGuilds() -> [ManagedGuildRow] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        request.sortDescriptors = [NSSortDescriptor(key: "rankOrder", ascending: true)]
        guard let results = try? viewContext.fetch(request) else { return [] }
        
        return results.map { guild in
            let guildID = guild.value(forKey: "guildID") as! UUID
            let txCount = countFlowsForGuild(guildID)
            
            return ManagedGuildRow(
                id: guildID,
                guildTitle: guild.value(forKey: "guildTitle") as! String,
                emblemIcon: guild.value(forKey: "emblemIcon") as! String,
                rankOrder: guild.value(forKey: "rankOrder") as! Int16,
                isCloaked: guild.value(forKey: "isCloaked") as! Bool,
                isPinned: guild.value(forKey: "isPinned") as! Bool,
                isPatrolled: guild.value(forKey: "isPatrolled") as! Bool,
                isAncient: guild.value(forKey: "isAncient") as! Bool,
                transactionCount: txCount
            )
        }
    }
    
    private func loadManagedTithes() -> [ManagedTitheRow] {
        guard let epoch = fetchReigningEpoch() else { return [] }
        let epochID = epoch.value(forKey: "epochID") as! UUID
        
        let request = NSFetchRequest<NSManagedObject>(entityName: "RecurringTithe")
        request.predicate = NSPredicate(format: "epochID == %@", epochID as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "dueDay", ascending: true)]
        guard let results = try? viewContext.fetch(request) else { return [] }
        
        let guildLookup = buildGuildLookup()
        
        return results.map { tithe in
            let guildID = tithe.value(forKey: "guildID") as! UUID
            let guildInfo = guildLookup[guildID]
            
            return ManagedTitheRow(
                id: tithe.value(forKey: "titheID") as! UUID,
                titheTitle: tithe.value(forKey: "titheTitle") as! String,
                tithedAmount: (tithe.value(forKey: "tithedAmount") as! NSDecimalNumber).decimalValue,
                dueDay: tithe.value(forKey: "dueDay") as! Int16,
                guildID: guildID,
                guildTitle: guildInfo?.0 ?? "Other",
                guildIcon: guildInfo?.1 ?? "ellipsis.circle.fill",
                isEnforced: tithe.value(forKey: "isEnforced") as! Bool,
                isHonored: tithe.value(forKey: "isHonored") as! Bool
            )
        }
    }
    
    private func loadQuickGuilds() -> [GuildQuickPick] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        request.sortDescriptors = [NSSortDescriptor(key: "rankOrder", ascending: true)]
        guard let results = try? viewContext.fetch(request) else { return [] }
        
        return results.map {
            GuildQuickPick(
                id: $0.value(forKey: "guildID") as! UUID,
                title: $0.value(forKey: "guildTitle") as! String,
                icon: $0.value(forKey: "emblemIcon") as! String,
                isPinned: $0.value(forKey: "isPinned") as! Bool,
                isPatrolled: $0.value(forKey: "isPatrolled") as! Bool
            )
        }
    }
    
    private func loadPrivacySettings() -> (Bool, Bool) {
        guard let rulebook = fetchRulebook() else { return (false, false) }
        let hide = rulebook.value(forKey: "hideTreasures") as? Bool ?? false
        let shield = rulebook.value(forKey: "shieldInSwitcher") as? Bool ?? false
        return (hide, shield)
    }
}

// MARK: - Core Data Fetch Helpers

extension GuildSettingsViewModel {
    
    private func fetchRulebook() -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "GuildRulebook")
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }
    
    private func fetchReigningEpoch() -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TreasureEpoch")
        request.predicate = NSPredicate(format: "isReigning == YES")
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }
    
    private func fetchGuild(id: UUID) -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        request.predicate = NSPredicate(format: "guildID == %@", id as CVarArg)
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }
    
    private func buildGuildLookup() -> [UUID: (String, String)] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        guard let guilds = try? viewContext.fetch(request) else { return [:] }
        var lookup: [UUID: (String, String)] = [:]
        for g in guilds {
            let id = g.value(forKey: "guildID") as! UUID
            lookup[id] = (
                g.value(forKey: "guildTitle") as! String,
                g.value(forKey: "emblemIcon") as! String
            )
        }
        return lookup
    }
    
    private func countEntity(_ name: String) -> Int {
        let request = NSFetchRequest<NSManagedObject>(entityName: name)
        return (try? viewContext.count(for: request)) ?? 0
    }
    
    private func countAllFlows() -> Int {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSPredicate(format: "isBanished == NO")
        return (try? viewContext.count(for: request)) ?? 0
    }
    
    private func countFlowsForGuild(_ guildID: UUID) -> Int {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "guildID == %@", guildID as CVarArg),
            NSPredicate(format: "isBanished == NO")
        ])
        return (try? viewContext.count(for: request)) ?? 0
    }
    
    private func persistRulebookField(_ key: String, value: Any) {
        viewContext.perform { [weak self] in
            guard let self = self,
                  let rulebook = self.fetchRulebook() else { return }
            rulebook.setValue(value,  forKey: key)
            rulebook.setValue(Date(), forKey: "revisedAt")
            try? self.viewContext.save()
        }
    }
}

// MARK: - Stats Calculations

extension GuildSettingsViewModel {
    
    private func calculateCurrentStreak() -> Int {
        guard let epoch = fetchReigningEpoch() else { return 0 }
        let epochID = epoch.value(forKey: "epochID") as! UUID
        
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "epochID == %@", epochID as CVarArg),
            NSPredicate(format: "isBanished == NO")
        ])
        request.sortDescriptors = [NSSortDescriptor(key: "ledgerDate", ascending: false)]
        guard let flows = try? viewContext.fetch(request), !flows.isEmpty else { return 0 }
        
        let calendar = Calendar.current
        var days = Set<DateComponents>()
        for f in flows {
            let d = f.value(forKey: "ledgerDate") as! Date
            days.insert(calendar.dateComponents([.year, .month, .day], from: d))
        }
        
        var streak = 0
        var check = Date()
        for _ in 0..<365 {
            if days.contains(calendar.dateComponents([.year, .month, .day], from: check)) {
                streak += 1
                check = calendar.date(byAdding: .day, value: -1, to: check)!
            } else { break }
        }
        return streak
    }
    
    private func calculateLongestStreak() -> Int {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSPredicate(format: "isBanished == NO")
        request.sortDescriptors = [NSSortDescriptor(key: "ledgerDate", ascending: true)]
        guard let flows = try? viewContext.fetch(request), !flows.isEmpty else { return 0 }
        
        let calendar = Calendar.current
        var days: [DateComponents] = []
        var seen = Set<String>()
        
        for f in flows {
            let d = f.value(forKey: "ledgerDate") as! Date
            let comp = calendar.dateComponents([.year, .month, .day], from: d)
            let key = "\(comp.year!)-\(comp.month!)-\(comp.day!)"
            if !seen.contains(key) {
                seen.insert(key)
                days.append(comp)
            }
        }
        
        guard days.count > 0 else { return 0 }
        
        var longest = 1
        var current = 1
        for i in 1..<days.count {
            let prev = calendar.date(from: days[i-1])!
            let curr = calendar.date(from: days[i])!
            let diff = calendar.dateComponents([.day], from: prev, to: curr).day ?? 0
            if diff == 1 {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }
        return longest
    }
    
    private func calculateDaysTracked() -> Int {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSPredicate(format: "isBanished == NO")
        guard let flows = try? viewContext.fetch(request) else { return 0 }
        
        let calendar = Calendar.current
        var uniqueDays = Set<String>()
        for f in flows {
            let d = f.value(forKey: "ledgerDate") as! Date
            let comp = calendar.dateComponents([.year, .month, .day], from: d)
            uniqueDays.insert("\(comp.year!)-\(comp.month!)-\(comp.day!)")
        }
        return uniqueDays.count
    }
    
    private func checkDiagnosticComplete() -> Bool {
        guard let epoch = fetchReigningEpoch() else { return false }
        let origin = epoch.value(forKey: "originDate") as! Date
        let daysSince = Calendar.current.dateComponents([.day], from: origin, to: Date()).day ?? 0
        return daysSince >= 7
    }
    
    private func findTopGuild() -> (String?, Decimal?) {
        let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "flowKind == %@", "expense"),
            NSPredicate(format: "isBanished == NO")
        ])
        guard let flows = try? viewContext.fetch(request), !flows.isEmpty else {
            return (nil, nil)
        }
        
        var spending: [UUID: Decimal] = [:]
        for f in flows {
            guard let gid = f.value(forKey: "guildID") as? UUID else { continue }
            let amount = (f.value(forKey: "treasure") as! NSDecimalNumber).decimalValue
            spending[gid, default: .zero] += amount
        }
        
        guard let topEntry = spending.max(by: { $0.value < $1.value }) else {
            return (nil, nil)
        }
        
        let guildLookup = buildGuildLookup()
        return (guildLookup[topEntry.key]?.0, topEntry.value)
    }
    
    private func calculateAverageMonthly() -> Decimal? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TreasureEpoch")
        request.sortDescriptors = [NSSortDescriptor(key: "originDate", ascending: true)]
        guard let epochs = try? viewContext.fetch(request), !epochs.isEmpty else { return nil }
        
        var totalSpent: Decimal = .zero
        for epoch in epochs {
            let eid = epoch.value(forKey: "epochID") as! UUID
            let flowReq = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
            flowReq.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                NSPredicate(format: "epochID == %@", eid as CVarArg),
                NSPredicate(format: "flowKind == %@", "expense"),
                NSPredicate(format: "isBanished == NO")
            ])
            if let flows = try? viewContext.fetch(flowReq) {
                totalSpent += flows.reduce(Decimal.zero) {
                    $0 + ($1.value(forKey: "treasure") as! NSDecimalNumber).decimalValue
                }
            }
        }
        
        guard epochs.count > 0 else { return nil }
        return totalSpent / Decimal(epochs.count)
    }
}

// MARK: - Export Engine

extension GuildSettingsViewModel {
    
    private func exportCSV(flows: [NSManagedObject], guildLookup: [UUID: (String, String)]) -> URL? {
        var csv = "Date,Type,Amount,Category,Note,Payment\n"
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm"
        
        for flow in flows {
            let date = dateFormatter.string(from: flow.value(forKey: "ledgerDate") as! Date)
            let kind = flow.value(forKey: "flowKind") as! String
            let amount = (flow.value(forKey: "treasure") as! NSDecimalNumber).stringValue
            let guildID = flow.value(forKey: "guildID") as? UUID
            let guild = guildID.flatMap { guildLookup[$0]?.0 } ?? ""
            let note = (flow.value(forKey: "scrollMemo") as? String ?? "").replacingOccurrences(of: ",", with: ";")
            let channel = flow.value(forKey: "paymentChannel") as? String ?? ""
            
            csv += "\(date),\(kind),\(amount),\(guild),\(note),\(channel)\n"
        }
        
        return writeExportFile(content: csv, extension: "csv")
    }
    
    private func exportJSON(flows: [NSManagedObject], guildLookup: [UUID: (String, String)]) -> URL? {
        let dateFormatter = ISO8601DateFormatter()
        
        let entries: [[String: Any]] = flows.map { flow in
            [
                "date": dateFormatter.string(from: flow.value(forKey: "ledgerDate") as! Date),
                "type": flow.value(forKey: "flowKind") as! String,
                "amount": (flow.value(forKey: "treasure") as! NSDecimalNumber).doubleValue,
                "category": (flow.value(forKey: "guildID") as? UUID).flatMap { guildLookup[$0]?.0 } ?? "",
                "note": flow.value(forKey: "scrollMemo") as? String ?? "",
                "payment": flow.value(forKey: "paymentChannel") as? String ?? ""
            ]
        }
        
        guard let data = try? JSONSerialization.data(withJSONObject: entries, options: .prettyPrinted) else {
            return nil
        }
        
        return writeExportFile(data: data, extension: "json")
    }
    
    private func writeExportFile(content: String, extension ext: String) -> URL? {
        guard let data = content.data(using: .utf8) else { return nil }
        return writeExportFile(data: data, extension: ext)
    }
    
    private func writeExportFile(data: Data, extension ext: String) -> URL? {
        let fileName = "BudgetFirst_Export_\(dateStamp()).\(ext)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: url)
            return url
        } catch {
            #if DEBUG
            print("⚠️ Export write failed: \(error)")
            #endif
            return nil
        }
    }
    
    private func dateStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmm"
        return formatter.string(from: Date())
    }
}

// MARK: - String Helper

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

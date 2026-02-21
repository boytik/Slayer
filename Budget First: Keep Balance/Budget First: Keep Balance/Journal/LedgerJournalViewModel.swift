//
//  LedgerJournalViewModel.swift
//  BudgetFirst
//
//  ViewModel for the Ledger (Journal) tab — manages transaction list,
//  search, filtering, editing, deletion with undo, and daily grouping.
//  All Core Data access via UUID — no direct relationships.
//

import SwiftUI
import CoreData
import Combine

// MARK: - Ledger Day Section

struct LedgerDaySection: Identifiable {
    let id: String              // "yyyy-MM-dd"
    let sectionDate: Date
    let displayTitle: String    // "Today", "Yesterday", "Mon, Jun 15"
    let dayTotal: Decimal
    let entries: [LedgerEntry]
}

// MARK: - Ledger Entry

struct LedgerEntry: Identifiable {
    let id: UUID                // flowID
    let epochID: UUID
    let flowKind: String        // "expense" / "income" / "tithe"
    let treasure: Decimal
    let ledgerDate: Date
    let guildID: UUID?
    let guildTitle: String
    let guildIcon: String
    let scrollMemo: String?
    let paymentChannel: String?
    let originSource: String
    
    var isExpense: Bool { flowKind == "expense" || flowKind == "tithe" }
    
    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: ledgerDate)
    }
}

// MARK: - Filter Configuration

struct LedgerFilterConfig: Equatable {
    var selectedFlowKinds: Set<String> = ["expense", "income", "tithe"]
    var selectedGuildIDs: Set<UUID> = []     // empty = all
    var selectedChannels: Set<String> = []   // empty = all
    var dateRangeStart: Date? = nil
    var dateRangeEnd: Date? = nil
    
    var isDefault: Bool {
        selectedFlowKinds.count == 3
        && selectedGuildIDs.isEmpty
        && selectedChannels.isEmpty
        && dateRangeStart == nil
        && dateRangeEnd == nil
    }
    
    mutating func resetToDefaults() {
        selectedFlowKinds = ["expense", "income", "tithe"]
        selectedGuildIDs = []
        selectedChannels = []
        dateRangeStart = nil
        dateRangeEnd = nil
    }
}

// MARK: - Edit Draft

struct LedgerEditDraft {
    var flowID: UUID
    var amountText: String
    var guildID: UUID?
    var scrollMemo: String
    var ledgerDate: Date
    var flowKind: String
    
    var parsedAmount: Decimal? {
        let cleaned = amountText
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard let val = Decimal(string: cleaned), val > 0 else { return nil }
        return val
    }
    
    var isValid: Bool {
        parsedAmount != nil
    }
}

// MARK: - Undo Record

private struct BanishedFlowRecord {
    let flowID: UUID
    let banishedAt: Date
}

// MARK: - Ledger Journal ViewModel

final class LedgerJournalViewModel: ObservableObject {
    
    // MARK: - Published State
    
    @Published var daySections: [LedgerDaySection] = []
    @Published var isLoading = false
    @Published var searchScroll: String = ""
    @Published var filterConfig = LedgerFilterConfig()
    @Published var isFilterSheetOpen = false
    @Published var activeFilterCount: Int = 0
    
    // Edit
    @Published var isEditSheetOpen = false
    @Published var editDraft: LedgerEditDraft? = nil
    
    // Delete / Undo
    @Published var showUndoBanner = false
    @Published var undoCountdown: Int = 5
    
    // Guild list for filter / edit sheets
    @Published var availableGuilds: [GuildQuickPick] = []
    
    // MARK: - Private
    
    private var viewContext: NSManagedObjectContext
    private var cancellables = Set<AnyCancellable>()
    private var undoBanishStack: [BanishedFlowRecord] = []
    private var undoTimer: Timer? = nil
    
    // Guild cache: guildID → (title, icon)
    private var guildLookup: [UUID: (String, String)] = [:]
    
    // MARK: - Init
    
    init(context: NSManagedObjectContext) {
        self.viewContext = context
        setupSearchDebounce()
    }
    
    // MARK: - Search Debounce
    
    private func setupSearchDebounce() {
        $searchScroll
            .debounce(for: .milliseconds(350), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.summonLedger()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Load Ledger
    
    func summonLedger() {
        isLoading = true
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            // 1) Fetch guild lookup table
            self.refreshGuildLookup()
            
            // 2) Fetch active epoch
            guard let epoch = self.fetchReigningEpoch() else {
                DispatchQueue.main.async {
                    self.daySections = []
                    self.isLoading = false
                }
                return
            }
            
            let epochID = epoch.value(forKey: "epochID") as! UUID
            
            // 3) Build predicate
            var predicates: [NSPredicate] = [
                NSPredicate(format: "epochID == %@", epochID as CVarArg),
                NSPredicate(format: "isBanished == NO")
            ]
            
            // Flow kind filter
            if self.filterConfig.selectedFlowKinds.count < 3 {
                let kinds = Array(self.filterConfig.selectedFlowKinds)
                predicates.append(
                    NSPredicate(format: "flowKind IN %@", argumentArray: [kinds])
                )
            }
            
            // Guild filter
            if !self.filterConfig.selectedGuildIDs.isEmpty {
                let guildIDs = Array(self.filterConfig.selectedGuildIDs)
                predicates.append(
                    NSPredicate(format: "guildID IN %@", argumentArray: [guildIDs])
                )
            }
            
            // Payment channel filter
            if !self.filterConfig.selectedChannels.isEmpty {
                let channels = Array(self.filterConfig.selectedChannels)
                predicates.append(
                    NSPredicate(format: "paymentChannel IN %@", argumentArray: [channels])
                )
            }
            
            // Date range filter
            if let start = self.filterConfig.dateRangeStart {
                predicates.append(NSPredicate(format: "ledgerDate >= %@", start as NSDate))
            }
            if let end = self.filterConfig.dateRangeEnd {
                predicates.append(NSPredicate(format: "ledgerDate <= %@", end as NSDate))
            }
            
            // Search text
            let searchText = self.searchScroll.trimmingCharacters(in: .whitespacesAndNewlines)
            if !searchText.isEmpty {
                predicates.append(
                    NSCompoundPredicate(orPredicateWithSubpredicates: [
                        NSPredicate(format: "scrollMemo CONTAINS[cd] %@", searchText),
                    ])
                )
            }
            
            // 4) Execute fetch
            let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
            request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
            request.sortDescriptors = [NSSortDescriptor(key: "ledgerDate", ascending: false)]
            
            let results = (try? self.viewContext.fetch(request)) ?? []
            
            // 5) Convert & group by day
            let entries = results.map { self.mapToLedgerEntry($0) }
            let sections = self.groupByDay(entries)
            
            // 6) Count active filters
            let filterCount = self.countActiveFilters()
            
            // 7) Build guild list for filter sheet
            let guilds = self.buildGuildList()
            
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.25)) {
                    self.daySections = sections
                    self.activeFilterCount = filterCount
                    self.availableGuilds = guilds
                    self.isLoading = false
                }
            }
        }
    }
    
    // MARK: - Apply Filters
    
    func applyFilters(from config: LedgerFilterConfig) {
        filterConfig = config
    }
    
    // MARK: - Begin Edit
    
    func beginEdit(entry: LedgerEntry) {
        editDraft = LedgerEditDraft(
            flowID: entry.id,
            amountText: "\(entry.treasure)",
            guildID: entry.guildID,
            scrollMemo: entry.scrollMemo ?? "",
            ledgerDate: entry.ledgerDate,
            flowKind: entry.flowKind
        )
        isEditSheetOpen = true
    }
    
    // MARK: - Seal Edit (Save)
    
    func sealEdit() {
        guard let draft = editDraft,
              let newAmount = draft.parsedAmount else { return }
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            do {
                let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
                request.predicate = NSPredicate(format: "flowID == %@", draft.flowID as CVarArg)
                request.fetchLimit = 1
                
                guard let flow = try self.viewContext.fetch(request).first else { return }
                
                flow.setValue(newAmount as NSDecimalNumber,  forKey: "treasure")
                flow.setValue(draft.guildID,                 forKey: "guildID")
                flow.setValue(draft.scrollMemo.isEmpty ? nil : draft.scrollMemo,
                                                            forKey: "scrollMemo")
                flow.setValue(draft.ledgerDate,              forKey: "ledgerDate")
                flow.setValue(Date(),                        forKey: "revisedAt")
                
                try self.viewContext.save()
                
                DispatchQueue.main.async {
                    VaultHaptics.success()
                    self.editDraft = nil
                    self.isEditSheetOpen = false
                    self.summonLedger()
                }
            } catch {
                ErrorReporter.shared.report(error, context: "sealEdit")
            }
        }
    }
    
    // MARK: - Soft Delete (Banish)
    
    func banishEntry(flowID: UUID) {
        VaultHaptics.warning()
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
            request.predicate = NSPredicate(format: "flowID == %@", flowID as CVarArg)
            request.fetchLimit = 1
            
            do {
                guard let flow = try self.viewContext.fetch(request).first else { return }
                
                let now = Date()
                flow.setValue(true, forKey: "isBanished")
                flow.setValue(now,  forKey: "banishedAt")
                flow.setValue(now,  forKey: "revisedAt")
                
                try self.viewContext.save()
                
                DispatchQueue.main.async {
                    self.undoBanishStack.append(BanishedFlowRecord(flowID: flowID, banishedAt: now))
                    self.startUndoCountdown()
                    self.summonLedger()
                }
            } catch {
                ErrorReporter.shared.report(error, context: "banishEntry")
            }
        }
    }
    
    // MARK: - Undo Banish
    
    func undoLastBanish() {
        guard let lastBanished = undoBanishStack.popLast() else { return }
        
        cancelUndoTimer()
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            do {
                let request = NSFetchRequest<NSManagedObject>(entityName: "CoinFlow")
                request.predicate = NSPredicate(format: "flowID == %@", lastBanished.flowID as CVarArg)
                request.fetchLimit = 1
                
                guard let flow = try self.viewContext.fetch(request).first else { return }
                
                flow.setValue(false,  forKey: "isBanished")
                flow.setValue(nil,    forKey: "banishedAt")
                flow.setValue(Date(), forKey: "revisedAt")
                
                try self.viewContext.save()
                
                DispatchQueue.main.async {
                    VaultHaptics.success()
                    self.showUndoBanner = false
                    self.summonLedger()
                }
            } catch {
                ErrorReporter.shared.report(error, context: "undoLastBanish")
            }
        }
    }
    
    // MARK: - Undo Timer
    
    private func startUndoCountdown() {
        cancelUndoTimer()
        undoCountdown = 5
        showUndoBanner = true
        
        undoTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            DispatchQueue.main.async {
                self.undoCountdown -= 1
                if self.undoCountdown <= 0 {
                    self.cancelUndoTimer()
                    withAnimation {
                        self.showUndoBanner = false
                    }
                    // Permanently clear undo stack for expired items
                    self.undoBanishStack.removeAll()
                }
            }
        }
    }
    
    private func cancelUndoTimer() {
        undoTimer?.invalidate()
        undoTimer = nil
    }
    
    // MARK: - Format Helpers
    
    func formatTreasure(_ value: Decimal, signed: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = fetchCurrencyRune()
        formatter.maximumFractionDigits = 2
        let result = formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
        return signed ? (value >= 0 ? "+\(result)" : result) : result
    }
    
    func formatDayHeader(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEE, MMM d"
            return formatter.string(from: date)
        }
    }
}

// MARK: - Core Data Helpers

extension LedgerJournalViewModel {
    
    private func fetchReigningEpoch() -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TreasureEpoch")
        request.predicate = NSPredicate(format: "isReigning == YES")
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }
    
    private func refreshGuildLookup() {
        let request = NSFetchRequest<NSManagedObject>(entityName: "SpendingGuild")
        guard let guilds = try? viewContext.fetch(request) else { return }
        
        var lookup: [UUID: (String, String)] = [:]
        for guild in guilds {
            let id = guild.value(forKey: "guildID") as! UUID
            let title = guild.value(forKey: "guildTitle") as! String
            let icon = guild.value(forKey: "emblemIcon") as! String
            lookup[id] = (title, icon)
        }
        guildLookup = lookup
    }
    
    private func fetchCurrencyRune() -> String {
        guard let epoch = fetchReigningEpoch() else { return "USD" }
        let raw = epoch.value(forKey: "currencyRune") as? String ?? "USD"
        return raw == "RUB" ? "USD" : raw
    }
    
    private func mapToLedgerEntry(_ flow: NSManagedObject) -> LedgerEntry {
        let guildID = flow.value(forKey: "guildID") as? UUID
        let guildInfo = guildID.flatMap { guildLookup[$0] }
        
        return LedgerEntry(
            id: flow.value(forKey: "flowID") as! UUID,
            epochID: flow.value(forKey: "epochID") as! UUID,
            flowKind: flow.value(forKey: "flowKind") as! String,
            treasure: (flow.value(forKey: "treasure") as! NSDecimalNumber).decimalValue,
            ledgerDate: flow.value(forKey: "ledgerDate") as! Date,
            guildID: guildID,
            guildTitle: guildInfo?.0 ?? "Other",
            guildIcon: guildInfo?.1 ?? "ellipsis.circle.fill",
            scrollMemo: flow.value(forKey: "scrollMemo") as? String,
            paymentChannel: flow.value(forKey: "paymentChannel") as? String,
            originSource: flow.value(forKey: "originSource") as! String
        )
    }
    
    private func groupByDay(_ entries: [LedgerEntry]) -> [LedgerDaySection] {
        let calendar = Calendar.current
        
        let grouped = Dictionary(grouping: entries) { entry -> String in
            let components = calendar.dateComponents([.year, .month, .day], from: entry.ledgerDate)
            return "\(components.year!)-\(String(format: "%02d", components.month!))-\(String(format: "%02d", components.day!))"
        }
        
        return grouped.map { (key, entries) in
            let sorted = entries.sorted { $0.ledgerDate > $1.ledgerDate }
            let dayTotal = sorted
                .filter { $0.isExpense }
                .reduce(Decimal.zero) { $0 + $1.treasure }
            
            let sectionDate = sorted.first?.ledgerDate ?? Date()
            
            return LedgerDaySection(
                id: key,
                sectionDate: sectionDate,
                displayTitle: formatDayHeader(sectionDate),
                dayTotal: dayTotal,
                entries: sorted
            )
        }
        .sorted { $0.sectionDate > $1.sectionDate }
    }
    
    private func countActiveFilters() -> Int {
        var count = 0
        if filterConfig.selectedFlowKinds.count < 3 { count += 1 }
        if !filterConfig.selectedGuildIDs.isEmpty { count += 1 }
        if !filterConfig.selectedChannels.isEmpty { count += 1 }
        if filterConfig.dateRangeStart != nil || filterConfig.dateRangeEnd != nil { count += 1 }
        return count
    }
    
    private func buildGuildList() -> [GuildQuickPick] {
        guildLookup.map { (id, info) in
            GuildQuickPick(
                id: id,
                title: info.0,
                icon: info.1,
                isPinned: false,
                isPatrolled: false
            )
        }
        .sorted { $0.title < $1.title }
    }
}

// MARK: - Ledger Statistics

extension LedgerJournalViewModel {
    
    /// Total count of visible entries across all sections
    var totalVisibleEntries: Int {
        daySections.reduce(0) { $0 + $1.entries.count }
    }
    
    /// Grand total of expenses across all visible sections
    var grandTotalExpenses: Decimal {
        daySections.reduce(Decimal.zero) { $0 + $1.dayTotal }
    }
    
    /// Number of unique days with entries
    var activeDaysCount: Int {
        daySections.count
    }
    
    /// Average daily spend across visible sections
    var averageDailySpend: Decimal {
        guard activeDaysCount > 0 else { return .zero }
        return grandTotalExpenses / Decimal(activeDaysCount)
    }
}

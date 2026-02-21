//
//  InflationRadarViewModel.swift
//  BudgetFirst
//
//  ViewModel for the Inflation Radar tab — tracks the same product
//  across time at the same store, calculates personal inflation,
//  price deltas, trends, and gamification badges for tracking.
//  All Core Data access via UUID — no direct relationships.
//

import SwiftUI
import CoreData
import Combine

// MARK: - Commodity Card Model

struct CommodityCard: Identifiable {
    let id: UUID                    // commodityID
    let commodityName: String
    let merchantName: String
    let measureUnit: String?
    let emblemIcon: String
    let firstPrice: Decimal?
    let firstDate: Date?
    let latestPrice: Decimal?
    let latestDate: Date?
    let priceStampCount: Int
    let percentageChange: Double?   // nil if < 2 stamps
    let trend: PriceTrend
}

// MARK: - Price Trend

enum PriceTrend: String {
    case rising    = "rising"
    case stable    = "stable"
    case falling   = "falling"
    case unknown   = "unknown"
    
    var trendIcon: String {
        switch self {
        case .rising:  return "chart.line.uptrend.xyaxis"
        case .stable:  return "equal.circle.fill"
        case .falling: return "chart.line.downtrend.xyaxis"
        case .unknown: return "questionmark.circle"
        }
    }
    
    var trendColor: Color {
        switch self {
        case .rising:  return .rubyDebt
        case .stable:  return .sovereignGold
        case .falling: return .emeraldProfit
        case .unknown: return .pewterNote
        }
    }
    
    var trendLabel: String {
        switch self {
        case .rising:  return "Rising"
        case .stable:  return "Stable"
        case .falling: return "Falling"
        case .unknown: return "Not enough data"
        }
    }
}

// MARK: - Price History Point

struct PriceHistoryPoint: Identifiable {
    let id: UUID        // stampID
    let price: Decimal
    let recordedAt: Date
    let scrollMemo: String?
    let deltaFromPrevious: Decimal?     // nil for first
    let deltaPercentage: Double?        // nil for first
    
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: recordedAt)
    }
}

// MARK: - New Commodity Draft

struct CommodityDraft {
    var commodityName: String = ""
    var merchantName: String = ""
    var measureUnit: String = ""
    var selectedIcon: String = "cart.fill"
    
    var isValid: Bool {
        !commodityName.trimmingCharacters(in: .whitespaces).isEmpty
        && !merchantName.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    mutating func reset() {
        commodityName = ""
        merchantName = ""
        measureUnit = ""
        selectedIcon = "cart.fill"
    }
    
    static let availableIcons: [String] = [
        "cart.fill",
        "basket.fill",
        "cup.and.saucer.fill",
        "fork.knife",
        "drop.fill",
        "leaf.fill",
        "pills.fill",
        "fuelpump.fill",
        "tshirt.fill",
        "book.fill",
        "wrench.and.screwdriver.fill",
        "lightbulb.fill",
    ]
}

// MARK: - New Price Stamp Draft

struct PriceStampDraft {
    var commodityID: UUID
    var priceText: String = ""
    var recordedAt: Date = Date()
    var scrollMemo: String = ""
    
    var parsedPrice: Decimal? {
        let cleaned = priceText
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: " ", with: "")
        guard let val = Decimal(string: cleaned), val > 0 else { return nil }
        return val
    }
    
    var isValid: Bool {
        parsedPrice != nil
    }
}

// MARK: - Inflation Summary Stats

struct InflationSummaryStats {
    let totalCommodities: Int
    let totalStamps: Int
    let averageInflation: Double?       // across all commodities with 2+ stamps
    let highestRiser: String?           // commodity name with max % increase
    let highestRisePercent: Double?
    let bestDeal: String?               // commodity name with max % decrease
    let bestDealPercent: Double?
}

// MARK: - Sort Option

enum RadarSortOrder: String, CaseIterable, Identifiable {
    case nameAsc        = "nameAsc"
    case newestFirst    = "newestFirst"
    case highestChange  = "highestChange"
    case stampCount     = "stampCount"
    
    var id: String { rawValue }
    
    var displayLabel: String {
        switch self {
        case .nameAsc:       return "Name A–Z"
        case .newestFirst:   return "Recently Updated"
        case .highestChange: return "Biggest Change"
        case .stampCount:    return "Most Tracked"
        }
    }
    
    var sortIcon: String {
        switch self {
        case .nameAsc:       return "textformat.abc"
        case .newestFirst:   return "clock.fill"
        case .highestChange: return "flame.fill"
        case .stampCount:    return "number.circle.fill"
        }
    }
}

// MARK: - Inflation Radar ViewModel

final class InflationRadarViewModel: ObservableObject {
    
    // MARK: - Published State
    
    @Published var commodityCards: [CommodityCard] = []
    @Published var summaryStats = InflationSummaryStats(
        totalCommodities: 0, totalStamps: 0,
        averageInflation: nil, highestRiser: nil,
        highestRisePercent: nil, bestDeal: nil, bestDealPercent: nil
    )
    @Published var isLoading = false
    @Published var searchText: String = ""
    @Published var sortOrder: RadarSortOrder = .newestFirst
    
    // Sheets
    @Published var isAddCommoditySheetOpen = false
    @Published var isAddStampSheetOpen = false
    @Published var isHistorySheetOpen = false
    
    // Drafts
    @Published var commodityDraft = CommodityDraft()
    @Published var stampDraft: PriceStampDraft? = nil
    
    // History
    @Published var historyTarget: CommodityCard? = nil
    @Published var historyPoints: [PriceHistoryPoint] = []
    
    // Gamification
    @Published var trackingBadge: String? = nil // earned badge text
    
    // MARK: - Private
    
    private var viewContext: NSManagedObjectContext
    private var cancellables = Set<AnyCancellable>()
    
    // Badge thresholds
    private let badgeThresholds: [(count: Int, badge: String)] = [
        (5,  "🔎 Price Scout"),
        (15, "📊 Market Analyst"),
        (30, "🏆 Inflation Hunter"),
        (50, "👑 Price Sovereign"),
    ]
    
    // MARK: - Init
    
    init(context: NSManagedObjectContext) {
        self.viewContext = context
        setupSearchDebounce()
    }
    
    private func setupSearchDebounce() {
        $searchText
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.summonRadar()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Load Radar
    
    func summonRadar() {
        isLoading = true
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            // 1) Fetch all commodities
            let commodities = self.fetchAllCommodities()
            
            // 2) Build cards with price data
            var cards: [CommodityCard] = []
            var allChanges: [Double] = []
            var highestRiser: (String, Double)? = nil
            var bestDeal: (String, Double)? = nil
            var totalStamps = 0
            
            for commodity in commodities {
                let commodityID = commodity.value(forKey: "commodityID") as! UUID
                let name = commodity.value(forKey: "commodityName") as! String
                let merchant = commodity.value(forKey: "merchantName") as! String
                let unit = commodity.value(forKey: "measureUnit") as? String
                let icon = commodity.value(forKey: "emblemIcon") as! String
                
                let stamps = self.fetchPriceStamps(for: commodityID)
                totalStamps += stamps.count
                
                let firstStamp = stamps.last   // ascending order → last is oldest
                let latestStamp = stamps.first  // ascending order → first is newest
                
                var percentChange: Double? = nil
                var trend: PriceTrend = .unknown
                
                if stamps.count >= 2,
                   let firstPrice = firstStamp?.value(forKey: "stampPrice") as? NSDecimalNumber,
                   let lastPrice = latestStamp?.value(forKey: "stampPrice") as? NSDecimalNumber,
                   firstPrice.doubleValue > 0 {
                    
                    let change = ((lastPrice.doubleValue - firstPrice.doubleValue) / firstPrice.doubleValue) * 100
                    percentChange = change
                    allChanges.append(change)
                    
                    if change > 2.0 {
                        trend = .rising
                    } else if change < -2.0 {
                        trend = .falling
                    } else {
                        trend = .stable
                    }
                    
                    // Track highest/lowest
                    if highestRiser == nil || change > highestRiser!.1 {
                        highestRiser = (name, change)
                    }
                    if bestDeal == nil || change < bestDeal!.1 {
                        bestDeal = (name, change)
                    }
                }
                
                let card = CommodityCard(
                    id: commodityID,
                    commodityName: name,
                    merchantName: merchant,
                    measureUnit: unit,
                    emblemIcon: icon,
                    firstPrice: (firstStamp?.value(forKey: "stampPrice") as? NSDecimalNumber)?.decimalValue,
                    firstDate: firstStamp?.value(forKey: "recordedAt") as? Date,
                    latestPrice: (latestStamp?.value(forKey: "stampPrice") as? NSDecimalNumber)?.decimalValue,
                    latestDate: latestStamp?.value(forKey: "recordedAt") as? Date,
                    priceStampCount: stamps.count,
                    percentageChange: percentChange,
                    trend: trend
                )
                cards.append(card)
            }
            
            // 3) Apply search filter
            let query = self.searchText.trimmingCharacters(in: .whitespaces).lowercased()
            if !query.isEmpty {
                cards = cards.filter {
                    $0.commodityName.lowercased().contains(query)
                    || $0.merchantName.lowercased().contains(query)
                }
            }
            
            // 4) Apply sort
            cards = self.applySorting(cards)
            
            // 5) Build summary
            let avgInflation = allChanges.isEmpty ? nil : allChanges.reduce(0, +) / Double(allChanges.count)
            
            let stats = InflationSummaryStats(
                totalCommodities: commodities.count,
                totalStamps: totalStamps,
                averageInflation: avgInflation,
                highestRiser: highestRiser?.0,
                highestRisePercent: highestRiser?.1,
                bestDeal: bestDeal?.1 ?? 0 < 0 ? bestDeal?.0 : nil,
                bestDealPercent: bestDeal?.1 ?? 0 < 0 ? bestDeal?.1 : nil
            )
            
            // 6) Check badge
            let badge = self.evaluateBadge(totalStamps: totalStamps)
            
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.25)) {
                    self.commodityCards = cards
                    self.summaryStats = stats
                    self.trackingBadge = badge
                    self.isLoading = false
                }
            }
        }
    }
    
    // MARK: - Add Commodity
    
    func sealCommodity() {
        guard commodityDraft.isValid else { return }
        
        let now = Date()
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let commodity = NSEntityDescription.insertNewObject(
                forEntityName: "MarketCommodity",
                into: self.viewContext
            )
            
            commodity.setValue(UUID(),                                        forKey: "commodityID")
            commodity.setValue(self.commodityDraft.commodityName.trimmed,     forKey: "commodityName")
            commodity.setValue(self.commodityDraft.merchantName.trimmed,      forKey: "merchantName")
            commodity.setValue(self.commodityDraft.measureUnit.isEmpty
                              ? nil : self.commodityDraft.measureUnit.trimmed,
                                                                             forKey: "measureUnit")
            commodity.setValue(self.commodityDraft.selectedIcon,              forKey: "emblemIcon")
            commodity.setValue(now,                                           forKey: "mintedAt")
            commodity.setValue(now,                                           forKey: "revisedAt")
            
            try? self.viewContext.save()
            
            DispatchQueue.main.async {
                self.commodityDraft.reset()
                self.isAddCommoditySheetOpen = false
                self.summonRadar()
            }
        }
    }
    
    // MARK: - Add Price Stamp
    
    func beginPriceStamp(for commodityID: UUID) {
        stampDraft = PriceStampDraft(commodityID: commodityID)
        isAddStampSheetOpen = true
    }
    
    func sealPriceStamp() {
        guard let draft = stampDraft,
              let price = draft.parsedPrice else { return }
        
        let commodityID = draft.commodityID
        let recordedAt = draft.recordedAt
        let scrollMemo = draft.scrollMemo
        
        let now = Date()
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            do {
                let stamp = NSEntityDescription.insertNewObject(
                    forEntityName: "PriceStamp",
                    into: self.viewContext
                )
                
                stamp.setValue(UUID(),                       forKey: "stampID")
                stamp.setValue(commodityID,                  forKey: "commodityID")
                stamp.setValue(price as NSDecimalNumber,     forKey: "stampPrice")
                stamp.setValue(recordedAt,                   forKey: "recordedAt")
                stamp.setValue(scrollMemo.isEmpty ? nil : scrollMemo, forKey: "scrollMemo")
                stamp.setValue(now,                          forKey: "mintedAt")
                
                self.touchCommodity(id: commodityID, date: now)
                
                try self.viewContext.save()
                
                DispatchQueue.main.async {
                    self.isAddStampSheetOpen = false
                    self.summonRadar()
                }
            } catch {
                ErrorReporter.shared.report(error, context: "sealPriceStamp")
                DispatchQueue.main.async {
                    self.isAddStampSheetOpen = false
                    self.stampDraft = nil
                }
            }
        }
    }
    
    // MARK: - Load History
    
    func openHistory(for card: CommodityCard) {
        historyTarget = card
        
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let stamps = self.fetchPriceStamps(for: card.id)
            
            var points: [PriceHistoryPoint] = []
            var previousPrice: Decimal? = nil
            
            // stamps are sorted newest first; reverse for chronological
            for stamp in stamps.reversed() {
                let price = (stamp.value(forKey: "stampPrice") as! NSDecimalNumber).decimalValue
                let recordedAt = stamp.value(forKey: "recordedAt") as! Date
                let memo = stamp.value(forKey: "scrollMemo") as? String
                let stampID = stamp.value(forKey: "stampID") as! UUID
                
                var delta: Decimal? = nil
                var deltaPercent: Double? = nil
                
                if let prev = previousPrice, prev > 0 {
                    delta = price - prev
                    deltaPercent = ((price - prev) as NSDecimalNumber).doubleValue
                        / (prev as NSDecimalNumber).doubleValue * 100
                }
                
                points.append(PriceHistoryPoint(
                    id: stampID,
                    price: price,
                    recordedAt: recordedAt,
                    scrollMemo: memo,
                    deltaFromPrevious: delta,
                    deltaPercentage: deltaPercent
                ))
                
                previousPrice = price
            }
            
            DispatchQueue.main.async {
                self.historyPoints = points
                self.isHistorySheetOpen = true
            }
        }
    }
    
    // MARK: - Delete Commodity
    
    func banishCommodity(id: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            // Delete all stamps first
            let stampRequest = NSFetchRequest<NSManagedObject>(entityName: "PriceStamp")
            stampRequest.predicate = NSPredicate(format: "commodityID == %@", id as CVarArg)
            if let stamps = try? self.viewContext.fetch(stampRequest) {
                stamps.forEach { self.viewContext.delete($0) }
            }
            
            // Delete commodity
            let commodityRequest = NSFetchRequest<NSManagedObject>(entityName: "MarketCommodity")
            commodityRequest.predicate = NSPredicate(format: "commodityID == %@", id as CVarArg)
            if let commodity = try? self.viewContext.fetch(commodityRequest).first {
                self.viewContext.delete(commodity)
            }
            
            try? self.viewContext.save()
            
            DispatchQueue.main.async {
                self.summonRadar()
            }
        }
    }
    
    // MARK: - Delete Single Stamp
    
    func banishStamp(id: UUID) {
        viewContext.perform { [weak self] in
            guard let self = self else { return }
            
            let request = NSFetchRequest<NSManagedObject>(entityName: "PriceStamp")
            request.predicate = NSPredicate(format: "stampID == %@", id as CVarArg)
            request.fetchLimit = 1
            
            if let stamp = try? self.viewContext.fetch(request).first {
                self.viewContext.delete(stamp)
                try? self.viewContext.save()
            }
            
            DispatchQueue.main.async {
                // Refresh history if open
                if let target = self.historyTarget {
                    self.openHistory(for: target)
                }
                self.summonRadar()
            }
        }
    }
    
    // MARK: - Format Helpers
    
    func formatPrice(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = fetchCurrencyRune()
        formatter.maximumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }
    
    func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.1f", value))%"
    }
}

// MARK: - Core Data Helpers

extension InflationRadarViewModel {
    
    private func fetchAllCommodities() -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "MarketCommodity")
        request.sortDescriptors = [NSSortDescriptor(key: "revisedAt", ascending: false)]
        return (try? viewContext.fetch(request)) ?? []
    }
    
    private func fetchPriceStamps(for commodityID: UUID) -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: "PriceStamp")
        request.predicate = NSPredicate(format: "commodityID == %@", commodityID as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "recordedAt", ascending: false)]
        return (try? viewContext.fetch(request)) ?? []
    }
    
    private func touchCommodity(id: UUID, date: Date) {
        let request = NSFetchRequest<NSManagedObject>(entityName: "MarketCommodity")
        request.predicate = NSPredicate(format: "commodityID == %@", id as CVarArg)
        request.fetchLimit = 1
        if let commodity = try? viewContext.fetch(request).first {
            commodity.setValue(date, forKey: "revisedAt")
        }
    }
    
    private func fetchCurrencyRune() -> String {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TreasureEpoch")
        request.predicate = NSPredicate(format: "isReigning == YES")
        request.fetchLimit = 1
        guard let epoch = try? viewContext.fetch(request).first else { return "USD" }
        let raw = epoch.value(forKey: "currencyRune") as? String ?? "USD"
        return raw == "RUB" ? "USD" : raw
    }
    
    private func applySorting(_ cards: [CommodityCard]) -> [CommodityCard] {
        switch sortOrder {
        case .nameAsc:
            return cards.sorted { $0.commodityName.localizedCaseInsensitiveCompare($1.commodityName) == .orderedAscending }
        case .newestFirst:
            return cards.sorted { ($0.latestDate ?? .distantPast) > ($1.latestDate ?? .distantPast) }
        case .highestChange:
            return cards.sorted { abs($0.percentageChange ?? 0) > abs($1.percentageChange ?? 0) }
        case .stampCount:
            return cards.sorted { $0.priceStampCount > $1.priceStampCount }
        }
    }
    
    private func evaluateBadge(totalStamps: Int) -> String? {
        let earned = badgeThresholds.last { totalStamps >= $0.count }
        return earned?.badge
    }
}

// MARK: - String Trim Helper

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

//
//  InflationRadarView.swift
//  BudgetFirst
//
//  The Inflation Radar tab — track products over time at the same store,
//  compare prices, see personal inflation, price history charts,
//  badges for tracking consistency. Dark theme, gold/green accents.
//  Keyboard-adaptive, iOS 16+.
//

import SwiftUI
import CoreData

// MARK: - Inflation Radar View

struct InflationRadarView: View {
    
    @StateObject private var radar: InflationRadarViewModel
    
    init() {
        let context = GoldVaultContainer.shared.mainLedger
        _radar = StateObject(wrappedValue: InflationRadarViewModel(context: context))
    }
    
    var body: some View {
        ZStack {
            Color.obsidianVault.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Search + Sort bar
                RadarControlBar(radar: radar)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                
                if radar.isLoading {
                    RadarShimmerGrid()
                } else if radar.commodityCards.isEmpty {
                    RadarEmptyState()
                } else {
                    radarContent
                }
            }
        }
        .navigationTitle(NSLocalizedString("inflation.title", comment: ""))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    radar.commodityDraft.reset()
                    radar.isAddCommoditySheetOpen = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.sovereignGold)
                }
            }
        }
        .fullScreenCover(isPresented: $radar.isAddCommoditySheetOpen) {
            AddCommoditySheet(radar: radar)
        }
        .sheet(isPresented: $radar.isAddStampSheetOpen, onDismiss: {
            radar.stampDraft = nil
        }) {
            if radar.stampDraft != nil {
                AddPriceStampSheet(radar: radar)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $radar.isHistorySheetOpen) {
            if let target = radar.historyTarget {
                PriceHistorySheet(radar: radar, commodity: target)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onAppear {
            radar.summonRadar()
        }
    }
    
    // MARK: - Main Content
    
    private var radarContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 14) {
                
                // Summary stats card
                RadarSummaryCard(stats: radar.summaryStats, radar: radar)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                
                // Badge card
                if let badge = radar.trackingBadge {
                    RadarBadgeCard(badge: badge, totalStamps: radar.summaryStats.totalStamps)
                        .padding(.horizontal, 16)
                }
                
                // Commodity cards
                ForEach(radar.commodityCards) { card in
                    CommodityCardView(card: card, radar: radar)
                        .padding(.horizontal, 16)
                }
                
                Spacer().frame(height: 30)
            }
        }
    }
}

// MARK: - Control Bar (Search + Sort)

private struct RadarControlBar: View {
    @ObservedObject var radar: InflationRadarViewModel
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack(spacing: 10) {
            // Search
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundColor(.pewterNote)
                
                TextField("Search products…", text: $radar.searchText)
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundColor(.platinumInk)
                    .focused($isFocused)
                
                if !radar.searchText.isEmpty {
                    Button {
                        radar.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.pewterNote)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isFocused ? Color.sovereignGold : Color.titaniumEdge.opacity(0.4), lineWidth: 1)
            )
            
            // Sort menu
            Menu {
                ForEach(RadarSortOrder.allCases) { order in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            radar.sortOrder = order
                            radar.summonRadar()
                        }
                    } label: {
                        Label(order.displayLabel, systemImage: order.sortIcon)
                        if radar.sortOrder == order {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(.silverScript)
            }
        }
    }
}

// MARK: - Summary Card

private struct RadarSummaryCard: View {
    let stats: InflationSummaryStats
    @ObservedObject var radar: InflationRadarViewModel
    
    @State private var appeared = false
    @State private var headerIconScale: CGFloat = 0.6
    @State private var flameScale: CGFloat = 0.5
    @State private var dealScale: CGFloat = 0.5
    
    var body: some View {
        VStack(spacing: 14) {
            // Header
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis.circle.fill")
                    .foregroundColor(.sovereignGold)
                    .font(.system(size: 24))
                    .scaleEffect(headerIconScale)
                
                Text("Your Inflation Overview")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Spacer()
            }
            
            // Stats row
            HStack(spacing: 0) {
                SummaryMiniStat(
                    value: "\(stats.totalCommodities)",
                    label: "Products",
                    icon: "cube.fill",
                    animationDelay: 0.1
                )
                
                Spacer()
                
                SummaryMiniStat(
                    value: "\(stats.totalStamps)",
                    label: "Price Logs",
                    icon: "tag.fill",
                    animationDelay: 0.2
                )
                
                Spacer()
                
                if let avg = stats.averageInflation {
                    SummaryMiniStat(
                        value: radar.formatPercent(avg),
                        label: "Avg Change",
                        icon: "percent",
                        valueColor: avg > 0 ? .rubyDebt : avg < 0 ? .emeraldProfit : .sovereignGold,
                        animationDelay: 0.3
                    )
                } else {
                    SummaryMiniStat(
                        value: "—",
                        label: "Avg Change",
                        icon: "percent",
                        animationDelay: 0.3
                    )
                }
            }
            
            // Highlights
            if stats.highestRiser != nil || stats.bestDeal != nil {
                Divider().background(Color.titaniumEdge.opacity(0.3))
                
                VStack(spacing: 8) {
                    if let riser = stats.highestRiser, let pct = stats.highestRisePercent {
                        HStack(spacing: 8) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.rubyDebt)
                                .scaleEffect(flameScale)
                            Text("Biggest rise:")
                                .font(.system(size: 15, design: .rounded))
                                .foregroundColor(.pewterNote)
                            Text("\(riser) \(radar.formatPercent(pct))")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.rubyDebt)
                            Spacer()
                        }
                    }
                    
                    if let deal = stats.bestDeal, let pct = stats.bestDealPercent {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.emeraldProfit)
                                .scaleEffect(dealScale)
                            Text("Best deal:")
                                .font(.system(size: 15, design: .rounded))
                                .foregroundColor(.pewterNote)
                            Text("\(deal) \(radar.formatPercent(pct))")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.emeraldProfit)
                            Spacer()
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(radarCard)
        .opacity(appeared ? 1.0 : 0)
        .offset(y: appeared ? 0 : 15)
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.1)) {
                appeared = true
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                headerIconScale = 1.0
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.25)) {
                flameScale = 1.0
                dealScale = 1.0
            }
        }
    }
}

private struct SummaryMiniStat: View {
    let value: String
    let label: String
    let icon: String
    var valueColor: Color = .platinumInk
    var animationDelay: Double = 0
    
    @State private var iconScale: CGFloat = 0.5
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.sovereignGold)
                .scaleEffect(iconScale)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(valueColor)
                    .lineLimit(1)
                
                Text(label)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(.pewterNote)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(animationDelay)) {
                iconScale = 1.0
            }
        }
    }
}

// MARK: - Badge Card

private struct RadarBadgeCard: View {
    let badge: String
    let totalStamps: Int
    
    @State private var badgeScale: CGFloat = 0.6
    
    var body: some View {
        HStack(spacing: 12) {
            Text(String(badge.prefix(2)))
                .font(.system(size: 28))
                .scaleEffect(badgeScale)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(String(badge.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                
                Text("\(totalStamps) price entries recorded")
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundColor(.pewterNote)
            }
            
            Spacer()
            
            Image(systemName: "rosette")
                .font(.system(size: 20))
                .foregroundColor(.dustyDoubloon)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.glowForge)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.sovereignGold.opacity(0.2), lineWidth: 1)
                )
        )
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.5).delay(0.2)) {
                badgeScale = 1.0
            }
        }
    }
}

// MARK: - Commodity Card

private struct CommodityCardView: View {
    let card: CommodityCard
    @ObservedObject var radar: InflationRadarViewModel
    
    @State private var appeared = false
    @State private var showDeleteConfirmation = false
    @State private var iconScale: CGFloat = 0.5
    @State private var subtitleIconScale: CGFloat = 0.5
    
    var body: some View {
        VStack(spacing: 12) {
            // Header row
            HStack(spacing: 12) {
                // Icon с анимацией
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(card.trend.trendColor.opacity(0.12))
                        .frame(width: 42, height: 42)
                    
                    Image(systemName: card.emblemIcon)
                        .font(.system(size: 18))
                        .foregroundColor(card.trend.trendColor)
                        .scaleEffect(iconScale)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.commodityName)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .lineLimit(1)
                    
                    HStack(spacing: 6) {
                        Image(systemName: "storefront.fill")
                            .font(.system(size: 13))
                            .foregroundColor(.pewterNote)
                            .scaleEffect(subtitleIconScale)
                        
                        Text(card.merchantName)
                            .font(.system(size: 15, weight: .regular, design: .rounded))
                            .foregroundColor(.pewterNote)
                        
                        if let unit = card.measureUnit, !unit.isEmpty {
                            Text("· \(unit)")
                                .font(.system(size: 15, weight: .regular, design: .rounded))
                                .foregroundColor(.pewterNote)
                        }
                    }
                }
                
                Spacer()
                
                // Trend badge
                TrendBadge(trend: card.trend, percentage: card.percentageChange, radar: radar)
            }
            
            // Price comparison row
            if card.priceStampCount > 0 {
                HStack(spacing: 0) {
                    // First price
                    PriceColumn(
                        label: NSLocalizedString("inflation.firstPrice", comment: ""),
                        price: card.firstPrice.map { radar.formatPrice($0) } ?? "—",
                        date: card.firstDate,
                        alignment: .leading
                    )
                    
                    Spacer()
                    
                    // Arrow
                    if card.priceStampCount >= 2 {
                        VStack(spacing: 2) {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(card.trend.trendColor)
                            
                            Text("\(card.priceStampCount) logs")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundColor(.pewterNote)
                        }
                    }
                    
                    Spacer()
                    
                    // Latest price
                    PriceColumn(
                        label: NSLocalizedString("inflation.latestPrice", comment: ""),
                        price: card.latestPrice.map { radar.formatPrice($0) } ?? "—",
                        date: card.latestDate,
                        alignment: .trailing
                    )
                }
                .padding(.horizontal, 4)
            }
            
            // Mini chart bars (visual timeline)
            if card.priceStampCount >= 2 {
                MiniPriceBarChart(card: card, radar: radar)
            }
            
            // Action buttons
            HStack(spacing: 10) {
                // Log price
                Button {
                    radar.beginPriceStamp(for: card.id)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "tag.fill")
                            .font(.system(size: 12))
                        Text(NSLocalizedString("inflation.addPrice", comment: ""))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.obsidianVault)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(LinearGradient.treasureSheen)
                    .clipShape(Capsule())
                }
                
                // History
                Button {
                    radar.openHistory(for: card)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 12))
                        Text(NSLocalizedString("inflation.history", comment: ""))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.silverScript)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.steelLedger)
                    .clipShape(Capsule())
                }
                
                Spacer()
                
                // Delete
                Button {
                    showDeleteConfirmation = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(.pewterNote)
                }
            }
        }
        .padding(16)
        .background(commodityCardBackground)
        .opacity(appeared ? 1.0 : 0)
        .offset(y: appeared ? 0 : 20)
        .confirmationDialog(NSLocalizedString("inflation.deleteConfirmTitle", comment: ""), isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button(NSLocalizedString("common.delete", comment: ""), role: .destructive) {
                radar.banishCommodity(id: card.id)
            }
            Button(NSLocalizedString("expense.cancel", comment: ""), role: .cancel) {}
        } message: {
            Text(NSLocalizedString("inflation.deleteConfirmMessage", comment: ""))
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) {
                appeared = true
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15)) {
                iconScale = 1.0
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.25)) {
                subtitleIconScale = 1.0
            }
        }
    }
}

// MARK: - Trend Badge

private struct TrendBadge: View {
    let trend: PriceTrend
    let percentage: Double?
    @ObservedObject var radar: InflationRadarViewModel
    
    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: trend.trendIcon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(trend.trendColor)
            
            if let pct = percentage {
                Text(radar.formatPercent(pct))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(trend.trendColor)
            } else {
                Text("—")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.pewterNote)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(trend.trendColor.opacity(0.10))
        )
    }
}

// MARK: - Price Column

private struct PriceColumn: View {
    let label: String
    let price: String
    let date: Date?
    let alignment: HorizontalAlignment
    
    var body: some View {
        VStack(alignment: alignment, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.pewterNote)
            
            Text(price)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
            
            if let date = date {
                Text(shortDate(date))
                    .font(.system(size: 10, weight: .regular, design: .rounded))
                    .foregroundColor(.pewterNote)
            }
        }
    }
    
    private func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

// MARK: - Mini Price Bar Chart

private struct MiniPriceBarChart: View {
    let card: CommodityCard
    @ObservedObject var radar: InflationRadarViewModel
    
    // We'll show a simplified visual — fetching done via history
    @State private var barHeights: [CGFloat] = []
    
    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 2) {
                if barHeights.isEmpty {
                    // Placeholder
                    ForEach(0..<5, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.steelLedger)
                            .frame(height: 12)
                    }
                } else {
                    ForEach(0..<barHeights.count, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(
                                i == barHeights.count - 1
                                    ? card.trend.trendColor
                                    : Color.dustyDoubloon.opacity(0.4)
                            )
                            .frame(height: max(4, geo.size.height * barHeights[i]))
                    }
                }
            }
        }
        .frame(height: 30)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .onAppear {
            loadBarData()
        }
    }
    
    private func loadBarData() {
        let context = GoldVaultContainer.shared.mainLedger
        let request = NSFetchRequest<NSManagedObject>(entityName: "PriceStamp")
        request.predicate = NSPredicate(format: "commodityID == %@", card.id as CVarArg)
        request.sortDescriptors = [NSSortDescriptor(key: "recordedAt", ascending: true)]
        
        guard let stamps = try? context.fetch(request), stamps.count >= 2 else { return }
        
        let prices = stamps.compactMap {
            ($0.value(forKey: "stampPrice") as? NSDecimalNumber)?.doubleValue
        }
        
        guard let maxPrice = prices.max(), maxPrice > 0 else { return }
        
        withAnimation(.easeOut(duration: 0.5).delay(0.2)) {
            barHeights = prices.map { CGFloat($0 / maxPrice) }
        }
    }
}

// MARK: - Add Commodity Sheet

private struct AddCommoditySheet: View {
    @ObservedObject var radar: InflationRadarViewModel
    @FocusState private var nameFieldFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer().frame(height: 8)
                        
                        // Name
                        RadarTextField(
                            label: NSLocalizedString("inflation.itemName", comment: ""),
                            placeholder: "e.g. Whole Milk",
                            text: $radar.commodityDraft.commodityName,
                            icon: "cube.fill",
                            isFocused: $nameFieldFocused
                        )
                        
                        // Store
                        RadarInputField(
                            label: NSLocalizedString("inflation.storeName", comment: ""),
                            placeholder: "e.g. Walmart",
                            text: $radar.commodityDraft.merchantName,
                            icon: "storefront.fill"
                        )
                        
                        // Unit
                        RadarInputField(
                            label: NSLocalizedString("inflation.unit", comment: ""),
                            placeholder: "e.g. 1L, 500g",
                            text: $radar.commodityDraft.measureUnit,
                            icon: "scalemass.fill"
                        )
                        
                        // Icon picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Icon")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6),
                                spacing: 10
                            ) {
                                ForEach(CommodityDraft.availableIcons, id: \.self) { icon in
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.15)) {
                                            radar.commodityDraft.selectedIcon = icon
                                        }
                                    } label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(
                                                    radar.commodityDraft.selectedIcon == icon
                                                        ? Color.sovereignGold
                                                        : Color.steelLedger
                                                )
                                                .frame(width: 44, height: 44)
                                            
                                            Image(systemName: icon)
                                                .font(.system(size: 18))
                                                .foregroundColor(
                                                    radar.commodityDraft.selectedIcon == icon
                                                        ? .obsidianVault
                                                        : .silverScript
                                                )
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        
                        Spacer().frame(height: 20)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(NSLocalizedString("inflation.addItem", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) {
                        dismiss()
                    }
                    .foregroundColor(.silverScript)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        radar.sealCommodity()
                    } label: {
                        Text(NSLocalizedString("expense.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                radar.commodityDraft.isValid ? .sovereignGold : .pewterNote
                            )
                    }
                    .disabled(!radar.commodityDraft.isValid)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    nameFieldFocused = true
                }
            }
        }
    }
}

// MARK: - Add Price Stamp Sheet

private struct AddPriceStampSheet: View {
    @ObservedObject var radar: InflationRadarViewModel
    @FocusState private var priceFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer().frame(height: 8)
                        
                        // Price input
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Price")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            HStack {
                                Image(systemName: "tag.fill")
                                    .foregroundColor(.sovereignGold)
                                    .font(.system(size: 18))
                                
                                if let draft = Binding($radar.stampDraft) {
                                    TextField("0.00", text: draft.priceText)
                                        .keyboardType(.decimalPad)
                                        .font(.system(size: 26, weight: .bold, design: .rounded))
                                        .foregroundColor(.platinumInk)
                                        .focused($priceFocused)
                                }
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(priceFocused ? Color.sovereignGold : Color.titaniumEdge, lineWidth: 1)
                            )
                        }
                        .padding(.horizontal, 20)
                        
                        // Date (только сегодня и прошлое)
                        if let draft = Binding($radar.stampDraft) {
                            DatePicker(
                                "Purchase Date",
                                selection: draft.recordedAt,
                                in: Date.distantPast...Date(),
                                displayedComponents: .date
                            )
                            .tint(.sovereignGold)
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.platinumInk)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
                            .padding(.horizontal, 20)
                        }
                        
                        // Memo
                        if let draft = Binding($radar.stampDraft) {
                            RadarInputField(
                                label: NSLocalizedString("expense.note", comment: ""),
                                placeholder: "Sale, organic, different size…",
                                text: draft.scrollMemo,
                                icon: "pencil"
                            )
                        }
                        
                        Spacer().frame(height: 20)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(NSLocalizedString("inflation.addPrice", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) {
                        radar.isAddStampSheetOpen = false
                    }
                    .foregroundColor(.silverScript)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        radar.sealPriceStamp()
                    } label: {
                        Text(NSLocalizedString("expense.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                radar.stampDraft?.isValid == true ? .sovereignGold : .pewterNote
                            )
                    }
                    .disabled(radar.stampDraft?.isValid != true)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    priceFocused = true
                }
            }
        }
    }
}

// MARK: - Price History Sheet

private struct PriceHistorySheet: View {
    @ObservedObject var radar: InflationRadarViewModel
    let commodity: CommodityCard
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                if radar.historyPoints.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 40))
                            .foregroundColor(.pewterNote)
                        
                        Text("No price history yet.\nLog your first price!")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundColor(.silverScript)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            // Visual chart header
                            HistoryChartHeader(
                                points: radar.historyPoints,
                                trend: commodity.trend,
                                radar: radar
                            )
                            .padding(16)
                            
                            // Points list
                            ForEach(Array(radar.historyPoints.enumerated().reversed()), id: \.element.id) { index, point in
                                HistoryPointRow(
                                    point: point,
                                    isFirst: index == 0,
                                    isLast: index == radar.historyPoints.count - 1,
                                    radar: radar
                                ) {
                                    radar.banishStamp(id: point.id)
                                }
                                
                                if index > 0 {
                                    Divider()
                                        .background(Color.titaniumEdge.opacity(0.2))
                                        .padding(.leading, 50)
                                        .padding(.trailing, 16)
                                }
                            }
                            
                            Spacer().frame(height: 30)
                        }
                    }
                }
            }
            .navigationTitle(commodity.commodityName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(NSLocalizedString("common.done", comment: "")) {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                }
            }
        }
    }
}

// MARK: - History Chart Header

private struct HistoryChartHeader: View {
    let points: [PriceHistoryPoint]
    let trend: PriceTrend
    @ObservedObject var radar: InflationRadarViewModel
    
    @State private var lineDrawn: CGFloat = 0
    
    var body: some View {
        VStack(spacing: 10) {
            // Mini line chart
            GeometryReader { geo in
                let prices = points.map { ($0.price as NSDecimalNumber).doubleValue }
                let maxP = prices.max() ?? 1
                let minP = prices.min() ?? 0
                let range = max(maxP - minP, 0.01)
                
                Path { path in
                    for (i, price) in prices.enumerated() {
                        let x = geo.size.width * CGFloat(i) / CGFloat(max(prices.count - 1, 1))
                        let y = geo.size.height * (1 - CGFloat((price - minP) / range))
                        
                        if i == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .trim(from: 0, to: lineDrawn)
                .stroke(
                    trend.trendColor,
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
                
                // Dots
                ForEach(0..<prices.count, id: \.self) { i in
                    let x = geo.size.width * CGFloat(i) / CGFloat(max(prices.count - 1, 1))
                    let y = geo.size.height * (1 - CGFloat((prices[i] - minP) / range))
                    
                    Circle()
                        .fill(i == prices.count - 1 ? trend.trendColor : Color.dustyDoubloon)
                        .frame(width: 6, height: 6)
                        .position(x: x, y: y)
                        .opacity(lineDrawn > 0 ? 1 : 0)
                }
            }
            .frame(height: 80)
            .onAppear {
                withAnimation(.easeOut(duration: 1.0).delay(0.2)) {
                    lineDrawn = 1.0
                }
            }
            
            // Range labels
            HStack {
                if let first = points.first {
                    Text(first.formattedDate)
                        .font(.system(size: 10, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
                Spacer()
                if let last = points.last {
                    Text(last.formattedDate)
                        .font(.system(size: 10, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(Color.ironSafe)
        )
    }
}

// MARK: - History Point Row

private struct HistoryPointRow: View {
    let point: PriceHistoryPoint
    let isFirst: Bool
    let isLast: Bool
    @ObservedObject var radar: InflationRadarViewModel
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Timeline dot
            VStack(spacing: 0) {
                Rectangle()
                    .fill(isLast ? Color.clear : Color.titaniumEdge.opacity(0.3))
                    .frame(width: 2, height: 16)
                
                Circle()
                    .fill(isFirst ? Color.sovereignGold : Color.dustyDoubloon)
                    .frame(width: 10, height: 10)
                
                Rectangle()
                    .fill(isFirst ? Color.clear : Color.titaniumEdge.opacity(0.3))
                    .frame(width: 2, height: 16)
            }
            .frame(width: 20)
            
            // Details
            VStack(alignment: .leading, spacing: 3) {
                Text(radar.formatPrice(point.price))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                HStack(spacing: 6) {
                    Text(point.formattedDate)
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.pewterNote)
                    
                    if let memo = point.scrollMemo, !memo.isEmpty {
                        Text("· \(memo)")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.silverScript)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
            
            // Delta badge
            if let pct = point.deltaPercentage {
                Text(radar.formatPercent(pct))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(
                        pct > 0 ? .rubyDebt : pct < 0 ? .emeraldProfit : .sovereignGold
                    )
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(
                            pct > 0
                                ? Color.rubyDebt.opacity(0.10)
                                : pct < 0
                                    ? Color.emeraldProfit.opacity(0.10)
                                    : Color.sovereignGold.opacity(0.10)
                        )
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label(NSLocalizedString("common.delete", comment: ""), systemImage: "trash")
            }
        }
    }
}

// MARK: - Reusable Input Fields

private struct RadarTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let icon: String
    var isFocused: FocusState<Bool>.Binding
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.silverScript)
            
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(.sovereignGold)
                    .font(.system(size: 16))
                
                TextField(placeholder, text: $text)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.platinumInk)
                    .focused(isFocused)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isFocused.wrappedValue ? Color.sovereignGold : Color.titaniumEdge, lineWidth: 1)
            )
        }
        .padding(.horizontal, 20)
    }
}

private struct RadarInputField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.silverScript)
            
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(.sovereignGold)
                    .font(.system(size: 16))
                
                TextField(placeholder, text: $text)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.platinumInk)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.titaniumEdge, lineWidth: 1)
            )
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Empty State

private struct RadarEmptyState: View {
    @State private var iconScale: CGFloat = 0.5
    @State private var textOpacity: Double = 0
    
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 50))
                .foregroundStyle(LinearGradient.treasureSheen)
                .scaleEffect(iconScale)
            
            Text(NSLocalizedString("inflation.empty", comment: ""))
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .opacity(textOpacity)
            
            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.1)) {
                iconScale = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.3)) {
                textOpacity = 1.0
            }
        }
    }
}

// MARK: - Shimmer Grid

private struct RadarShimmerGrid: View {
    @State private var shimmer = false
    
    var body: some View {
        VStack(spacing: 14) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.ironSafe)
                    .frame(height: 180)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                LinearGradient(
                                    colors: [.clear, .white.opacity(0.02), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .offset(x: shimmer ? 350 : -350)
                    )
                    .clipped()
            }
        }
        .padding(16)
        .onAppear {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                shimmer = true
            }
        }
    }
}

// MARK: - Shared Card Background

private var radarCard: some View {
    RoundedRectangle(cornerRadius: 14)
        .fill(Color.ironSafe)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.titaniumEdge.opacity(0.4), lineWidth: 0.5)
        )
}

// MARK: - Commodity Card Background (белая рамка)

private var commodityCardBackground: some View {
    RoundedRectangle(cornerRadius: 14)
        .fill(Color.ironSafe)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.35), lineWidth: 1)
        )
}

// MARK: - Preview

#if DEBUG
struct InflationRadarView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            InflationRadarView()
        }
        .environment(
            \.managedObjectContext,
             GoldVaultContainer.shared.persistentVault.viewContext
        )
        .environmentObject(GoldVaultContainer.shared)
        .preferredColorScheme(.dark)
    }
}
#endif

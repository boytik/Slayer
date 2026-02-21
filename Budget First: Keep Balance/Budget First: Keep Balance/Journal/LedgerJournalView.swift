//
//  LedgerJournalView.swift
//  BudgetFirst
//
//  The Ledger tab — scrollable transaction journal grouped by day,
//  with search, filters, swipe actions (edit/delete), undo banner,
//  and mini statistics header. Dark theme, gold/green accents.
//  Keyboard-adaptive, iOS 16+.
//

import SwiftUI
import CoreData

// MARK: - Ledger Journal View

struct LedgerJournalView: View {
    
    @StateObject private var scribe: LedgerJournalViewModel
    
    init() {
        let context = GoldVaultContainer.shared.mainLedger
        _scribe = StateObject(wrappedValue: LedgerJournalViewModel(context: context))
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.obsidianVault.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Search bar
                LedgerSearchBar(
                    searchText: $scribe.searchScroll,
                    filterCount: scribe.activeFilterCount,
                    onFilterTap: { scribe.isFilterSheetOpen = true }
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 4)
                
                // Content
                if scribe.isLoading {
                    LedgerShimmerRows()
                } else if scribe.daySections.isEmpty {
                    LedgerEmptyScroll()
                } else {
                    ledgerList
                }
            }
            
            // Undo banner
            if scribe.showUndoBanner {
                UndoBanishBanner(
                    countdown: scribe.undoCountdown,
                    onUndo: { scribe.undoLastBanish() }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .zIndex(50)
            }
        }
        .navigationTitle(NSLocalizedString("ledger.title", comment: ""))
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $scribe.isFilterSheetOpen, onDismiss: {
            scribe.summonLedger()
        }) {
            LedgerFilterSheet(scribe: scribe)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $scribe.isEditSheetOpen) {
            if scribe.editDraft != nil {
                LedgerEditSheet(scribe: scribe)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onAppear {
            scribe.summonLedger()
        }
    }
    
    // MARK: - Main List
    
    private var ledgerList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                
                // Mini stats header
                LedgerStatsStrip(scribe: scribe)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                
                // Day sections
                ForEach(scribe.daySections) { section in
                    Section {
                        ForEach(section.entries) { entry in
                            LedgerEntryRow(entry: entry, scribe: scribe)
                                .padding(.horizontal, 16)
                            
                            if entry.id != section.entries.last?.id {
                                Divider()
                                    .background(Color.titaniumEdge.opacity(0.3))
                                    .padding(.leading, 66)
                                    .padding(.trailing, 16)
                            }
                        }
                    } header: {
                        LedgerDaySectionHeader(
                            title: section.displayTitle,
                            total: scribe.formatTreasure(section.dayTotal)
                        )
                        .padding(.horizontal, 16)
                    }
                }
                
                // Bottom spacing
                Spacer().frame(height: 40)
            }
        }
    }
}

// MARK: - Search Bar

private struct LedgerSearchBar: View {
    @Binding var searchText: String
    let filterCount: Int
    let onFilterTap: () -> Void
    
    @FocusState private var isFocused: Bool
    
    var body: some View {
        HStack(spacing: 10) {
            // Search field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15))
                    .foregroundColor(.pewterNote)
                
                TextField(
                    NSLocalizedString("ledger.search", comment: ""),
                    text: $searchText
                )
                .font(.system(size: 15, weight: .regular, design: .rounded))
                .foregroundColor(.platinumInk)
                .focused($isFocused)
                
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundColor(.pewterNote)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.ironSafe)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isFocused ? Color.sovereignGold : Color.titaniumEdge.opacity(0.4), lineWidth: 1)
            )
            
            // Filter button
            Button(action: onFilterTap) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "line.3.horizontal.decrease.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(filterCount > 0 ? .sovereignGold : .silverScript)
                    
                    if filterCount > 0 {
                        Text("\(filterCount)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(.obsidianVault)
                            .frame(width: 15, height: 15)
                            .background(Circle().fill(Color.sovereignGold))
                            .offset(x: 3, y: -3)
                    }
                }
            }
        }
    }
}

// MARK: - Stats Strip

private struct LedgerStatsStrip: View {
    @ObservedObject var scribe: LedgerJournalViewModel
    
    var body: some View {
        HStack(spacing: 12) {
            StatMiniPill(
                icon: "list.bullet",
                value: "\(scribe.totalVisibleEntries)",
                label: "entries"
            )
            StatMiniPill(
                icon: "calendar",
                value: "\(scribe.activeDaysCount)",
                label: "days"
            )
            StatMiniPill(
                icon: "chart.bar.fill",
                value: scribe.formatTreasure(scribe.averageDailySpend),
                label: "avg/day"
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.titaniumEdge.opacity(0.3), lineWidth: 0.5)
                )
        )
    }
}

private struct StatMiniPill: View {
    let icon: String
    let value: String
    let label: String
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.sovereignGold)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                
                Text(label)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.silverScript)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Day Section Header

private struct LedgerDaySectionHeader: View {
    let title: String
    let total: String
    
    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
            
            Spacer()
            
            Text(total)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.sovereignGold)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(Color.obsidianVault)
    }
}

// MARK: - Entry Row

private struct LedgerEntryRow: View {
    let entry: LedgerEntry
    @ObservedObject var scribe: LedgerJournalViewModel
    
    @State private var rowAppeared = false
    
    var body: some View {
        HStack(spacing: 12) {
            // Guild emblem
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(kindColor.opacity(0.12))
                    .frame(width: 40, height: 40)
                
                Image(systemName: entry.guildIcon)
                    .font(.system(size: 17))
                    .foregroundColor(kindColor)
            }
            
            // Details
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.guildTitle)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .lineLimit(1)
                    
                    if entry.originSource == "titheAuto" {
                        Image(systemName: "repeat.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.dustyDoubloon)
                    }
                }
                
                HStack(spacing: 6) {
                    Text(entry.formattedTime)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                    
                    if let memo = entry.scrollMemo, !memo.isEmpty {
                        Text("·")
                            .foregroundColor(.pewterNote)
                        Text(memo)
                            .font(.system(size: 12, weight: .regular, design: .rounded))
                            .foregroundColor(.silverScript)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
            
            // Amount
            Text(amountDisplay)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(entry.isExpense ? .platinumInk : .emeraldProfit)
        }
        .padding(.vertical, 10)
        .opacity(rowAppeared ? 1.0 : 0)
        .offset(x: rowAppeared ? 0 : 20)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3)) {
                rowAppeared = true
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                scribe.beginEdit(entry: entry)
            } label: {
                Label(NSLocalizedString("ledger.edit", comment: ""), systemImage: "pencil")
            }
            
            Button(role: .destructive) {
                scribe.banishEntry(flowID: entry.id)
            } label: {
                Label(NSLocalizedString("ledger.delete", comment: ""), systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                scribe.banishEntry(flowID: entry.id)
            } label: {
                Label(NSLocalizedString("ledger.delete", comment: ""), systemImage: "trash")
            }
            .tint(.rubyDebt)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                scribe.beginEdit(entry: entry)
            } label: {
                Label(NSLocalizedString("ledger.edit", comment: ""), systemImage: "pencil")
            }
            .tint(.sovereignGold)
        }
    }
    
    private var kindColor: Color {
        switch entry.flowKind {
        case "income": return .emeraldProfit
        case "tithe":  return .amberAlert
        default:       return .silverScript
        }
    }
    
    private var amountDisplay: String {
        let sign = entry.isExpense ? "−" : "+"
        return "\(sign)\(scribe.formatTreasure(entry.treasure))"
    }
}

// MARK: - Filter Sheet

private struct LedgerFilterSheet: View {
    @ObservedObject var scribe: LedgerJournalViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var localConfig: LedgerFilterConfig
    
    init(scribe: LedgerJournalViewModel) {
        self.scribe = scribe
        _localConfig = State(initialValue: scribe.filterConfig)
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        Spacer().frame(height: 8)
                        
                        FilterSectionCard(title: "Transaction Type", icon: "arrow.left.arrow.right") {
                            FlowKindToggleGroup(config: $localConfig)
                        }
                        
                        FilterSectionCard(title: "Category", icon: "folder.fill") {
                            GuildFilterGrid(
                                guilds: scribe.availableGuilds,
                                selectedIDs: $localConfig.selectedGuildIDs
                            )
                        }
                        
                        FilterSectionCard(title: "Date Range", icon: "calendar") {
                            DateRangeFilter(config: $localConfig)
                        }
                        
                        FilterSectionCard(title: "Payment Method", icon: "creditcard.fill") {
                            ChannelToggleGroup(config: $localConfig)
                        }
                        
                        Spacer().frame(height: 40)
                    }
                    .padding(.horizontal, 16)
                }
            }
            .navigationTitle(NSLocalizedString("ledger.filter", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Reset") {
                        localConfig.resetToDefaults()
                    }
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.amberAlert)
                    .opacity(localConfig.isDefault ? 0.4 : 1.0)
                    .disabled(localConfig.isDefault)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(NSLocalizedString("common.done", comment: "")) {
                        scribe.applyFilters(from: localConfig)
                        dismiss()
                    }
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                }
            }
        }
    }
}

// MARK: - Filter Section Card

private struct FilterSectionCard<Content: View>: View {
    let title: String
    let icon: String
    let content: () -> Content
    
    init(title: String, icon: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundColor(.sovereignGold)
                
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
            }
            
            content()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.titaniumEdge.opacity(0.3), lineWidth: 0.5)
                )
        )
    }
}

// MARK: - Flow Kind Toggles

private struct FlowKindToggleGroup: View {
    @Binding var config: LedgerFilterConfig
    
    private let kinds: [(key: String, label: String, icon: String)] = [
        ("expense", "Expenses",  "arrow.down.circle.fill"),
        ("income",  "Income",    "arrow.up.circle.fill"),
        ("tithe",   "Mandatory", "repeat.circle.fill"),
    ]
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(kinds, id: \.key) { kind in
                FilterChipToggle(
                    label: kind.label,
                    icon: kind.icon,
                    isActive: config.selectedFlowKinds.contains(kind.key)
                ) {
                    if config.selectedFlowKinds.contains(kind.key) {
                        // Don't allow deselecting all
                        if config.selectedFlowKinds.count > 1 {
                            config.selectedFlowKinds.remove(kind.key)
                        }
                    } else {
                        config.selectedFlowKinds.insert(kind.key)
                    }
                }
            }
        }
    }
}

// MARK: - Guild Filter Grid

private struct GuildFilterGrid: View {
    let guilds: [GuildQuickPick]
    @Binding var selectedIDs: Set<UUID>
    
    private let columns = [
        GridItem(.adaptive(minimum: 100), spacing: 8)
    ]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !selectedIDs.isEmpty {
                Text("\(selectedIDs.count) selected")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.sovereignGold)
            }
            
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(guilds) { guild in
                    FilterChipToggle(
                        label: guild.title,
                        icon: guild.icon,
                        isActive: selectedIDs.contains(guild.id)
                    ) {
                        if selectedIDs.contains(guild.id) {
                            selectedIDs.remove(guild.id)
                        } else {
                            selectedIDs.insert(guild.id)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Date Range Filter

private struct DateRangeFilter: View {
    @Binding var config: LedgerFilterConfig
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("From")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.silverScript)
                
                Spacer()
                
                if let start = config.dateRangeStart {
                    DatePicker("", selection: Binding(
                        get: { start },
                        set: { config.dateRangeStart = $0 }
                    ), displayedComponents: .date)
                    .labelsHidden()
                    .tint(.sovereignGold)
                    
                    Button {
                        config.dateRangeStart = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.pewterNote)
                    }
                } else {
                    Button("Set Date") {
                        config.dateRangeStart = Calendar.current.date(
                            byAdding: .day, value: -7, to: Date()
                        )
                    }
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.sovereignGold)
                }
            }
            
            HStack {
                Text("To")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.silverScript)
                
                Spacer()
                
                if let end = config.dateRangeEnd {
                    DatePicker("", selection: Binding(
                        get: { end },
                        set: { config.dateRangeEnd = $0 }
                    ), displayedComponents: .date)
                    .labelsHidden()
                    .tint(.sovereignGold)
                    
                    Button {
                        config.dateRangeEnd = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.pewterNote)
                    }
                } else {
                    Button("Set Date") {
                        config.dateRangeEnd = Date()
                    }
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.sovereignGold)
                }
            }
        }
    }
}

// MARK: - Channel Toggles

private struct ChannelToggleGroup: View {
    @Binding var config: LedgerFilterConfig
    
    private let channels: [(key: String, label: String, icon: String)] = [
        ("card",     "Card",     "creditcard.fill"),
        ("cash",     "Cash",     "banknote.fill"),
        ("transfer", "Transfer", "arrow.right.arrow.left"),
    ]
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(channels, id: \.key) { channel in
                FilterChipToggle(
                    label: channel.label,
                    icon: channel.icon,
                    isActive: config.selectedChannels.contains(channel.key)
                ) {
                    if config.selectedChannels.contains(channel.key) {
                        config.selectedChannels.remove(channel.key)
                    } else {
                        config.selectedChannels.insert(channel.key)
                    }
                }
            }
        }
    }
}

// MARK: - Filter Chip Toggle

private struct FilterChipToggle: View {
    let label: String
    let icon: String
    let isActive: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                Text(label)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundColor(isActive ? .obsidianVault : .silverScript)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isActive ? Color.sovereignGold : Color.steelLedger)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Edit Sheet

private struct LedgerEditSheet: View {
    @ObservedObject var scribe: LedgerJournalViewModel
    @FocusState private var isAmountFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                if let draft = Binding($scribe.editDraft) {
                    ScrollView {
                        VStack(spacing: 20) {
                            Spacer().frame(height: 8)
                            
                            // Amount
                            VStack(alignment: .leading, spacing: 8) {
                                Text(NSLocalizedString("expense.amount", comment: ""))
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(.silverScript)
                                
                                HStack {
                                    Image(systemName: "dollarsign.circle")
                                        .foregroundColor(.sovereignGold)
                                    
                                    TextField("0", text: draft.amountText)
                                        .keyboardType(.decimalPad)
                                        .font(.system(size: 24, weight: .bold, design: .rounded))
                                        .foregroundColor(.platinumInk)
                                        .focused($isAmountFocused)
                                }
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(isAmountFocused ? Color.sovereignGold : Color.titaniumEdge, lineWidth: 1)
                                )
                            }
                            .padding(.horizontal, 20)
                            
                            // Guild picker
                            VStack(alignment: .leading, spacing: 8) {
                                Text(NSLocalizedString("expense.category", comment: ""))
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(.silverScript)
                                    .padding(.horizontal, 20)
                                
                                EditGuildGrid(
                                    guilds: scribe.availableGuilds,
                                    selectedID: draft.guildID
                                )
                            }
                            
                            // Note
                            VStack(alignment: .leading, spacing: 8) {
                                Text(NSLocalizedString("expense.note", comment: ""))
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(.silverScript)
                                
                                TextField("Note…", text: draft.scrollMemo)
                                    .font(.system(size: 15, design: .rounded))
                                    .foregroundColor(.platinumInk)
                                    .padding(14)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.titaniumEdge, lineWidth: 1)
                                    )
                            }
                            .padding(.horizontal, 20)
                            
                            // Date
                            DatePicker(
                                "Date",
                                selection: draft.ledgerDate,
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .tint(.sovereignGold)
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.platinumInk)
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe)
                            )
                            .padding(.horizontal, 20)
                            
                            Spacer().frame(height: 20)
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle(NSLocalizedString("ledger.edit", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) {
                        scribe.editDraft = nil
                        dismiss()
                    }
                    .foregroundColor(.silverScript)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        scribe.sealEdit()
                    } label: {
                        Text(NSLocalizedString("common.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                scribe.editDraft?.isValid == true
                                    ? .sovereignGold
                                    : .pewterNote
                            )
                    }
                    .disabled(scribe.editDraft?.isValid != true)
                }
            }
        }
    }
}

// MARK: - Edit Guild Grid

private struct EditGuildGrid: View {
    let guilds: [GuildQuickPick]
    @Binding var selectedID: UUID?
    
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 8)]
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(guilds) { guild in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedID = guild.id
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: guild.icon)
                            .font(.system(size: 12))
                        Text(guild.title)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(selectedID == guild.id ? .obsidianVault : .silverScript)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(selectedID == guild.id ? Color.sovereignGold : Color.ironSafe)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Undo Banish Banner

private struct UndoBanishBanner: View {
    let countdown: Int
    let onUndo: () -> Void
    
    @State private var bannerScale: CGFloat = 0.9
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash.fill")
                .font(.system(size: 15))
                .foregroundColor(.rubyDebt)
            
            Text("Entry removed")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.platinumInk)
            
            Spacer()
            
            Button(action: onUndo) {
                HStack(spacing: 4) {
                    Text(NSLocalizedString("ledger.undo", comment: ""))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                    
                    Text("(\(countdown))")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }
                .foregroundColor(.sovereignGold)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(Color.sovereignGold.opacity(0.15))
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.rubyDebt.opacity(0.3), lineWidth: 1)
                )
        )
        .vaultElevation(radius: 12)
        .scaleEffect(bannerScale)
        .onAppear {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                bannerScale = 1.0
            }
        }
    }
}

// MARK: - Empty State

private struct LedgerEmptyScroll: View {
    @State private var iconScale: CGFloat = 0.5
    @State private var textOpacity: Double = 0
    
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "scroll")
                .font(.system(size: 50))
                .foregroundStyle(LinearGradient.treasureSheen)
                .scaleEffect(iconScale)
            
            Text(NSLocalizedString("ledger.empty", comment: ""))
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

// MARK: - Shimmer Rows

private struct LedgerShimmerRows: View {
    @State private var shimmer = false
    
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.ironSafe)
                        .frame(width: 40, height: 40)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.ironSafe)
                            .frame(width: 120, height: 14)
                        
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.steelLedger)
                            .frame(width: 80, height: 10)
                    }
                    
                    Spacer()
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.ironSafe)
                        .frame(width: 60, height: 16)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .overlay(
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.02), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .offset(x: shimmer ? 400 : -400)
                )
                .clipped()
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                shimmer = true
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct LedgerJournalView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            LedgerJournalView()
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

//
//  GuildSettingsView.swift
//  BudgetFirst
//
//  The Guild Hall (Settings) tab — player profile with emoji avatar,
//  guardian stats, privacy controls, category management,
//  mandatory bills, data export, share progress, reset.
//  Dark theme, gold/green accents. iOS 16+.
//

import SwiftUI
import CoreData

// MARK: - Guild Settings View

struct GuildSettingsView: View {
    
    @StateObject private var guildMaster: GuildSettingsViewModel
    
    init() {
        let context = GoldVaultContainer.shared.mainLedger
        _guildMaster = StateObject(wrappedValue: GuildSettingsViewModel(context: context))
    }
    
    var body: some View {
        ZStack {
            Color.obsidianVault.ignoresSafeArea()
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    
                    // 1) Guardian profile card
                    GuardianProfileCard(guildMaster: guildMaster)
                    
                    // 2) Stats card
                    StatsOverviewCard(guildMaster: guildMaster)
                    
                    // 3) Privacy section
                    PrivacySection(guildMaster: guildMaster)
                    
                    // 4) Category management
                    CategoryManagementRow(guildMaster: guildMaster)
                    
                    // 5) Mandatory bills
                    MandatoryBillsRow(guildMaster: guildMaster)
                    
                    // 6) Export & Share
                    ExportShareSection(guildMaster: guildMaster)
                    
                    // 7) Danger zone
                    DangerZoneSection(guildMaster: guildMaster)
                    
                    Spacer().frame(height: 40)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
        .navigationTitle(NSLocalizedString("guild.title", comment: ""))
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $guildMaster.isAvatarPickerOpen) {
            AvatarPickerSheet(guildMaster: guildMaster)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $guildMaster.isAliasEditorOpen) {
            AliasEditorSheet(guildMaster: guildMaster)
                .presentationDetents([.height(220)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $guildMaster.isStatsSheetOpen) {
            FullStatsSheet(guildMaster: guildMaster)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $guildMaster.isGuildManagerOpen) {
            GuildManagerSheet(guildMaster: guildMaster)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $guildMaster.isTitheManagerOpen) {
            TitheManagerSheet(guildMaster: guildMaster)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $guildMaster.isExportSheetOpen) {
            ExportFormatSheet(guildMaster: guildMaster)
                .presentationDetents([.height(280)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $guildMaster.isShareSheetOpen) {
            if let url = guildMaster.exportedFileURL {
                ShareSheet(items: [url])
            }
        }
        .alert(
            "Obliterate Vault?",
            isPresented: $guildMaster.isResetConfirmOpen
        ) {
            Button("Cancel", role: .cancel) {}
            Button("Obliterate", role: .destructive) {
                guildMaster.obliterateVault()
            }
        } message: {
            Text("This will permanently delete ALL your data including transactions, categories, bills, and inflation tracking. This cannot be undone.")
        }
        .onAppear {
            guildMaster.summonGuildHall()
        }
    }
}

// MARK: - 1) Guardian Profile Card

private struct GuardianProfileCard: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    @State private var emojiPulse: CGFloat = 1.0
    @State private var xpBarWidth: CGFloat = 0
    
    private var xpProgress: Double {
        let current = guildMaster.profile.totalXP
        let threshold = guildMaster.profile.guardianRank.xpThreshold
        let next = guildMaster.profile.guardianRank.nextRank?.xpThreshold ?? 10000
        let range = next - threshold
        guard range > 0 else { return 1.0 }
        return Double(current - threshold) / Double(range)
    }
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                // Avatar button
                Button {
                    guildMaster.isAvatarPickerOpen = true
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.glowForge)
                            .frame(width: 68, height: 68)
                        
                        Text(guildMaster.profile.playerEmoji)
                            .font(.system(size: 34))
                            .scaleEffect(emojiPulse)
                        
                        // Edit badge
                        Circle()
                            .fill(Color.sovereignGold)
                            .frame(width: 22, height: 22)
                            .overlay(
                                Image(systemName: "pencil")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.obsidianVault)
                            )
                            .offset(x: 24, y: 24)
                    }
                }
                .buttonStyle(.plain)
                
                VStack(alignment: .leading, spacing: 6) {
                    // Name (tappable)
                    Button {
                        guildMaster.aliasText = guildMaster.profile.playerAlias
                        guildMaster.isAliasEditorOpen = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(guildMaster.profile.playerAlias)
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.platinumInk)
                            
                            Image(systemName: "pencil.line")
                                .font(.system(size: 12))
                                .foregroundColor(.pewterNote)
                        }
                    }
                    .buttonStyle(.plain)
                    
                    // Rank
                    HStack(spacing: 6) {
                        Image(systemName: guildMaster.profile.guardianRank.emblemIcon)
                            .font(.system(size: 14))
                            .foregroundStyle(LinearGradient.treasureSheen)
                        
                        Text(guildMaster.profile.guardianRank.displayTitle)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.sovereignGold)
                        
                        Text("·")
                            .foregroundColor(.pewterNote)
                        
                        Text("\(guildMaster.profile.totalXP) XP")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.silverScript)
                    }
                    
                    // XP bar
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.steelLedger)
                            Capsule()
                                .fill(LinearGradient.treasureSheen)
                                .frame(width: geo.size.width * xpBarWidth)
                        }
                    }
                    .frame(height: 6)
                    .clipShape(Capsule())
                }
            }
            
            // Streak row
            if guildMaster.profile.currentStreak > 0 {
                HStack(spacing: 8) {
                    Text("🔥")
                        .font(.system(size: 18))
                    
                    Text(String(
                        format: NSLocalizedString("vault.streak", comment: ""),
                        guildMaster.profile.currentStreak
                    ))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                    
                    Spacer()
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(18)
        .background(settingsCard)
        .onAppear {
            withAnimation(.easeOut(duration: 0.8).delay(0.2)) {
                xpBarWidth = CGFloat(min(xpProgress, 1.0))
            }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                emojiPulse = 1.08
            }
        }
    }
}

// MARK: - 2) Stats Overview Card

private struct StatsOverviewCard: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 18))
                    .foregroundColor(.sovereignGold)
                
                Text("Vault Statistics")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Spacer()
                
                Button {
                    guildMaster.isStatsSheetOpen = true
                } label: {
                    Text("See All")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.sovereignGold)
                }
            }
            
            // 4 stats in 2x2 grid
            LazyVGrid(columns: columns, spacing: 12) {
                StatCard(
                    icon: "list.bullet",
                    value: "\(guildMaster.lifetimeStats.totalEntriesLogged)",
                    label: NSLocalizedString("guild.stats.totalLogged", comment: "")
                )
                StatCard(
                    icon: "flame.fill",
                    value: "\(guildMaster.lifetimeStats.longestStreak)",
                    label: NSLocalizedString("guild.stats.longestStreak", comment: "")
                )
                StatCard(
                    icon: "star.fill",
                    value: guildMaster.lifetimeStats.topGuildName ?? "—",
                    label: NSLocalizedString("guild.stats.topGuild", comment: "")
                )
                StatCard(
                    icon: "calendar",
                    value: "\(guildMaster.lifetimeStats.totalEpochs)",
                    label: "Periods Completed"
                )
            }
        }
        .padding(18)
        .background(settingsCard)
    }
}

private struct StatCard: View {
    let icon: String
    let value: String
    let label: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(.sovereignGold)
            
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            Text(label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.silverScript)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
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

// MARK: - 3) Privacy Section

private struct PrivacySection: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "lock.shield.fill")
                    .foregroundColor(.sovereignGold)
                
                Text(NSLocalizedString("guild.privacy", comment: ""))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
            
            // Hide amounts toggle
            SettingsToggleRow(
                icon: "eye.slash.fill",
                title: NSLocalizedString("guild.hideAmounts", comment: ""),
                subtitle: "Replace all values with •••",
                isOn: Binding(
                    get: { guildMaster.hideTreasures },
                    set: { _ in guildMaster.toggleHideTreasures() }
                )
            )
            
            Divider().background(Color.titaniumEdge.opacity(0.2)).padding(.leading, 56)
            
            // App switcher shield
            SettingsToggleRow(
                icon: "rectangle.on.rectangle.slash.fill",
                title: NSLocalizedString("guild.shieldSwitcher", comment: ""),
                subtitle: "Show privacy screen in app switcher",
                isOn: Binding(
                    get: { guildMaster.shieldInSwitcher },
                    set: { _ in guildMaster.toggleShieldSwitcher() }
                )
            )
            .padding(.bottom, 4)
        }
        .background(settingsCard)
    }
}

private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    
    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(.silverScript)
                    .frame(width: 26)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.platinumInk)
                    
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
            }
        }
        .tint(.emeraldProfit)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }
}

// MARK: - 4) Category Management Row

private struct CategoryManagementRow: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    var body: some View {
        SettingsActionCard(
            icon: "folder.fill",
            iconColor: .dustyDoubloon,
            title: NSLocalizedString("guild.categories", comment: ""),
            subtitle: "\(guildMaster.managedGuilds.count) categories configured",
            trailingText: nil
        ) {
            guildMaster.isGuildManagerOpen = true
        }
    }
}

// MARK: - 5) Mandatory Bills Row

private struct MandatoryBillsRow: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    var body: some View {
        SettingsActionCard(
            icon: "repeat.circle.fill",
            iconColor: .amberAlert,
            title: NSLocalizedString("guild.mandatoryBills", comment: ""),
            subtitle: "\(guildMaster.managedTithes.count) recurring bills",
            trailingText: nil
        ) {
            guildMaster.isTitheManagerOpen = true
        }
    }
}

// MARK: - 6) Export & Share Section

private struct ExportShareSection: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "square.and.arrow.up.fill")
                    .foregroundColor(.sovereignGold)
                
                Text("Data & Sharing")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
            
            // Export
            SettingsButtonRow(
                icon: "doc.text.fill",
                title: NSLocalizedString("guild.export", comment: ""),
                subtitle: "Export transactions as CSV or JSON"
            ) {
                guildMaster.isExportSheetOpen = true
            }
            
            Divider().background(Color.titaniumEdge.opacity(0.2)).padding(.leading, 56)
            
            // Share progress
            SettingsButtonRow(
                icon: "person.2.fill",
                title: NSLocalizedString("guild.share", comment: ""),
                subtitle: "Share your guardian stats with friends"
            ) {
                let text = guildMaster.generateShareText()
                guildMaster.exportedFileURL = writeTextToTemp(text)
                guildMaster.isShareSheetOpen = true
            }
            .padding(.bottom, 4)
        }
        .background(settingsCard)
    }
}

private func writeTextToTemp(_ text: String) -> URL? {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("BudgetFirst_Stats.txt")
    try? text.write(to: url, atomically: true, encoding: .utf8)
    return url
}

// MARK: - 7) Danger Zone

private struct DangerZoneSection: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.rubyDebt)
                
                Text("Danger Zone")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.rubyDebt)
                
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
            
            Button {
                guildMaster.isResetConfirmOpen = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.rubyDebt)
                        .frame(width: 26)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(NSLocalizedString("guild.resetAll", comment: ""))
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundColor(.rubyDebt)
                        
                        Text("Permanently delete all vault data")
                            .font(.system(size: 12, weight: .regular, design: .rounded))
                            .foregroundColor(.pewterNote)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.pewterNote)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 4)
        }
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.rubyDebt.opacity(0.2), lineWidth: 0.5)
                )
        )
    }
}

// MARK: - Reusable Settings Action Card

private struct SettingsActionCard: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let trailingText: String?
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(iconColor.opacity(0.12))
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: icon)
                        .font(.system(size: 16))
                        .foregroundColor(iconColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.platinumInk)
                    
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
                
                Spacer()
                
                if let text = trailingText {
                    Text(text)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.silverScript)
                }
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.pewterNote)
            }
            .padding(16)
            .background(settingsCard)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Reusable Settings Button Row

private struct SettingsButtonRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(.silverScript)
                    .frame(width: 26)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.platinumInk)
                    
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.pewterNote)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Avatar Picker Sheet

private struct AvatarPickerSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @Environment(\.dismiss) private var dismiss
    
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 6)
    private let sectionTitles = ["Guardians", "Finance", "Elements", "Animals", "Creative"]
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Current avatar preview
                        ZStack {
                            Circle()
                                .fill(Color.glowForge)
                                .frame(width: 80, height: 80)
                            
                            Text(guildMaster.profile.playerEmoji)
                                .font(.system(size: 40))
                        }
                        .padding(.top, 12)
                        
                        // Emoji grid sections
                        ForEach(0..<AvatarEmojiPack.collection.count, id: \.self) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(sectionTitles[section])
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(.silverScript)
                                    .padding(.horizontal, 4)
                                
                                LazyVGrid(columns: columns, spacing: 12) {
                                    ForEach(AvatarEmojiPack.collection[section], id: \.self) { emoji in
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.15)) {
                                                guildMaster.selectAvatar(emoji)
                                            }
                                        } label: {
                                            ZStack {
                                                Circle()
                                                    .fill(
                                                        guildMaster.profile.playerEmoji == emoji
                                                            ? Color.sovereignGold
                                                            : Color.steelLedger
                                                    )
                                                    .frame(width: 48, height: 48)
                                                
                                                Text(emoji)
                                                    .font(.system(size: 24))
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        
                        Spacer().frame(height: 20)
                    }
                }
            }
            .navigationTitle(NSLocalizedString("guild.avatar", comment: ""))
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

// MARK: - Alias Editor Sheet

private struct AliasEditorSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                VStack(spacing: 20) {
                    Spacer().frame(height: 16)
                    
                    Text(NSLocalizedString("guild.alias", comment: ""))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.silverScript)
                    
                    TextField("Guardian", text: $guildMaster.aliasText)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .multilineTextAlignment(.center)
                        .focused($isFocused)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isFocused ? Color.sovereignGold : Color.titaniumEdge, lineWidth: 1)
                        )
                        .padding(.horizontal, 32)
                    
                    Spacer()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) {
                        dismiss()
                    }
                    .foregroundColor(.silverScript)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(NSLocalizedString("common.save", comment: "")) {
                        guildMaster.sealAlias()
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    isFocused = true
                }
            }
        }
    }
}

// MARK: - Full Stats Sheet

private struct FullStatsSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 14) {
                        Spacer().frame(height: 8)
                        
                        StatDetailRow(icon: "list.bullet",   label: "Total Entries",       value: "\(guildMaster.lifetimeStats.totalEntriesLogged)")
                        StatDetailRow(icon: "calendar",       label: "Periods Completed",   value: "\(guildMaster.lifetimeStats.totalEpochs)")
                        StatDetailRow(icon: "flame.fill",     label: "Longest Streak",      value: "\(guildMaster.lifetimeStats.longestStreak) days")
                        StatDetailRow(icon: "clock.fill",     label: "Days Tracked",        value: "\(guildMaster.lifetimeStats.totalDaysTracked)")
                        
                        if let topGuild = guildMaster.lifetimeStats.topGuildName {
                            StatDetailRow(icon: "star.fill", label: "Top Category", value: topGuild)
                        }
                        
                        if let avgMonthly = guildMaster.lifetimeStats.averageMonthlySpend {
                            let formatter = NumberFormatter()
                            let _ = formatter.numberStyle = .currency
                            let _ = formatter.maximumFractionDigits = 0
                            StatDetailRow(
                                icon: "chart.bar.fill",
                                label: "Avg Period Spend",
                                value: formatter.string(from: avgMonthly as NSDecimalNumber) ?? "\(avgMonthly)"
                            )
                        }
                        
                        Divider().background(Color.titaniumEdge.opacity(0.3)).padding(.horizontal, 16)
                        
                        StatDetailRow(icon: "cube.fill", label: "Inflation Items",  value: "\(guildMaster.lifetimeStats.totalInflationItems)")
                        StatDetailRow(icon: "tag.fill",  label: "Price Entries",     value: "\(guildMaster.lifetimeStats.totalPriceStamps)")
                        
                        // Rank & XP
                        Divider().background(Color.titaniumEdge.opacity(0.3)).padding(.horizontal, 16)
                        
                        StatDetailRow(
                            icon: guildMaster.profile.guardianRank.emblemIcon,
                            label: NSLocalizedString("guild.guardianRank", comment: ""),
                            value: guildMaster.profile.guardianRank.displayTitle
                        )
                        StatDetailRow(icon: "sparkles", label: NSLocalizedString("guild.xpTotal", comment: ""), value: "\(guildMaster.profile.totalXP)")
                        
                        Spacer().frame(height: 20)
                    }
                }
            }
            .navigationTitle("Vault Statistics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(NSLocalizedString("common.done", comment: "")) { dismiss() }
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.sovereignGold)
                }
            }
        }
    }
}

private struct StatDetailRow: View {
    let icon: String
    let label: String
    let value: String
    
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.sovereignGold)
                .frame(width: 28)
            
            Text(label)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundColor(.silverScript)
            
            Spacer()
            
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

// MARK: - Guild Manager Sheet

private struct GuildManagerSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(guildMaster.managedGuilds) { guild in
                            GuildManagerRow(guild: guild, guildMaster: guildMaster)
                        }
                        Spacer().frame(height: 20)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .navigationTitle(NSLocalizedString("guild.categories", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("common.done", comment: "")) { dismiss() }
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.silverScript)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        guildMaster.beginNewGuild()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.sovereignGold)
                    }
                }
            }
            .sheet(isPresented: $guildMaster.isAddGuildSheetOpen) {
                AddGuildSheet(guildMaster: guildMaster)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .alert("Delete Category?", isPresented: Binding(
                get: { guildMaster.guildToDelete != nil },
                set: { if !$0 { guildMaster.guildToDelete = nil } }
            )) {
                Button("Cancel", role: .cancel) {
                    guildMaster.guildToDelete = nil
                }
                Button("Delete", role: .destructive) {
                    guildMaster.confirmDeleteGuild()
                }
            } message: {
                Text("This category will be removed. Its transactions will appear as Uncategorized.")
            }
        }
    }
}

// MARK: - Add Guild Sheet

private struct AddGuildSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @FocusState private var titleFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer().frame(height: 8)
                        
                        // Category name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Category Name")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            TextField("e.g. Pets, Education, Travel", text: $guildMaster.guildDraft.guildTitle)
                                .font(.system(size: 17, weight: .medium, design: .rounded))
                                .foregroundColor(.platinumInk)
                                .focused($titleFocused)
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(titleFocused ? Color.sovereignGold : Color.titaniumEdge, lineWidth: 1)
                                )
                        }
                        .padding(.horizontal, 20)
                        
                        // Icon picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Icon")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6),
                                spacing: 10
                            ) {
                                ForEach(GuildDraft.availableIcons, id: \.self) { icon in
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.15)) {
                                            guildMaster.guildDraft.selectedIcon = icon
                                        }
                                    } label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(
                                                    guildMaster.guildDraft.selectedIcon == icon
                                                        ? Color.sovereignGold
                                                        : Color.steelLedger
                                                )
                                                .frame(width: 44, height: 44)
                                            
                                            Image(systemName: icon)
                                                .font(.system(size: 18))
                                                .foregroundColor(
                                                    guildMaster.guildDraft.selectedIcon == icon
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
            .navigationTitle("New Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) {
                        guildMaster.guildDraft.reset()
                        guildMaster.isAddGuildSheetOpen = false
                    }
                    .foregroundColor(.silverScript)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        guildMaster.sealGuild()
                    } label: {
                        Text(NSLocalizedString("common.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                guildMaster.guildDraft.isValid ? .sovereignGold : .pewterNote
                            )
                    }
                    .disabled(!guildMaster.guildDraft.isValid)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    titleFocused = true
                }
            }
        }
    }
}

private struct GuildManagerRow: View {
    let guild: ManagedGuildRow
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    @State private var editTitle: String = ""
    @State private var isEditing = false
    
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                // Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(guild.isCloaked ? Color.steelLedger : Color.sovereignGold.opacity(0.12))
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: guild.emblemIcon)
                        .font(.system(size: 16))
                        .foregroundColor(guild.isCloaked ? .pewterNote : .sovereignGold)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    if isEditing {
                        TextField(guild.guildTitle, text: $editTitle, onCommit: {
                            guildMaster.renameGuild(guild.id, newTitle: editTitle)
                            isEditing = false
                        })
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .textFieldStyle(.plain)
                    } else {
                        Text(guild.guildTitle)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(guild.isCloaked ? .pewterNote : .platinumInk)
                            .strikethrough(guild.isCloaked)
                    }
                    
                    Text("\(guild.transactionCount) entries")
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
                
                Spacer()
                
                // Status badges
                HStack(spacing: 6) {
                    if guild.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.sovereignGold)
                    }
                    if guild.isPatrolled {
                        Image(systemName: "scope")
                            .font(.system(size: 11))
                            .foregroundColor(.amberAlert)
                    }
                }
            }
            
            // Action buttons
            HStack(spacing: 8) {
                GuildActionChip(label: guild.isPinned ? "Unpin" : "Pin",
                                icon: guild.isPinned ? "pin.slash.fill" : "pin.fill",
                                isActive: guild.isPinned) {
                    guildMaster.toggleGuildPinned(guild.id)
                }
                
                GuildActionChip(label: guild.isPatrolled ? "Unwatch" : "Watch",
                                icon: "scope",
                                isActive: guild.isPatrolled) {
                    guildMaster.toggleGuildPatrolled(guild.id)
                }
                
                GuildActionChip(label: guild.isCloaked ? "Show" : "Hide",
                                icon: guild.isCloaked ? "eye" : "eye.slash",
                                isActive: false) {
                    guildMaster.toggleGuildCloaked(guild.id)
                }
                
                if !guild.isAncient {
                    GuildActionChip(label: "Rename", icon: "pencil", isActive: false) {
                        editTitle = guild.guildTitle
                        isEditing = true
                    }
                }
                
                Spacer()
            }
        }
        .padding(14)
        .contentShape(Rectangle())
        .contextMenu {
            if !guild.isAncient {
                Button(role: .destructive) {
                    guildMaster.requestDeleteGuild(guild.id)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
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

private struct GuildActionChip: View {
    let label: String
    let icon: String
    let isActive: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
            }
            .foregroundColor(isActive ? .obsidianVault : .silverScript)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(isActive ? Color.sovereignGold : Color.steelLedger)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tithe Manager Sheet

private struct TitheManagerSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                if guildMaster.managedTithes.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "repeat.circle")
                            .font(.system(size: 44))
                            .foregroundColor(.pewterNote)
                        
                        Text("No mandatory bills yet.\nTap + to add one.")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundColor(.silverScript)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(guildMaster.managedTithes) { tithe in
                                TitheRow(tithe: tithe, guildMaster: guildMaster)
                            }
                            Spacer().frame(height: 20)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                    }
                }
            }
            .navigationTitle(NSLocalizedString("guild.mandatoryBills", comment: ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("common.done", comment: "")) { dismiss() }
                        .foregroundColor(.silverScript)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        guildMaster.beginNewTithe()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.sovereignGold)
                    }
                }
            }
            .sheet(isPresented: $guildMaster.isTitheEditorOpen) {
                TitheEditorSheet(guildMaster: guildMaster)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
        }
    }
}

private struct TitheRow: View {
    let tithe: ManagedTitheRow
    @ObservedObject var guildMaster: GuildSettingsViewModel
    
    private var amountFormatted: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.maximumFractionDigits = 0
        return formatter.string(from: tithe.tithedAmount as NSDecimalNumber) ?? "\(tithe.tithedAmount)"
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Guild icon
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.amberAlert.opacity(0.12))
                    .frame(width: 36, height: 36)
                
                Image(systemName: tithe.guildIcon)
                    .font(.system(size: 15))
                    .foregroundColor(.amberAlert)
            }
            
            VStack(alignment: .leading, spacing: 3) {
                Text(tithe.titheTitle)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                HStack(spacing: 6) {
                    Text("Due day \(tithe.dueDay)")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.pewterNote)
                    
                    Text("·")
                        .foregroundColor(.pewterNote)
                    
                    Text(tithe.guildTitle)
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
            }
            
            Spacer()
            
            Text(amountFormatted)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.amberAlert)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.titaniumEdge.opacity(0.3), lineWidth: 0.5)
                )
        )
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                guildMaster.beginEditTithe(tithe)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            
            Button(role: .destructive) {
                guildMaster.banishTithe(id: tithe.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - Tithe Editor Sheet

private struct TitheEditorSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @FocusState private var titleFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    private var isNew: Bool { guildMaster.titheDraft.titheID == nil }
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer().frame(height: 8)
                        
                        // Title
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Bill Name")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            TextField("e.g. Netflix, Rent, Insurance", text: $guildMaster.titheDraft.titheTitle)
                                .font(.system(size: 17, weight: .medium, design: .rounded))
                                .foregroundColor(.platinumInk)
                                .focused($titleFocused)
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(titleFocused ? Color.sovereignGold : Color.titaniumEdge, lineWidth: 1)
                                )
                        }
                        .padding(.horizontal, 20)
                        
                        // Amount
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Amount")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            HStack {
                                Image(systemName: "dollarsign.circle")
                                    .foregroundColor(.sovereignGold)
                                
                                TextField("0", text: $guildMaster.titheDraft.amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 22, weight: .bold, design: .rounded))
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
                        
                        // Due day picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Due Day of Month")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            Picker("Day", selection: $guildMaster.titheDraft.dueDay) {
                                ForEach(1...28, id: \.self) { day in
                                    Text("\(day)").tag(day)
                                }
                            }
                            .pickerStyle(.wheel)
                            .frame(height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.ironSafe))
                        }
                        .padding(.horizontal, 20)
                        
                        // Category
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Category")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 110), spacing: 10)],
                                spacing: 10
                            ) {
                                ForEach(guildMaster.availableGuilds) { guild in
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.15)) {
                                            guildMaster.titheDraft.guildID = guild.id
                                        }
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: guild.icon).font(.system(size: 15))
                                            Text(guild.title)
                                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                                .lineLimit(1)
                                        }
                                        .foregroundColor(
                                            guildMaster.titheDraft.guildID == guild.id
                                                ? .obsidianVault : .silverScript
                                        )
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 11)
                                        .frame(maxWidth: .infinity)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(guildMaster.titheDraft.guildID == guild.id
                                                      ? Color.sovereignGold : Color.steelLedger)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        
                        // Enforced toggle
                        Toggle(isOn: $guildMaster.titheDraft.isEnforced) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Enforced")
                                    .font(.system(size: 15, weight: .medium, design: .rounded))
                                    .foregroundColor(.platinumInk)
                                Text("Auto-include in spending calculations")
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundColor(.pewterNote)
                            }
                        }
                        .tint(.emeraldProfit)
                        .padding(.horizontal, 20)
                        
                        Spacer().frame(height: 20)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(isNew ? "New Bill" : "Edit Bill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) {
                        guildMaster.titheDraft.reset()
                        dismiss()
                    }
                    .foregroundColor(.silverScript)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        guildMaster.sealTithe()
                    } label: {
                        Text(NSLocalizedString("common.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                guildMaster.titheDraft.isValid ? .sovereignGold : .pewterNote
                            )
                    }
                    .disabled(!guildMaster.titheDraft.isValid)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    titleFocused = true
                }
            }
        }
    }
}

// MARK: - Export Format Sheet

private struct ExportFormatSheet: View {
    @ObservedObject var guildMaster: GuildSettingsViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                VStack(spacing: 24) {
                    Spacer().frame(height: 16)
                    
                    Text("Choose Export Format")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.platinumInk)
                    
                    HStack(spacing: 16) {
                        ForEach(ScrollExportFormat.allCases) { format in
                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    guildMaster.exportFormat = format
                                }
                            } label: {
                                VStack(spacing: 10) {
                                    Image(systemName: format == .csv ? "tablecells" : "curlybraces")
                                        .font(.system(size: 28))
                                    
                                    Text(format.displayLabel)
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(
                                    guildMaster.exportFormat == format
                                        ? .obsidianVault : .silverScript
                                )
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(guildMaster.exportFormat == format
                                              ? Color.sovereignGold : Color.ironSafe)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(
                                            guildMaster.exportFormat == format
                                                ? Color.clear : Color.titaniumEdge,
                                            lineWidth: 1
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 24)
                    
                    Button {
                        guildMaster.generateExport()
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                            Text("Export Now")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.obsidianVault)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(LinearGradient.treasureSheen)
                        .clipShape(Capsule())
                    }
                    .padding(.horizontal, 24)
                    
                    Spacer()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(NSLocalizedString("expense.cancel", comment: "")) { dismiss() }
                        .foregroundColor(.silverScript)
                }
            }
        }
    }
}

// MARK: - UIKit Share Sheet Bridge

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Shared Card Background

private var settingsCard: some View {
    RoundedRectangle(cornerRadius: 14)
        .fill(Color.ironSafe)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.titaniumEdge.opacity(0.4), lineWidth: 0.5)
        )
}

// MARK: - Preview

#if DEBUG
struct GuildSettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            GuildSettingsView()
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

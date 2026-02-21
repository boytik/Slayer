//
//  TreasureDashboardView.swift
//  BudgetFirst
//
//  The Vault Dashboard — main screen showing balance, forecast,
//  risk guilds, 7-day diagnostic progress, XP & streak,
//  quick expense entry. Dark theme, gold/green accents.
//  Keyboard-adaptive, iOS 16+.
//

import SwiftUI
import CoreData

// MARK: - Treasure Dashboard View

struct TreasureDashboardView: View {
    
    @Environment(\.managedObjectContext) private var vaultContext
    @StateObject private var keeper: TreasureDashboardViewModel
    
    // Custom init to inject context
    init() {
        let context = GoldVaultContainer.shared.mainLedger
        _keeper = StateObject(wrappedValue: TreasureDashboardViewModel(context: context))
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.obsidianVault.ignoresSafeArea()
            
            switch keeper.vaultState {
            case .idle, .loading:
                VaultShimmerPlaceholder()
                
            case .empty:
                VaultEmptyState()
                
            case .error(let message):
                VaultErrorState(message: message) {
                    keeper.summonVaultData()
                }
                
            case .loaded(let snapshot):
                dashboardScroll(snapshot: snapshot)
            }
            
            // XP Toast overlay
            if keeper.showXPToast {
                XPToastBanner(xpEarned: keeper.xpJustEarned)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(100)
            }
        }
        .navigationTitle(NSLocalizedString("vault.title", comment: ""))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                vaultMenuButton
            }
        }
        .sheet(isPresented: $keeper.isExpenseSheetOpen) {
            CoinFlowEntrySheet(keeper: keeper)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $keeper.isIncomeSheetOpen) {
            IncomeEntrySheet(keeper: keeper)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            keeper.summonVaultData()
        }
    }
    
    // MARK: - Dashboard Scroll Content
    
    private func dashboardScroll(snapshot: VaultDashboardSnapshot) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
                
                // 1) Guardian rank & XP bar
                GuardianBadgeCard(snapshot: snapshot, keeper: keeper)
                
                // 2) Diagnostic mode banner (if active)
                if snapshot.isDiagnosticMode, let day = snapshot.diagnosticDay {
                    DiagnosticBanner(day: day)
                }
                
                // 3) Balance fortress card
                BalanceFortressCard(snapshot: snapshot, keeper: keeper)
                
                // 4) Forecast oracle
                ForecastOracleCard(snapshot: snapshot, keeper: keeper)
                
                // 5) Daily limit gauge
                DailyLimitGauge(snapshot: snapshot, keeper: keeper)
                
                // 6) Risk guilds (top 3)
                if !snapshot.riskGuilds.isEmpty {
                    RiskGuildSection(guilds: snapshot.riskGuilds, keeper: keeper)
                }
                
                // 7) Streak flame
                if snapshot.streakDays > 0 {
                    StreakFlameCard(streak: snapshot.streakDays)
                }
                
                // Bottom padding for FAB
                Spacer().frame(height: 90)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .overlay(alignment: .bottom) {
            // Floating "Log Expense" button
            LogExpenseFAB {
                keeper.expenseDraft.reset()
                keeper.isExpenseSheetOpen = true
            }
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Menu Button
    
    private var vaultMenuButton: some View {
        Menu {
            Button {
                keeper.isIncomeSheetOpen = true
            } label: {
                Label(NSLocalizedString("vault.addIncome", comment: ""),
                      systemImage: "plus.circle")
            }
            
            Button {
                keeper.toggleTreasureVisibility()
            } label: {
                Label(
                    keeper.hideTreasures ? "Show Values" : "Hide Values",
                    systemImage: keeper.hideTreasures ? "eye" : "eye.slash"
                )
            }
            
            Button(role: .destructive) {
                keeper.summonVaultData()
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Color.silverScript)
        }
    }
}

// MARK: - 1) Guardian Badge Card

private struct GuardianBadgeCard: View {
    let snapshot: VaultDashboardSnapshot
    @ObservedObject var keeper: TreasureDashboardViewModel
    
    @State private var xpBarWidth: CGFloat = 0
    
    private var xpProgress: Double {
        let current = snapshot.totalXP
        let currentThreshold = snapshot.guardianRank.xpThreshold
        let nextThreshold = snapshot.guardianRank.nextRank?.xpThreshold ?? 10000
        let range = nextThreshold - currentThreshold
        guard range > 0 else { return 1.0 }
        return Double(current - currentThreshold) / Double(range)
    }
    
    var body: some View {
        HStack(spacing: 14) {
            // Rank emblem
            ZStack {
                Circle()
                    .fill(Color.glowForge)
                    .frame(width: 50, height: 50)
                
                Image(systemName: snapshot.guardianRank.emblemIcon)
                    .font(.system(size: 22))
                    .foregroundStyle(LinearGradient.treasureSheen)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(snapshot.guardianRank.displayTitle)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.platinumInk)
                    
                    Spacer()
                    
                    Text("\(snapshot.totalXP) XP")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.sovereignGold)
                }
                
                // XP progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.steelLedger)
                        
                        Capsule()
                            .fill(LinearGradient.treasureSheen)
                            .frame(width: geo.size.width * xpBarWidth)
                    }
                }
                .frame(height: 6)
                .clipShape(Capsule())
                .onAppear {
                    withAnimation(.easeOut(duration: 0.8).delay(0.3)) {
                        xpBarWidth = CGFloat(min(xpProgress, 1.0))
                    }
                }
                
                if let next = snapshot.guardianRank.nextRank {
                    Text("Next: \(next.displayTitle) at \(next.xpThreshold) XP")
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
            }
        }
        .padding(16)
        .background(vaultCard)
    }
}

// MARK: - 2) Diagnostic Banner

private struct DiagnosticBanner: View {
    let day: Int
    
    @State private var progressDots: Int = 0
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "waveform.path.ecg")
                    .foregroundColor(.sovereignGold)
                
                Text(NSLocalizedString("vault.diagnostic", comment: ""))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                
                Spacer()
                
                Text(String(format: NSLocalizedString("vault.dayOf7", comment: ""), day))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.platinumInk)
            }
            
            // 7-day dots
            HStack(spacing: 8) {
                ForEach(1...7, id: \.self) { d in
                    Circle()
                        .fill(d <= progressDots
                              ? Color.sovereignGold
                              : Color.steelLedger)
                        .frame(width: 12, height: 12)
                        .overlay(
                            d <= progressDots
                            ? Image(systemName: "checkmark")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundColor(.obsidianVault)
                            : nil
                        )
                }
                
                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.sovereignGold.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.sovereignGold.opacity(0.25), lineWidth: 1)
                )
        )
        .onAppear {
            for i in 1...day {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        progressDots = i
                    }
                }
            }
        }
    }
}

// MARK: - 3) Balance Fortress Card

private struct BalanceFortressCard: View {
    let snapshot: VaultDashboardSnapshot
    @ObservedObject var keeper: TreasureDashboardViewModel
    
    @State private var balanceAppeared = false
    
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(NSLocalizedString("vault.balance", comment: ""))
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.silverScript)
                Spacer()
                
                Text(String(
                    format: NSLocalizedString("vault.daysLeft", comment: ""),
                    snapshot.forecast.daysRemaining
                ))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.pewterNote)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.steelLedger))
            }
            
            // Big balance number
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(keeper.formatTreasure(
                    snapshot.remainingBalance,
                    currency: snapshot.currencyRune
                ))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundColor(
                    snapshot.remainingBalance >= 0
                        ? .platinumInk
                        : .rubyDebt
                )
                .scaleEffect(balanceAppeared ? 1.0 : 0.8)
                .opacity(balanceAppeared ? 1.0 : 0)
                
                Spacer()
            }
            
            // Income vs Spent bar (total available = incomeBounty + totalIncome)
            VStack(spacing: 6) {
                GeometryReader { geo in
                    let totalAvailable = snapshot.incomeBounty + snapshot.totalIncome
                    let spentFraction = totalAvailable > 0
                        ? CGFloat((snapshot.totalSpent as NSDecimalNumber).doubleValue
                                  / (totalAvailable as NSDecimalNumber).doubleValue)
                        : 0
                    
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.steelLedger)
                        
                        Capsule()
                            .fill(
                                spentFraction > 0.85
                                    ? LinearGradient.debtFlame
                                    : spentFraction > 0.6
                                        ? LinearGradient.cautionBand
                                        : LinearGradient.prosperityFlow
                            )
                            .frame(width: geo.size.width * min(spentFraction, 1.0))
                            .animation(.easeOut(duration: 0.8), value: spentFraction)
                    }
                }
                .frame(height: 8)
                .clipShape(Capsule())
                
                HStack {
                    Text("Spent: \(keeper.formatTreasure(snapshot.totalSpent, currency: snapshot.currencyRune))")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.silverScript)
                    
                    Spacer()
                    
                    Text("of \(keeper.formatTreasure(snapshot.incomeBounty + snapshot.totalIncome, currency: snapshot.currencyRune))")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
                if snapshot.totalIncome > 0 {
                    HStack {
                        Text("+\(keeper.formatTreasure(snapshot.totalIncome, currency: snapshot.currencyRune)) from extra income")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.emeraldProfit)
                        Spacer()
                    }
                }
            }
        }
        .padding(18)
        .background(vaultCard)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.15)) {
                balanceAppeared = true
            }
        }
    }
}

// MARK: - 4) Forecast Oracle Card

private struct ForecastOracleCard: View {
    let snapshot: VaultDashboardSnapshot
    @ObservedObject var keeper: TreasureDashboardViewModel
    
    @State private var selectedScenario = 0  // 0=current, 1=optimistic, 2=pessimistic
    
    private var scenarioBalance: Decimal {
        switch selectedScenario {
        case 1: return snapshot.forecast.optimisticBalance
        case 2: return snapshot.forecast.pessimisticBalance
        default: return snapshot.forecast.currentPaceBalance
        }
    }
    
    private var scenarioColor: Color {
        if scenarioBalance > 0 {
            return selectedScenario == 1 ? .emeraldProfit : .sovereignGold
        }
        return .rubyDebt
    }
    
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .foregroundColor(.sovereignGold)
                
                Text(NSLocalizedString("vault.forecast", comment: ""))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Spacer()
            }
            
            // Scenario picker
            Picker("Scenario", selection: $selectedScenario) {
                Text(NSLocalizedString("vault.scenario.current", comment: "")).tag(0)
                Text(NSLocalizedString("vault.scenario.optimistic", comment: "")).tag(1)
                Text(NSLocalizedString("vault.scenario.pessimistic", comment: "")).tag(2)
            }
            .pickerStyle(.segmented)
            
            // Forecast value
            Text(keeper.formatTreasure(scenarioBalance, currency: snapshot.currencyRune))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundColor(scenarioColor)
                .animation(.easeInOut(duration: 0.3), value: selectedScenario)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            // Zero date warning
            if let zeroDate = snapshot.forecast.zeroFundsDate {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.amberAlert)
                    
                    let formatter = DateFormatter()
                    let _ = formatter.dateStyle = .medium
                    Text(String(
                        format: NSLocalizedString("vault.zeroDate", comment: ""),
                        formatter.string(from: zeroDate)
                    ))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.amberAlert)
                    
                    Spacer()
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.amberAlert.opacity(0.10))
                )
            }
            
            // Explanations
            if !snapshot.forecast.explanations.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(snapshot.forecast.explanations, id: \.self) { line in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(Color.sovereignGold)
                                .frame(width: 5, height: 5)
                                .offset(y: 6)
                            
                            Text(line)
                                .font(.system(size: 14, weight: .regular, design: .rounded))
                                .foregroundColor(.silverScript)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(vaultCard)
    }
}

// MARK: - 5) Daily Limit Gauge

private struct DailyLimitGauge: View {
    let snapshot: VaultDashboardSnapshot
    @ObservedObject var keeper: TreasureDashboardViewModel
    
    @State private var gaugeProgress: CGFloat = 0
    
    private var todaySpent: Decimal {
        snapshot.todaySpent
    }
    
    private var limitFraction: CGFloat {
        guard snapshot.dailyLimit > 0 else { return 0 }
        return CGFloat(
            (todaySpent as NSDecimalNumber).doubleValue
            / (snapshot.dailyLimit as NSDecimalNumber).doubleValue
        )
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Circular gauge
            ZStack {
                Circle()
                    .stroke(Color.steelLedger, lineWidth: 6)
                    .frame(width: 56, height: 56)
                
                Circle()
                    .trim(from: 0, to: gaugeProgress)
                    .stroke(
                        limitFraction > 1.0
                            ? Color.rubyDebt
                            : limitFraction > 0.7
                                ? Color.amberAlert
                                : Color.emeraldProfit,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .frame(width: 56, height: 56)
                    .rotationEffect(.degrees(-90))
                
                Text("\(Int(min(limitFraction, 1.0) * 100))%")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(NSLocalizedString("vault.dailyLimit", comment: ""))
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.silverScript)
                
                Text(keeper.formatTreasure(snapshot.dailyLimit, currency: snapshot.currencyRune))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Text("per day to stay on track")
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundColor(.pewterNote)
            }
            
            Spacer()
        }
        .padding(16)
        .background(vaultCard)
        .onAppear {
            withAnimation(.easeOut(duration: 1.0).delay(0.3)) {
                gaugeProgress = min(limitFraction, 1.0)
            }
        }
    }
}

// MARK: - 6) Risk Guild Section

private struct RiskGuildSection: View {
    let guilds: [RiskGuildReport]
    @ObservedObject var keeper: TreasureDashboardViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "scope")
                    .foregroundColor(.amberAlert)
                
                Text(NSLocalizedString("vault.riskCategories", comment: ""))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Spacer()
            }
            
            ForEach(guilds) { guild in
                RiskGuildRow(guild: guild, keeper: keeper)
            }
        }
        .padding(18)
        .background(vaultCard)
    }
}

private struct RiskGuildRow: View {
    let guild: RiskGuildReport
    @ObservedObject var keeper: TreasureDashboardViewModel
    
    @State private var barWidth: CGFloat = 0
    
    private var fillFraction: CGFloat {
        guard guild.expectedByNow > 0 else { return 0 }
        return min(
            CGFloat(
                (guild.spentAmount as NSDecimalNumber).doubleValue
                / (guild.expectedByNow as NSDecimalNumber).doubleValue
            ),
            1.5
        ) / 1.5
    }
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                // Guild icon
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(guild.riskTier.accentColor.opacity(0.12))
                        .frame(width: 34, height: 34)
                    
                    Image(systemName: guild.emblemIcon)
                        .font(.system(size: 15))
                        .foregroundColor(guild.riskTier.accentColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(guild.guildTitle)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.platinumInk)
                    
                    Text(guild.reason)
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                        .lineLimit(1)
                }
                
                Spacer()
                
                // Risk badge
                Text(guild.riskTier.displayLabel)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(guild.riskTier.accentColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(guild.riskTier.accentColor.opacity(0.12))
                    )
            }
            
            // Risk progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.steelLedger)
                    
                    Capsule()
                        .fill(guild.riskTier.accentColor)
                        .frame(width: geo.size.width * barWidth)
                }
            }
            .frame(height: 4)
            .clipShape(Capsule())
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.7).delay(0.2)) {
                barWidth = fillFraction
            }
        }
    }
}

// MARK: - 7) Streak Flame Card

private struct StreakFlameCard: View {
    let streak: Int
    
    @State private var flameScale: CGFloat = 0.6
    @State private var flameOpacity: Double = 0
    
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.sovereignGold.opacity(0.10))
                    .frame(width: 46, height: 46)
                
                Text("🔥")
                    .font(.system(size: 24))
                    .scaleEffect(flameScale)
                    .opacity(flameOpacity)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: NSLocalizedString("vault.streak", comment: ""), streak))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                
                Text("Keep logging daily to grow your streak!")
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundColor(.pewterNote)
            }
            
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.sovereignGold.opacity(0.15), lineWidth: 1)
                )
        )
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.5).delay(0.2)) {
                flameScale = 1.0
                flameOpacity = 1.0
            }
        }
    }
}

// MARK: - Floating Action Button

private struct LogExpenseFAB: View {
    let onTap: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                
                Text(NSLocalizedString("vault.addExpense", comment: ""))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
            }
            .foregroundColor(.obsidianVault)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(LinearGradient.treasureSheen)
            .clipShape(Capsule())
            .sovereignShadow(radius: 12)
            .scaleEffect(isPressed ? 0.95 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeInOut(duration: 0.1)) { isPressed = true } }
                .onEnded   { _ in withAnimation(.easeInOut(duration: 0.1)) { isPressed = false } }
        )
    }
}

// MARK: - Expense Entry Sheet

private struct CoinFlowEntrySheet: View {
    @ObservedObject var keeper: TreasureDashboardViewModel
    @FocusState private var isAmountFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer().frame(height: 8)
                        
                        // Amount input
                        VStack(alignment: .leading, spacing: 8) {
                            Text(NSLocalizedString("expense.amount", comment: ""))
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            HStack {
                                Image(systemName: "dollarsign.circle")
                                    .foregroundColor(.sovereignGold)
                                    .font(.system(size: 20))
                                
                                TextField("0", text: $keeper.expenseDraft.amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .foregroundColor(.platinumInk)
                                    .focused($isAmountFocused)
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.ironSafe)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        isAmountFocused ? Color.sovereignGold : Color.titaniumEdge,
                                        lineWidth: 1
                                    )
                            )
                        }
                        .padding(.horizontal, 20)
                        
                        // Guild picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text(NSLocalizedString("expense.category", comment: ""))
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                                .padding(.horizontal, 20)
                            
                            GuildChipGrid(
                                guilds: keeper.quickGuilds,
                                selectedID: keeper.expenseDraft.selectedGuildID
                            ) { guildID in
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    keeper.expenseDraft.selectedGuildID = guildID
                                }
                            }
                        }
                        
                        // Note
                        VStack(alignment: .leading, spacing: 8) {
                            Text(NSLocalizedString("expense.note", comment: ""))
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            TextField("Coffee, groceries…", text: $keeper.expenseDraft.scrollMemo)
                                .font(.system(size: 16, weight: .regular, design: .rounded))
                                .foregroundColor(.platinumInk)
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.ironSafe)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.titaniumEdge, lineWidth: 1)
                                )
                        }
                        .padding(.horizontal, 20)
                        
                        // Date picker
                        DatePicker(
                            "Date",
                            selection: $keeper.expenseDraft.ledgerDate,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .tint(.sovereignGold)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.ironSafe)
                        )
                        .padding(.horizontal, 20)
                        
                        Spacer().frame(height: 20)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(NSLocalizedString("vault.quickAdd", comment: ""))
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
                        keeper.sealExpense()
                    } label: {
                        Text(NSLocalizedString("expense.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                keeper.expenseDraft.isValid
                                    ? .sovereignGold
                                    : .pewterNote
                            )
                    }
                    .disabled(!keeper.expenseDraft.isValid)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    isAmountFocused = true
                }
            }
        }
    }
}

// MARK: - Income Entry Sheet (2.2 Add Income Flow)

private struct IncomeEntrySheet: View {
    @ObservedObject var keeper: TreasureDashboardViewModel
    @FocusState private var isAmountFocused: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.obsidianVault.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        Spacer().frame(height: 8)
                        
                        // Amount input
                        VStack(alignment: .leading, spacing: 8) {
                            Text(NSLocalizedString("income.amount", comment: "Amount"))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            HStack {
                                Image(systemName: "arrow.down.circle")
                                    .foregroundColor(.emeraldProfit)
                                    .font(.system(size: 20))
                                
                                TextField("0", text: $keeper.incomeDraft.amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .foregroundColor(.platinumInk)
                                    .focused($isAmountFocused)
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.ironSafe)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        isAmountFocused ? Color.emeraldProfit : Color.titaniumEdge,
                                        lineWidth: 1
                                    )
                            )
                        }
                        .padding(.horizontal, 20)
                        
                        // Note
                        VStack(alignment: .leading, spacing: 8) {
                            Text(NSLocalizedString("income.note", comment: "Note (bonus, gift, refund…)"))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.silverScript)
                            
                            TextField("Bonus, gift, refund…", text: $keeper.incomeDraft.scrollMemo)
                                .font(.system(size: 15, weight: .regular, design: .rounded))
                                .foregroundColor(.platinumInk)
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.ironSafe)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.titaniumEdge, lineWidth: 1)
                                )
                        }
                        .padding(.horizontal, 20)
                        
                        // Date picker
                        DatePicker(
                            "Date",
                            selection: $keeper.incomeDraft.ledgerDate,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .tint(.sovereignGold)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.ironSafe)
                        )
                        .padding(.horizontal, 20)
                        
                        Spacer().frame(height: 20)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(NSLocalizedString("income.title", comment: "Add Income"))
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
                        keeper.sealIncome()
                    } label: {
                        Text(NSLocalizedString("expense.save", comment: ""))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(
                                keeper.incomeDraft.isValid
                                    ? .emeraldProfit
                                    : .pewterNote
                            )
                    }
                    .disabled(!keeper.incomeDraft.isValid)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    isAmountFocused = true
                }
            }
        }
    }
}

// MARK: - Guild Chip Grid

private struct GuildChipGrid: View {
    let guilds: [GuildQuickPick]
    let selectedID: UUID?
    let onSelect: (UUID) -> Void
    
    private let columns = [
        GridItem(.adaptive(minimum: 100), spacing: 8)
    ]
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(guilds) { guild in
                Button {
                    onSelect(guild.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: guild.icon)
                            .font(.system(size: 13))
                        Text(guild.title)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundColor(
                        selectedID == guild.id ? .obsidianVault : .silverScript
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(selectedID == guild.id
                                  ? Color.sovereignGold
                                  : Color.ironSafe)
                    )
                    .overlay(
                        guild.isPatrolled && selectedID != guild.id
                            ? RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.amberAlert.opacity(0.3), lineWidth: 1)
                            : nil
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - XP Toast Banner

private struct XPToastBanner: View {
    let xpEarned: Int
    
    @State private var scaleEffect: CGFloat = 0.8
    
    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Image(systemName: "star.fill")
                    .foregroundColor(.sovereignGold)
                
                Text(String(format: NSLocalizedString("vault.xpEarned", comment: ""), xpEarned))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Color.ironSafe)
                    .overlay(
                        Capsule()
                            .stroke(Color.sovereignGold.opacity(0.3), lineWidth: 1)
                    )
            )
            .scaleEffect(scaleEffect)
            .sovereignShadow(radius: 8)
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                    scaleEffect = 1.0
                }
            }
            
            Spacer()
        }
        .padding(.top, 8)
    }
}

// MARK: - Empty & Error States

private struct VaultEmptyState: View {
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "building.columns")
                .font(.system(size: 50))
                .foregroundStyle(LinearGradient.treasureSheen)
            
            Text(NSLocalizedString("vault.emptyState", comment: ""))
                .font(.system(size: 18, weight: .medium, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Spacer()
        }
    }
}

private struct VaultErrorState: View {
    let message: String
    let onRetry: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 44))
                .foregroundColor(.rubyDebt)
            
            Text(message)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
            
            Button(NSLocalizedString("common.retry", comment: "")) {
                onRetry()
            }
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundColor(.obsidianVault)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(LinearGradient.treasureSheen)
            .clipShape(Capsule())
            
            Spacer()
        }
    }
}

// MARK: - Shimmer Placeholder

private struct VaultShimmerPlaceholder: View {
    @State private var shimmer = false
    
    var body: some View {
        VStack(spacing: 16) {
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.ironSafe)
                    .frame(height: 100)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                LinearGradient(
                                    colors: [.clear, .white.opacity(0.03), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .offset(x: shimmer ? 300 : -300)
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

private var vaultCard: some View {
    RoundedRectangle(cornerRadius: 14)
        .fill(Color.ironSafe)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.titaniumEdge.opacity(0.4), lineWidth: 0.5)
        )
}

// MARK: - Preview

#if DEBUG
struct TreasureDashboardView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            TreasureDashboardView()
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

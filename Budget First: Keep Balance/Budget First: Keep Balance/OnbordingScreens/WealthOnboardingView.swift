//
//  WealthOnboardingView.swift
//  BudgetFirst
//
//  Onboarding quest — animated slides explaining the app,
//  income setup, risk guild selection, and vault entry.
//  Keyboard-adaptive, iOS 16+ compatible, EN/FR localized.
//

import CoreData
import SwiftUI

// MARK: - Main Onboarding View

struct WealthOnboardingView: View {
    
    let onOnboardingComplete: () -> Void
    
    @StateObject private var questGuide = WealthOnboardingViewModel()
    @Environment(\.managedObjectContext) private var vaultContext
    
    private var chapterBinding: Binding<ScrollChapter> {
        Binding(
            get: { questGuide.currentChapter },
            set: { newValue in
                let oldValue = questGuide.currentChapter
                if newValue.rawValue < oldValue.rawValue {
                    questGuide.currentChapter = newValue
                    return
                }
                if oldValue == .vaultConfig && newValue == .guildPledge && !questGuide.canProceedFromConfig {
                    questGuide.bountyValidationNote = "Enter a valid income amount"
                    return
                }
                if oldValue == .guildPledge && newValue == .finalSeal && !questGuide.canProceedFromPledge {
                    return
                }
                questGuide.bountyValidationNote = nil
                questGuide.currentChapter = newValue
            }
        )
    }
    
    var body: some View {
        ZStack {
            Color.obsidianVault.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Progress rune bar
                EpochProgressBar(fraction: questGuide.currentChapter.progressFraction)
                    .padding(.top, 8)
                    .padding(.horizontal, 24)
                
                // Chapter content
                TabView(selection: chapterBinding) {
                    ForEach(ScrollChapter.allCases, id: \.self) { chapter in
                        chapterContent(for: chapter)
                            .tag(chapter)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.4), value: questGuide.currentChapter)
                
                // Navigation controls
                OnboardingNavControls(questGuide: questGuide) {
                    questGuide.sealInitialVault(context: vaultContext) {
                        onOnboardingComplete()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
    }
    
    // MARK: - Chapter Router
    
    @ViewBuilder
    private func chapterContent(for chapter: ScrollChapter) -> some View {
        switch chapter {
        case .welcomeGate:
            WelcomeGateSlide()
        case .diagnosticPact:
            DiagnosticPactSlide()
        case .inflationMap:
            InflationMapSlide()
        case .rankReveal:
            RankRevealSlide()
        case .vaultConfig:
            VaultConfigSlide(questGuide: questGuide)
        case .guildPledge:
            GuildPledgeSlide(questGuide: questGuide)
        case .finalSeal:
            FinalSealSlide(questGuide: questGuide)
        }
    }
}

// MARK: - Progress Bar

private struct EpochProgressBar: View {
    let fraction: CGFloat
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.steelLedger)
                
                Capsule()
                    .fill(LinearGradient.treasureSheen)
                    .frame(width: geo.size.width * fraction)
                    .animation(.easeInOut(duration: 0.4), value: fraction)
            }
        }
        .frame(height: 4)
    }
}

// MARK: - Navigation Controls

private struct OnboardingNavControls: View {
    
    @ObservedObject var questGuide: WealthOnboardingViewModel
    let onFinalSeal: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Back button
            if !questGuide.isFirstChapter {
                Button {
                    questGuide.retreatChapter()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                    }
                    .foregroundColor(.silverScript)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 20)
                    .background(Color.steelLedger)
                    .clipShape(Capsule())
                }
            }
            
            Spacer()
            
            // Skip (only on info slides, not last info)
            if questGuide.currentChapter.isInfoSlide
                && questGuide.currentChapter != .rankReveal {
                Button {
                    // Skip to vaultConfig
                    while questGuide.currentChapter.isInfoSlide {
                        questGuide.advanceChapter()
                    }
                } label: {
                    Text(NSLocalizedString("onboarding.skip", comment: ""))
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundColor(.pewterNote)
                }
            }
            
            // Primary action button
            primaryButton
        }
        .frame(height: 52)
    }
    
    @ViewBuilder
    private var primaryButton: some View {
        if questGuide.isLastChapter {
            Button {
                onFinalSeal()
            } label: {
                Text(NSLocalizedString("onboarding.start", comment: ""))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.obsidianVault)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 28)
                    .background(LinearGradient.treasureSheen)
                    .clipShape(Capsule())
                    .sovereignShadow(radius: 8)
            }
        } else {
            Button {
                questGuide.advanceChapter()
            } label: {
                HStack(spacing: 4) {
                    Text(NSLocalizedString("onboarding.next", comment: ""))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(.obsidianVault)
                .padding(.vertical, 14)
                .padding(.horizontal, 28)
                .background(canAdvance ? LinearGradient.treasureSheen : LinearGradient.vaultDepth)
                .clipShape(Capsule())
                .opacity(canAdvance ? 1.0 : 0.5)
            }
            .disabled(!canAdvance)
        }
    }
    
    private var canAdvance: Bool {
        switch questGuide.currentChapter {
        case .vaultConfig:
            return questGuide.canProceedFromConfig
        case .guildPledge:
            return questGuide.canProceedFromPledge
        default:
            return true
        }
    }
}

// MARK: - Slide 1: Welcome Gate

private struct WelcomeGateSlide: View {
    
    @State private var shieldScale: CGFloat = 0.4
    @State private var shieldOpacity: Double = 0
    @State private var titleOffset: CGFloat = 30
    @State private var titleOpacity: Double = 0
    @State private var bodyOpacity: Double = 0
    @State private var sparkleRotation: Double = 0
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Animated shield emblem
            ZStack {
                // Rotating sparkle ring
                ForEach(0..<6, id: \.self) { i in
                    Image(systemName: "sparkle")
                        .font(.system(size: 10))
                        .foregroundColor(.sovereignGold.opacity(0.5))
                        .offset(y: -70)
                        .rotationEffect(.degrees(Double(i) * 60 + sparkleRotation))
                }
                
                // Shield glow
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 80))
                    .foregroundStyle(LinearGradient.treasureSheen)
                    .scaleEffect(shieldScale)
                    .opacity(shieldOpacity)
                    .shadow(color: .sovereignGold.opacity(0.3), radius: 20)
                
                // Inner coin
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.obsidianVault)
                    .offset(x: -4, y: 2)
                    .scaleEffect(shieldScale)
                    .opacity(shieldOpacity)
            }
            .frame(height: 160)
            
            Spacer().frame(height: 40)
            
            // Title
            Text(NSLocalizedString("onboarding.welcome.title", comment: ""))
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
                .offset(y: titleOffset)
                .opacity(titleOpacity)
            
            Spacer().frame(height: 16)
            
            // Body
            Text(NSLocalizedString("onboarding.welcome.body", comment: ""))
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 32)
                .opacity(bodyOpacity)
            
            Spacer()
            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.6).delay(0.1)) {
                shieldScale = 1.0
                shieldOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.3)) {
                titleOffset = 0
                titleOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.5)) {
                bodyOpacity = 1.0
            }
            withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
                sparkleRotation = 360
            }
        }
    }
}

// MARK: - Slide 2: Diagnostic Pact (7-Day Mode)

private struct DiagnosticPactSlide: View {
    
    @State private var calendarScale: CGFloat = 0.5
    @State private var calendarOpacity: Double = 0
    @State private var daysRevealed = 0
    @State private var textOpacity: Double = 0
    
    private let weekDays = ["M", "T", "W", "T", "F", "S", "S"]
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // 7-day calendar visual
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.ironSafe)
                    .frame(width: 280, height: 140)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.titaniumEdge, lineWidth: 1)
                    )
                
                VStack(spacing: 12) {
                    // Header
                    Text("7-DAY DIAGNOSTIC")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.sovereignGold)
                        .tracking(1.5)
                    
                    // Day circles
                    HStack(spacing: 14) {
                        ForEach(0..<7, id: \.self) { index in
                            VStack(spacing: 6) {
                                Text(weekDays[index])
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundColor(.pewterNote)
                                
                                ZStack {
                                    Circle()
                                        .fill(index < daysRevealed
                                              ? Color.sovereignGold
                                              : Color.steelLedger)
                                        .frame(width: 26, height: 26)
                                    
                                    if index < daysRevealed {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(.obsidianVault)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scaleEffect(calendarScale)
            .opacity(calendarOpacity)
            
            Spacer().frame(height: 40)
            
            Text(NSLocalizedString("onboarding.diagnostic.title", comment: ""))
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
                .opacity(textOpacity)
            
            Spacer().frame(height: 16)
            
            Text(NSLocalizedString("onboarding.diagnostic.body", comment: ""))
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 32)
                .opacity(textOpacity)
            
            Spacer()
            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.1)) {
                calendarScale = 1.0
                calendarOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.4)) {
                textOpacity = 1.0
            }
            // Sequentially reveal days
            for i in 0..<7 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 + Double(i) * 0.18) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        daysRevealed = i + 1
                    }
                }
            }
        }
    }
}

// MARK: - Slide 3: Inflation Map

private struct InflationMapSlide: View {
    
    @State private var chartBarsHeight: [CGFloat] = [0, 0, 0, 0, 0]
    @State private var iconOpacity: Double = 0
    @State private var textOpacity: Double = 0
    
    private let barTargets: [CGFloat] = [0.4, 0.5, 0.55, 0.7, 0.85]
    private let months = ["Jan", "Mar", "May", "Jul", "Sep"]
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Price chart visual — карточка с контентом внутри
            VStack(spacing: 8) {
                // Header
                HStack {
                    Image(systemName: "cart.fill")
                        .foregroundColor(.sovereignGold)
                        .opacity(iconOpacity)
                    Text("Milk · 1L")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .opacity(iconOpacity)
                    Spacer()
                    Text("↑ 28%")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.amberAlert)
                        .opacity(iconOpacity)
                }
                
                // Bars
                HStack(alignment: .bottom, spacing: 20) {
                    ForEach(0..<5, id: \.self) { i in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(i == 4
                                      ? LinearGradient(colors: [.amberAlert, .sovereignGold],
                                                       startPoint: .bottom, endPoint: .top)
                                      : LinearGradient(colors: [.dustyDoubloon.opacity(0.5), .dustyDoubloon.opacity(0.3)],
                                                       startPoint: .bottom, endPoint: .top))
                                .frame(width: 28, height: 80 * chartBarsHeight[i])
                            
                            Text(months[i])
                                .font(.system(size: 9, weight: .medium, design: .rounded))
                                .foregroundColor(.pewterNote)
                        }
                    }
                }
                .frame(height: 100)
            }
            .padding(16)
            .frame(width: 280, height: 170)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.ironSafe)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.titaniumEdge, lineWidth: 1)
            )
            
            Spacer().frame(height: 40)
            
            Text(NSLocalizedString("onboarding.inflation.title", comment: ""))
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
                .opacity(textOpacity)
            
            Spacer().frame(height: 16)
            
            Text(NSLocalizedString("onboarding.inflation.body", comment: ""))
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 32)
                .opacity(textOpacity)
            
            Spacer()
            Spacer()
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.1)) {
                iconOpacity = 1.0
            }
            for i in 0..<5 {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.2 + Double(i) * 0.12)) {
                    chartBarsHeight[i] = barTargets[i]
                }
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.5)) {
                textOpacity = 1.0
            }
        }
    }
}

// MARK: - Slide 4: Rank Reveal (Gamification)

private struct RankRevealSlide: View {
    
    @State private var revealedRanks = 0
    @State private var textOpacity: Double = 0
    @State private var crownScale: CGFloat = 0.3
    @State private var crownOpacity: Double = 0
    
    private let ranks: [(icon: String, title: String, xp: String, color: Color)] = [
        ("shield",            "Apprentice",   "0 XP",      .pewterNote),
        ("shield.lefthalf.filled", "Keeper",  "500 XP",    .silverScript),
        ("shield.fill",       "Treasurer",    "2,000 XP",  .dustyDoubloon),
        ("shield.checkered",  "Vault Master", "5,000 XP",  .sovereignGold),
        ("crown.fill",        "Sovereign",    "10,000 XP", .bullionGlow),
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Crown emblem
            ZStack {
                Circle()
                    .fill(Color.glowForge)
                    .frame(width: 100, height: 100)
                
                Image(systemName: "crown.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(LinearGradient.treasureSheen)
                    .scaleEffect(crownScale)
                    .opacity(crownOpacity)
            }
            
            Spacer().frame(height: 32)
            
            Text(NSLocalizedString("onboarding.gamification.title", comment: ""))
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
                .opacity(textOpacity)
            
            Spacer().frame(height: 12)
            
            Text(NSLocalizedString("onboarding.gamification.body", comment: ""))
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundColor(.silverScript)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 32)
                .opacity(textOpacity)
            
            Spacer().frame(height: 28)
            
            // Rank ladder
            VStack(spacing: 8) {
                ForEach(0..<ranks.count, id: \.self) { i in
                    HStack(spacing: 12) {
                        Image(systemName: ranks[i].icon)
                            .font(.system(size: 18))
                            .foregroundColor(ranks[i].color)
                            .frame(width: 28)
                        
                        Text(ranks[i].title)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(.platinumInk)
                        
                        Spacer()
                        
                        Text(ranks[i].xp)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.pewterNote)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(i < revealedRanks ? Color.ironSafe : Color.clear)
                    )
                    .opacity(i < revealedRanks ? 1.0 : 0.0)
                    .offset(x: i < revealedRanks ? 0 : 40)
                }
            }
            .padding(.horizontal, 24)
            
            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.5).delay(0.1)) {
                crownScale = 1.0
                crownOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.3)) {
                textOpacity = 1.0
            }
            for i in 0..<ranks.count {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.5 + Double(i) * 0.15)) {
                    revealedRanks = i + 1
                }
            }
        }
    }
}

// MARK: - Slide 5: Vault Config (Income + Dates)

private struct VaultConfigSlide: View {
    
    @ObservedObject var questGuide: WealthOnboardingViewModel
    @FocusState private var isBountyFocused: Bool
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer().frame(height: 20)
                
                // Header
                Image(systemName: "banknote.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(LinearGradient.treasureSheen)
                
                Text("Set Up Your Vault")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Text("Enter your income and period to start tracking.")
                    .font(.system(size: 15, weight: .regular, design: .rounded))
                    .foregroundColor(.silverScript)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                
                // Income input
                VStack(alignment: .leading, spacing: 8) {
                    Text("Income Amount")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.silverScript)
                    
                    HStack {
                        Image(systemName: "dollarsign.circle")
                            .foregroundColor(.sovereignGold)
                        
                        TextField("e.g. 3000", text: $questGuide.incomeBountyText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(.platinumInk)
                            .focused($isBountyFocused)
                            .onChange(of: questGuide.incomeBountyText) { _ in
                                questGuide.validateBountyInput()
                            }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.ironSafe)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                questGuide.bountyValidationNote != nil
                                    ? Color.rubyDebt
                                    : isBountyFocused
                                        ? Color.sovereignGold
                                        : Color.titaniumEdge,
                                lineWidth: 1
                            )
                    )
                    
                    if let note = questGuide.bountyValidationNote {
                        Text(note)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.rubyDebt)
                    }
                }
                .padding(.horizontal, 24)
                
                // Start date
                VStack(alignment: .leading, spacing: 8) {
                    Text("Start Date")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.silverScript)
                    
                    DatePicker(
                        "",
                        selection: $questGuide.originDate,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .tint(.sovereignGold)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.ironSafe)
                    )
                }
                .padding(.horizontal, 24)
                
                // Calendar month toggle
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $questGuide.useCalendarMonth) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Until End of Month")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundColor(.platinumInk)
                            Text("Period ends on the last day of the calendar month")
                                .font(.system(size: 12, weight: .regular, design: .rounded))
                                .foregroundColor(.pewterNote)
                        }
                    }
                    .tint(.emeraldProfit)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.ironSafe)
                    )
                    
                    if !questGuide.useCalendarMonth {
                        DatePicker(
                            "End Date",
                            selection: $questGuide.customHorizonDate,
                            in: questGuide.originDate...,
                            displayedComponents: .date
                        )
                        .tint(.sovereignGold)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.ironSafe)
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(.horizontal, 24)
                .animation(.easeInOut(duration: 0.3), value: questGuide.useCalendarMonth)
                
                // Spending path
                VStack(alignment: .leading, spacing: 8) {
                    Text("How Do You Spend?")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.silverScript)
                    
                    HStack(spacing: 10) {
                        ForEach(CoinPath.allCases) { path in
                            CoinPathChip(
                                path: path,
                                isSelected: questGuide.chosenCoinPath == path
                            ) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    questGuide.chosenCoinPath = path
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                
                // Summary card
                if questGuide.isBountyValid {
                    VaultConfigSummary(questGuide: questGuide)
                        .padding(.horizontal, 24)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
                
                Spacer().frame(height: 80)
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Coin Path Chip

private struct CoinPathChip: View {
    let path: CoinPath
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Image(systemName: path.emblemIcon)
                    .font(.system(size: 20))
                Text(path.displayTitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
            }
            .foregroundColor(isSelected ? .obsidianVault : .silverScript)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected
                          ? Color.sovereignGold
                          : Color.ironSafe)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.clear : Color.titaniumEdge, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Config Summary Card

private struct VaultConfigSummary: View {
    @ObservedObject var questGuide: WealthOnboardingViewModel
    
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(.sovereignGold)
                Text("Vault Preview")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.sovereignGold)
                Spacer()
            }
            
            HStack {
                Text("Period")
                    .foregroundColor(.silverScript)
                Spacer()
                Text("\(questGuide.daysInEpoch) days")
                    .foregroundColor(.platinumInk)
                    .fontWeight(.semibold)
            }
            .font(.system(size: 14, design: .rounded))
            
            HStack {
                Text("Daily budget")
                    .foregroundColor(.silverScript)
                Spacer()
                if let bounty = questGuide.parsedBounty {
                    let daily = (bounty as NSDecimalNumber).doubleValue / Double(questGuide.daysInEpoch)
                    Text(String(format: "≈ %.0f / day", daily))
                        .foregroundColor(.emeraldProfit)
                        .fontWeight(.semibold)
                }
            }
            .font(.system(size: 14, design: .rounded))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.ironSafe)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.sovereignGold.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

// MARK: - Slide 6: Guild Pledge (Risk Categories)

private struct GuildPledgeSlide: View {
    
    @ObservedObject var questGuide: WealthOnboardingViewModel
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer().frame(height: 20)
                
                Image(systemName: "eye.trianglebadge.exclamationmark.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(LinearGradient.cautionBand)
                
                Text("Choose Risk Guilds")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(.platinumInk)
                
                Text("Pick 2–5 categories that tend to drain your budget.\nWe'll watch them closely.")
                    .font(.system(size: 15, weight: .regular, design: .rounded))
                    .foregroundColor(.silverScript)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                
                // Counter
                HStack(spacing: 4) {
                    Image(systemName: "scope")
                        .foregroundColor(.sovereignGold)
                    Text("\(questGuide.patrolledCount) of 5 selected")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(
                            questGuide.patrolledCount >= 2
                                ? .emeraldProfit
                                : .amberAlert
                        )
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 14)
                .background(Capsule().fill(Color.ironSafe))
                
                // Guild grid
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ],
                    spacing: 12
                ) {
                    ForEach(questGuide.guildRoster) { guild in
                        GuildPledgeCard(
                            guild: guild,
                            isPatrolled: questGuide.isPatrolled(guild.id)
                        ) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                questGuide.togglePatrol(for: guild.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                
                Spacer().frame(height: 80)
            }
        }
    }
}

// MARK: - Guild Pledge Card

private struct GuildPledgeCard: View {
    let guild: GuildBlueprint
    let isPatrolled: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Image(systemName: guild.icon)
                    .font(.system(size: 18))
                    .foregroundColor(isPatrolled ? .obsidianVault : .silverScript)
                    .frame(width: 24)
                
                Text(guild.title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(isPatrolled ? .obsidianVault : .platinumInk)
                    .lineLimit(1)
                
                Spacer()
                
                if isPatrolled {
                    Image(systemName: "scope")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.obsidianVault)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isPatrolled
                          ? Color.sovereignGold
                          : Color.ironSafe)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isPatrolled ? Color.clear : Color.titaniumEdge, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Slide 7: Final Seal

private struct FinalSealSlide: View {
    
    @ObservedObject var questGuide: WealthOnboardingViewModel
    @State private var sealPulse = false
    @State private var contentOpacity: Double = 0
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Animated vault seal
            ZStack {
                Circle()
                    .fill(Color.glowForge)
                    .frame(width: 120, height: 120)
                    .scaleEffect(sealPulse ? 1.15 : 1.0)
                    .opacity(sealPulse ? 0.3 : 0.6)
                    .animation(
                        .easeInOut(duration: 1.5).repeatForever(autoreverses: true),
                        value: sealPulse
                    )
                
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(LinearGradient.treasureSheen)
            }
            
            Spacer().frame(height: 32)
            
            Text("Your Vault Is Ready")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.platinumInk)
                .opacity(contentOpacity)
            
            Spacer().frame(height: 16)
            
            // Summary
            VStack(spacing: 12) {
                if let bounty = questGuide.parsedBounty {
                    SealSummaryRow(
                        icon: "banknote",
                        label: "Income",
                        value: "\(bounty)"
                    )
                }
                
                SealSummaryRow(
                    icon: "calendar",
                    label: "Period",
                    value: "\(questGuide.daysInEpoch) days"
                )
                
                SealSummaryRow(
                    icon: "scope",
                    label: "Watched Guilds",
                    value: "\(questGuide.patrolledCount) categories"
                )
                
                SealSummaryRow(
                    icon: questGuide.chosenCoinPath.emblemIcon,
                    label: "Spend Style",
                    value: questGuide.chosenCoinPath.displayTitle
                )
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.ironSafe)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.sovereignGold.opacity(0.2), lineWidth: 1)
                    )
            )
            .padding(.horizontal, 32)
            .opacity(contentOpacity)
            
            Spacer().frame(height: 20)
            
            Text("Tap \"Enter the Vault\" to begin your quest.")
                .font(.system(size: 14, weight: .regular, design: .rounded))
                .foregroundColor(.pewterNote)
                .multilineTextAlignment(.center)
                .opacity(contentOpacity)
            
            Spacer()
            Spacer()
        }
        .onAppear {
            sealPulse = true
            withAnimation(.easeOut(duration: 0.6).delay(0.2)) {
                contentOpacity = 1.0
            }
        }
    }
}

// MARK: - Seal Summary Row

private struct SealSummaryRow: View {
    let icon: String
    let label: String
    let value: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.sovereignGold)
                .frame(width: 24)
            
            Text(label)
                .font(.system(size: 14, weight: .regular, design: .rounded))
                .foregroundColor(.silverScript)
            
            Spacer()
            
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.platinumInk)
        }
    }
}

// MARK: - Preview

#if DEBUG
struct WealthOnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        WealthOnboardingView(onOnboardingComplete: {})
            .environment(
                \.managedObjectContext,
                 GoldVaultContainer.shared.persistentVault.viewContext
            )
            .preferredColorScheme(.dark)
    }
}
#endif

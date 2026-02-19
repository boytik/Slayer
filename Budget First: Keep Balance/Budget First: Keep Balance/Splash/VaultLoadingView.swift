//
//  VaultLoadingView.swift
//  BudgetFirst
//
//  Animated splash screen — vault door opening sequence
//  Abstract loading texts, gold coin animations, shimmer effects
//

import SwiftUI

struct VaultLoadingView: View {
    
    // MARK: - Completion Callback
    
    let onVaultUnlocked: () -> Void
    
    // MARK: - Animation State
    
    @State private var coinRotation: Double = 0
    @State private var coinScale: CGFloat = 0.3
    @State private var ringExpansion: CGFloat = 0.0
    @State private var secondRingExpansion: CGFloat = 0.0
    @State private var shimmerOffset: CGFloat = -200
    @State private var textOpacity: Double = 0
    @State private var subtitleOpacity: Double = 0
    @State private var particlesVisible = false
    @State private var progressValue: CGFloat = 0
    @State private var currentPhraseIndex = 0
    @State private var phraseOpacity: Double = 1.0
    
    // MARK: - Loading Phrases (Abstract & Thematic)
    
    private let vaultPhrases: [String] = [
        NSLocalizedString("loading.title", comment: ""),
        "Aligning the ledgers…",
        "Polishing gold reserves…",
        "Calibrating the balance…",
        "Summoning coin spirits…",
        "Securing the perimeter…"
    ]
    
    // MARK: - Body
    
    var body: some View {
        ZStack {
            // Deep vault background
            Color.obsidianVault
                .ignoresSafeArea()
            
            // Floating particles layer
            if particlesVisible {
                CoinDustField()
                    .transition(.opacity)
            }
            
            VStack(spacing: 0) {
                Spacer()
                
                // Central coin emblem with rings
                ZStack {
                    // Outer pulse ring
                    Circle()
                        .stroke(
                            Color.sovereignGold.opacity(0.15),
                            lineWidth: 1.5
                        )
                        .frame(width: 160 * ringExpansion, height: 160 * ringExpansion)
                        .opacity(Double(1.0 - ringExpansion * 0.6))
                    
                    // Second pulse ring (delayed)
                    Circle()
                        .stroke(
                            Color.emeraldProfit.opacity(0.10),
                            lineWidth: 1.0
                        )
                        .frame(width: 130 * secondRingExpansion, height: 130 * secondRingExpansion)
                        .opacity(Double(1.0 - secondRingExpansion * 0.7))
                    
                    // Glow backdrop
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    .sovereignGold.opacity(0.20),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 5,
                                endRadius: 60
                            )
                        )
                        .frame(width: 120, height: 120)
                        .scaleEffect(coinScale)
                    
                    // Coin body
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [.sovereignGold, .dustyDoubloon],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 80, height: 80)
                        
                        // Inner coin detail
                        Circle()
                            .stroke(Color.obsidianVault.opacity(0.3), lineWidth: 3)
                            .frame(width: 64, height: 64)
                        
                        // Dollar emblem
                        Text("₿")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundColor(.obsidianVault)
                        
                        // Shimmer streak
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .clear,
                                        .white.opacity(0.4),
                                        .clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 30, height: 100)
                            .rotationEffect(.degrees(25))
                            .offset(x: shimmerOffset)
                            .clipShape(Circle().inset(by: -2))
                            .frame(width: 80, height: 80)
                    }
                    .scaleEffect(coinScale)
                    .rotation3DEffect(
                        .degrees(coinRotation),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.5
                    )
                }
                .frame(height: 180)
                
                Spacer().frame(height: 40)
                
                // App title
                VStack(spacing: 8) {
                    Text("Budget First")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(.platinumInk)
                        .opacity(textOpacity)
                    
                    Text("Keep Balance")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.sovereignGold)
                        .opacity(subtitleOpacity)
                }
                
                Spacer().frame(height: 48)
                
                // Rotating phrases
                Text(vaultPhrases[currentPhraseIndex])
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundColor(.silverScript)
                    .opacity(phraseOpacity)
                    .animation(.easeInOut(duration: 0.3), value: phraseOpacity)
                    .frame(height: 20)
                
                Spacer().frame(height: 24)
                
                // Progress bar
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.steelLedger)
                        .frame(width: 200, height: 4)
                    
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.sovereignGold, .emeraldProfit],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 200 * progressValue, height: 4)
                        .animation(.easeInOut(duration: 0.4), value: progressValue)
                }
                
                Spacer()
            }
            .padding(.horizontal, 40)
        }
        .onAppear(perform: startVaultSequence)
    }
    
    // MARK: - Animation Sequence
    
    private func startVaultSequence() {
        // Phase 1: Coin appears with spring
        withAnimation(.spring(response: 0.8, dampingFraction: 0.6, blendDuration: 0)) {
            coinScale = 1.0
        }
        
        // Phase 2: Title fades in
        withAnimation(.easeOut(duration: 0.6).delay(0.3)) {
            textOpacity = 1.0
        }
        
        withAnimation(.easeOut(duration: 0.6).delay(0.5)) {
            subtitleOpacity = 1.0
        }
        
        // Phase 3: Particles appear
        withAnimation(.easeIn(duration: 0.4).delay(0.4)) {
            particlesVisible = true
        }
        
        // Phase 4: Coin rotation (continuous gentle spin)
        startCoinSpin()
        
        // Phase 5: Ring pulses
        startRingPulse()
        
        // Phase 6: Shimmer sweep
        startShimmerLoop()
        
        // Phase 7: Phrase rotation + progress
        startPhraseRotation()
        
        // Phase 8: Complete after ~3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            onVaultUnlocked()
        }
    }
    
    private func startCoinSpin() {
        withAnimation(
            .linear(duration: 4.0)
            .repeatForever(autoreverses: false)
        ) {
            coinRotation = 360
        }
    }
    
    private func startRingPulse() {
        withAnimation(
            .easeOut(duration: 2.0)
            .repeatForever(autoreverses: false)
        ) {
            ringExpansion = 1.0
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(
                .easeOut(duration: 2.0)
                .repeatForever(autoreverses: false)
            ) {
                secondRingExpansion = 1.0
            }
        }
    }
    
    private func startShimmerLoop() {
        withAnimation(
            .easeInOut(duration: 1.5)
            .repeatForever(autoreverses: false)
        ) {
            shimmerOffset = 200
        }
    }
    
    private func startPhraseRotation() {
        // Progress ticks
        let totalDuration: Double = 3.0
        let steps = vaultPhrases.count
        let interval = totalDuration / Double(steps)
        
        for i in 0..<steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) {
                // Fade out old phrase
                withAnimation(.easeOut(duration: 0.15)) {
                    phraseOpacity = 0
                }
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                    currentPhraseIndex = i
                    progressValue = CGFloat(i + 1) / CGFloat(steps)
                    
                    // Fade in new phrase
                    withAnimation(.easeIn(duration: 0.15)) {
                        phraseOpacity = 1.0
                    }
                }
            }
        }
    }
}

// MARK: - Coin Dust Particles

private struct CoinDustField: View {
    
    let particleCount = 18
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<particleCount, id: \.self) { index in
                    CoinDustParticle(
                        screenSize: geo.size,
                        index: index
                    )
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct CoinDustParticle: View {
    
    let screenSize: CGSize
    let index: Int
    
    @State private var yPosition: CGFloat = 0
    @State private var opacity: Double = 0
    
    private var particleSize: CGFloat {
        CGFloat.random(in: 2...5)
    }
    
    private var xPosition: CGFloat {
        CGFloat(index) / 18.0 * screenSize.width + CGFloat.random(in: -20...20)
    }
    
    private var isGold: Bool {
        index % 3 == 0
    }
    
    var body: some View {
        Circle()
            .fill(isGold ? Color.sovereignGold.opacity(0.6) : Color.emeraldProfit.opacity(0.4))
            .frame(width: particleSize, height: particleSize)
            .position(x: xPosition, y: yPosition)
            .opacity(opacity)
            .onAppear {
                yPosition = screenSize.height + 20
                
                let duration = Double.random(in: 3.0...6.0)
                let delay = Double.random(in: 0...1.5)
                
                withAnimation(
                    .easeInOut(duration: duration)
                    .repeatForever(autoreverses: false)
                    .delay(delay)
                ) {
                    yPosition = -20
                }
                
                withAnimation(
                    .easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true)
                    .delay(delay)
                ) {
                    opacity = Double.random(in: 0.3...0.8)
                }
            }
    }
}

// MARK: - Preview

#if DEBUG
struct VaultLoadingView_Previews: PreviewProvider {
    static var previews: some View {
        VaultLoadingView(onVaultUnlocked: {})
            .preferredColorScheme(.dark)
    }
}
#endif

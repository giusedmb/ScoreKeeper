import SwiftUI
import UIKit

extension Color {
    // Old names, now drawn from the Soft Vitals palette
    static let appAccent = SV.Palette.skyInk
    static let appBackground = SV.Palette.canvas
    static let cardBackground = SV.Palette.surface
    static let cardStroke = SV.Palette.line
    static let trophyGold = SV.Palette.butterInk
    static let scorePositive = SV.Palette.mintInk
    static let scoreNegative = Color.sv(light: 0xB3261E, dark: 0xFF9D94)
}

// MARK: - Haptic Utility
public enum HapticFeedbackType: Sendable {
    case impact(UIImpactFeedbackGenerator.FeedbackStyle)
    case notification(UINotificationFeedbackGenerator.FeedbackType)
}

@MainActor
public func triggerHaptic(_ type: HapticFeedbackType) {
    switch type {
    case .impact(let style):
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    case .notification(let feedbackType):
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(feedbackType)
    }
}

@MainActor
public func triggerRoundWinHaptics() {
    let generator = UINotificationFeedbackGenerator()
    generator.prepare()
    generator.notificationOccurred(.success)
}

@MainActor
public func triggerGameWinHaptics() {
    let medium = UIImpactFeedbackGenerator(style: .medium)
    let heavy = UIImpactFeedbackGenerator(style: .heavy)
    
    medium.prepare()
    heavy.prepare()
    
    // Tap...
    medium.impactOccurred()
    
    // Tap...
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
        medium.impactOccurred()
    }
    // Tap...
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
        medium.impactOccurred()
    }
    // BOOM!
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
        heavy.impactOccurred()
    }
}

@MainActor
public func triggerMegaVibration() {
    let heavy = UIImpactFeedbackGenerator(style: .heavy)
    heavy.prepare()
    heavy.impactOccurred()
    
    for delay in [0.08, 0.16, 0.24, 0.32, 0.40] {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            let gen = UIImpactFeedbackGenerator(style: .heavy)
            gen.prepare()
            gen.impactOccurred()
        }
    }
}

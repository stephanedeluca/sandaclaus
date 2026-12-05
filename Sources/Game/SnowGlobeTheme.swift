//
//  SnowGlobeTheme.swift
//  Santa-Claus-Swift
//
//  Catalog of themed snow globes (places, scenes, events) for visutainment switching.
//

import Foundation
import simd
import UIKit

enum SnowGlobeTheme: String, CaseIterable, Sendable {
    case parisChristmas
    case tropicalAquarium
    case auroraArctic
    case goldenNewYear
    case alpineSunset

    private static let storageKey = "selectedSnowGlobeTheme"

    @MainActor
    static var current: SnowGlobeTheme {
        get {
            if let raw = UserDefaults.standard.string(forKey: storageKey),
               let theme = SnowGlobeTheme(rawValue: raw) {
                return theme
            }
            return .parisChristmas
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: storageKey)
            SoundManager.shared.refreshThemeMusic()
        }
    }

    /// Apple Music playlist search terms tailored to this snow globe's mood
    func musicSearchTerms(isFrench: Bool) -> [String] {
        switch self {
        case .parisChristmas:
            return isFrench
                ? ["Classiques de Noël", "Christmas Classics", "Christmas Hits"]
                : ["Christmas Classics", "Christmas Hits"]
        case .tropicalAquarium:
            return isFrench
                ? ["Tropical Beach Chill", "Musique Tropicale Soleil", "Island Vibes"]
                : ["Tropical Beach Chill", "Island Vibes", "Ocean Chill"]
        case .auroraArctic:
            return isFrench
                ? ["Ambient Chill Winter", "Nordic Chill", "Musique Relaxante Hiver"]
                : ["Winter Ambient Chill", "Nordic Chill", "Arctic Ambient"]
        case .goldenNewYear:
            return isFrench
                ? ["Soirée Nouvel An", "New Year's Eve Party", "Pop Dance Hits"]
                : ["New Year's Eve Party", "Party Hits", "Dance Pop Hits"]
        case .alpineSunset:
            return isFrench
                ? ["Cozy Acoustic Winter", "Fireside Acoustic", "Chalet Acoustique"]
                : ["Cozy Acoustic Winter", "Fireside Acoustic", "Winter Folk"]
        }
    }

    var musicFallbackSongTerm: String {
        switch self {
        case .parisChristmas:   return "Christmas Classics"
        case .tropicalAquarium: return "Tropical Island Chill"
        case .auroraArctic:     return "Winter Ambient"
        case .goldenNewYear:    return "New Year Party Hits"
        case .alpineSunset:     return "Acoustic Winter"
        }
    }

    func playlistDisplayName(isFrench: Bool) -> String {
        switch self {
        case .parisChristmas:   return isFrench ? "Noël" : "Christmas"
        case .tropicalAquarium: return isFrench ? "Lagon Tropical" : "Tropical Chill"
        case .auroraArctic:     return isFrench ? "Aurore Boréale" : "Arctic Ambient"
        case .goldenNewYear:    return isFrench ? "Nouvel An" : "New Year Party"
        case .alpineSunset:     return isFrench ? "Chalet Alpin" : "Alpine Acoustic"
        }
    }

    var title: String {
        switch self {
        case .parisChristmas:   return NSLocalizedString("globe_paris_title", comment: "")
        case .tropicalAquarium: return NSLocalizedString("globe_aquarium_title", comment: "")
        case .auroraArctic:     return NSLocalizedString("globe_aurora_title", comment: "")
        case .goldenNewYear:    return NSLocalizedString("globe_gold_title", comment: "")
        case .alpineSunset:     return NSLocalizedString("globe_alpine_title", comment: "")
        }
    }

    var subtitle: String {
        switch self {
        case .parisChristmas:   return NSLocalizedString("globe_paris_sub", comment: "")
        case .tropicalAquarium: return NSLocalizedString("globe_aquarium_sub", comment: "")
        case .auroraArctic:     return NSLocalizedString("globe_aurora_sub", comment: "")
        case .goldenNewYear:    return NSLocalizedString("globe_gold_sub", comment: "")
        case .alpineSunset:     return NSLocalizedString("globe_alpine_sub", comment: "")
        }
    }

    var badgeColor: UIColor {
        switch self {
        case .parisChristmas:   return UIColor(red: 0.85, green: 0.16, blue: 0.22, alpha: 1)
        case .tropicalAquarium: return UIColor(red: 0.06, green: 0.72, blue: 0.92, alpha: 1)
        case .auroraArctic:     return UIColor(red: 0.10, green: 0.78, blue: 0.68, alpha: 1)
        case .goldenNewYear:    return UIColor(red: 0.94, green: 0.72, blue: 0.16, alpha: 1)
        case .alpineSunset:     return UIColor(red: 0.92, green: 0.42, blue: 0.56, alpha: 1)
        }
    }

    /// Background image (Resources/<name>.png) drawn behind & refracted through this globe
    var backdropImageName: String {
        switch self {
        case .parisChristmas:   return "christmas_bg"
        case .tropicalAquarium: return "aquarium_bg"
        case .auroraArctic:     return "aurora_bg"
        case .goldenNewYear:    return "goldnewyear_bg"
        case .alpineSunset:     return "alpine_bg"
        }
    }

    /// Dedicated backdrops already carry their own mood; only Paris (shared image) relies on the tint
    var usesDedicatedBackdrop: Bool { self != .parisChristmas }

    var backdropTint: SIMD3<Float> {
        if usesDedicatedBackdrop { return SIMD3<Float>(1, 1, 1) }
        switch self {
        case .parisChristmas:   return SIMD3<Float>(1.00, 1.00, 1.00)
        case .tropicalAquarium: return SIMD3<Float>(0.36, 0.92, 1.04)
        case .auroraArctic:     return SIMD3<Float>(0.68, 1.04, 0.96)
        case .goldenNewYear:    return SIMD3<Float>(1.08, 0.92, 0.66)
        case .alpineSunset:     return SIMD3<Float>(1.06, 0.78, 0.88)
        }
    }

    var ambientTintMultiplier: SIMD3<Float> {
        switch self {
        case .parisChristmas:   return SIMD3<Float>(1.00, 1.00, 1.00)
        case .tropicalAquarium: return SIMD3<Float>(0.88, 0.98, 1.04)
        case .auroraArctic:     return SIMD3<Float>(0.72, 1.08, 1.05)
        case .goldenNewYear:    return SIMD3<Float>(1.12, 0.96, 0.74)
        case .alpineSunset:     return SIMD3<Float>(1.10, 0.82, 0.90)
        }
    }

    var lightTintMultiplier: SIMD3<Float> {
        switch self {
        case .parisChristmas:   return SIMD3<Float>(1.00, 1.00, 1.00)
        case .tropicalAquarium: return SIMD3<Float>(0.96, 1.00, 1.04)
        case .auroraArctic:     return SIMD3<Float>(0.75, 1.10, 1.02)
        case .goldenNewYear:    return SIMD3<Float>(1.15, 0.96, 0.68)
        case .alpineSunset:     return SIMD3<Float>(1.12, 0.78, 0.84)
        }
    }

    var snowColor: SIMD3<Float> {
        switch self {
        case .parisChristmas:   return SIMD3<Float>(1.00, 1.00, 1.00)
        case .tropicalAquarium: return SIMD3<Float>(0.82, 0.98, 1.00)
        case .auroraArctic:     return SIMD3<Float>(0.78, 0.98, 1.00)
        case .goldenNewYear:    return SIMD3<Float>(1.00, 0.90, 0.56)
        case .alpineSunset:     return SIMD3<Float>(1.00, 0.88, 0.94)
        }
    }
}

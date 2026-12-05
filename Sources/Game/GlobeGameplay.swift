//
//  GlobeGameplay.swift
//  Santa-Claus-Swift
//
//  Rich visutainment gameplay layer: combos, wall-bounce trickshots, shake-storm boost,
//  Zen vs Arcade mode, interactive octopus, per-globe mini-challenges & cultural facts.
//

import Foundation
import simd

enum GameplayMode: String, CaseIterable, Sendable {
    case arcade
    case zen
}

struct GlobeChallenge {
    enum Kind {
        case catchObjects(target: Int)
        case wallTrickshot(target: Int)
        case shakeStorm(target: Int)
        case tickleOctopus(target: Int)
    }

    let kind: Kind
    let titleFR: String
    let titleEN: String
    let factFR: String
    let factEN: String

    var targetCount: Int {
        switch kind {
        case .catchObjects(let t), .wallTrickshot(let t), .shakeStorm(let t), .tickleOctopus(let t):
            return t
        }
    }

    func localizedTitle(isFrench: Bool) -> String { isFrench ? titleFR : titleEN }
    func localizedFact(isFrench: Bool) -> String { isFrench ? factFR : factEN }
}

@MainActor
final class GlobeGameplay {
    static let shared = GlobeGameplay()

    var mode: GameplayMode = .arcade
    private(set) var comboCount: Int = 0
    private(set) var comboDecayTimer: Float = 0
    private(set) var wallBounceTimer: Float = 0
    private(set) var stormTimer: Float = 0
    private(set) var octopusStartleTimer: Float = 0
    private var octopusCooldown: Float = 0
    private var stormCooldown: Float = 0

    private(set) var challengeIndex: Int = 0
    private(set) var challengeProgress: Int = 0
    private(set) var activeFactToast: String?
    private(set) var factToastTimer: Float = 0
    private(set) var eventBanner: String?
    private(set) var eventBannerTimer: Float = 0

    private var lastTheme: SnowGlobeTheme = .parisChristmas

    var comboMultiplier: Int {
        min(5, 1 + comboCount / 2)
    }

    private var isFrench: Bool {
        Locale.current.language.languageCode?.identifier == "fr"
    }

    private init() {}

    func challenges(for theme: SnowGlobeTheme) -> [GlobeChallenge] {
        switch theme {
        case .parisChristmas:
            return [
                GlobeChallenge(
                    kind: .catchObjects(target: 5),
                    titleFR: "Attrape 5 cadeaux",
                    titleEN: "Catch 5 gifts",
                    factFR: "Paris : la 1re boule à neige moderne fut présentée à l'Expo universelle de 1878 !",
                    factEN: "Paris: the first modern snow globe debuted at the 1878 Paris World's Fair!"
                ),
                GlobeChallenge(
                    kind: .wallTrickshot(target: 2),
                    titleFR: "2 Trickshots (rebond vitre + prise)",
                    titleEN: "2 Trickshots (wall bounce + catch)",
                    factFR: "La tour Eiffel grandit de 15 cm l'été avec la dilatation thermique du fer.",
                    factEN: "The Eiffel Tower grows up to 15 cm taller in summer due to thermal expansion."
                ),
                GlobeChallenge(
                    kind: .shakeStorm(target: 1),
                    titleFR: "Secoue la boule pour la tempête !",
                    titleEN: "Shake the globe for a snowstorm!",
                    factFR: "Autrefois, la « neige » des boules était faite de poudre d'os ou de porcelaine.",
                    factEN: "Early snow globes used bone chips or porcelain flakes to imitate falling snow."
                ),
            ]
        case .tropicalAquarium:
            return [
                GlobeChallenge(
                    kind: .tickleOctopus(target: 1),
                    titleFR: "Touche la pieuvre sur la vitre !",
                    titleEN: "Tap the octopus on the glass!",
                    factFR: "Une pieuvre possède 3 cœurs, du sang bleu et 9 cerveaux (1 par bras) !",
                    factEN: "An octopus has 3 hearts, blue blood, and 9 brains (one per arm)!"
                ),
                GlobeChallenge(
                    kind: .catchObjects(target: 5),
                    titleFR: "Récolte 5 pièces & joyaux",
                    titleEN: "Collect 5 coins & jewels",
                    factFR: "Les poissons-clowns vivent en symbiose avec les anémones venimeuses.",
                    factEN: "Clownfish live in symbiosis with stinging sea anemones for protection."
                ),
                GlobeChallenge(
                    kind: .shakeStorm(target: 1),
                    titleFR: "Secoue pour créer un courant marin",
                    titleEN: "Shake to stir an ocean current",
                    factFR: "Les récifs coralliens abritent 25 % de la vie marine sur moins de 1 % des océans.",
                    factEN: "Coral reefs shelter 25% of all marine life in under 1% of the ocean floor."
                ),
            ]
        case .auroraArctic:
            return [
                GlobeChallenge(
                    kind: .catchObjects(target: 5),
                    titleFR: "Attrape 5 éclats polaires",
                    titleEN: "Catch 5 polar shards",
                    factFR: "Les aurores boréales naissent à 100–300 km d'altitude sous l'effet du vent solaire.",
                    factEN: "Auroras glow 100–300 km high when solar wind excites atmospheric oxygen."
                ),
                GlobeChallenge(
                    kind: .wallTrickshot(target: 2),
                    titleFR: "2 Rebonds polaires + prise",
                    titleEN: "2 Polar wall trickshots",
                    factFR: "Le vert des aurores vient de l'oxygène ; le violet vient de l'azote.",
                    factEN: "Green auroras come from oxygen atoms; violet fringes come from nitrogen."
                ),
                GlobeChallenge(
                    kind: .shakeStorm(target: 1),
                    titleFR: "Déclenche une tempête boréale",
                    titleEN: "Trigger an Arctic blizzard",
                    factFR: "En hiver arctique, la nuit polaire peut durer plusieurs semaines d'affilée.",
                    factEN: "During Arctic winter, the polar night can last for weeks without sunrise."
                ),
            ]
        case .goldenNewYear:
            return [
                GlobeChallenge(
                    kind: .catchObjects(target: 6),
                    titleFR: "Attrape 6 cadeaux dorés",
                    titleEN: "Catch 6 golden gifts",
                    factFR: "Les feux d'artifice dorés utilisent du fer ou du charbon incandescent.",
                    factEN: "Golden fireworks get their warm sparks from glowing iron or charcoal."
                ),
                GlobeChallenge(
                    kind: .wallTrickshot(target: 2),
                    titleFR: "2 Trickshots festifs",
                    titleEN: "2 Festive trickshots",
                    factFR: "Les bulles d'une flûte de champagne montent grâce aux micro-fibres du verre.",
                    factEN: "Champagne bubbles nucleate on microscopic cellulose fibers inside the glass."
                ),
                GlobeChallenge(
                    kind: .shakeStorm(target: 1),
                    titleFR: "Secoue pour lancer les confettis !",
                    titleEN: "Shake to burst golden confetti!",
                    factFR: "À Paris, les Champs-Élysées rassemblent des centaines de milliers de fêtards.",
                    factEN: "New Year's Eve celebrations around the world span 26 time zones."
                ),
            ]
        case .alpineSunset:
            return [
                GlobeChallenge(
                    kind: .catchObjects(target: 5),
                    titleFR: "Attrape 5 cadeaux alpins",
                    titleEN: "Catch 5 alpine gifts",
                    factFR: "L'alpenglow colore les sommets en rose quand le soleil est sous l'horizon.",
                    factEN: "Alpenglow paints snowy peaks pink from sunlight scattered below the horizon."
                ),
                GlobeChallenge(
                    kind: .wallTrickshot(target: 2),
                    titleFR: "2 Rebonds sur la vitre",
                    titleEN: "2 Glass-wall trickshots",
                    factFR: "La neige fraîche contient jusqu'à 90 % d'air, ce qui en fait un isolant naturel.",
                    factEN: "Fresh powder snow is up to 90% trapped air, making it a great insulator."
                ),
                GlobeChallenge(
                    kind: .shakeStorm(target: 1),
                    titleFR: "Déclenche une avalanche !",
                    titleEN: "Trigger an alpine snowstorm!",
                    factFR: "Les chalets alpins ont des toits en pente douce pour retenir la neige isolante.",
                    factEN: "Alpine chalets have broad roofs designed to hold insulating snowpack."
                ),
            ]
        }
    }

    var currentChallenge: GlobeChallenge {
        let list = challenges(for: SnowGlobeTheme.current)
        return list[challengeIndex % list.count]
    }

    func update(dt: Float, game: Game) {
        let theme = SnowGlobeTheme.current
        if theme != lastTheme {
            lastTheme = theme
            challengeIndex = 0
            challengeProgress = 0
            comboCount = 0
        }

        if comboDecayTimer > 0 {
            comboDecayTimer = max(0, comboDecayTimer - dt)
            if comboDecayTimer == 0 {
                comboCount = 0
            }
        }
        if wallBounceTimer > 0 { wallBounceTimer = max(0, wallBounceTimer - dt) }
        if stormTimer > 0 { stormTimer = max(0, stormTimer - dt) }
        if octopusStartleTimer > 0 { octopusStartleTimer = max(0, octopusStartleTimer - dt) }
        if octopusCooldown > 0 { octopusCooldown = max(0, octopusCooldown - dt) }
        if stormCooldown > 0 { stormCooldown = max(0, stormCooldown - dt) }
        if factToastTimer > 0 {
            factToastTimer = max(0, factToastTimer - dt)
            if factToastTimer == 0 { activeFactToast = nil }
        }
        if eventBannerTimer > 0 {
            eventBannerTimer = max(0, eventBannerTimer - dt)
            if eventBannerTimer == 0 { eventBanner = nil }
        }

        // Detect shake / vortex storm
        if game.screen.vortex > 1.25 && stormCooldown <= 0 {
            stormTimer = 4.5
            stormCooldown = 5.5
            showEvent(isFrench ? "TEMPÊTE DORÉE x2 !" : "GOLDEN STORM x2!")
            if case .shakeStorm = currentChallenge.kind {
                advanceChallenge(game: game)
            }
        }
    }

    func registerWallBounce() {
        wallBounceTimer = 2.2
    }

    /// Returns final awarded points after combo, trickshot & storm multipliers
    func registerCatch(basePoints: Int, game: Game) -> Int {
        comboCount += 1
        comboDecayTimer = 4.5

        var mult = comboMultiplier
        let isTrickshot = wallBounceTimer > 0
        if isTrickshot {
            mult *= 2
            wallBounceTimer = 0
            showEvent(isFrench ? "TRICKSHOT ! x\(mult)" : "TRICKSHOT! x\(mult)")
            if case .wallTrickshot = currentChallenge.kind {
                advanceChallenge(game: game)
            }
        } else if stormTimer > 0 {
            mult *= 2
            showEvent(isFrench ? "TEMPÊTE ! x\(mult)" : "STORM! x\(mult)")
        } else if mult >= 2 {
            showEvent("COMBO x\(mult)!")
        }

        if case .catchObjects = currentChallenge.kind {
            advanceChallenge(game: game)
        }

        return basePoints * mult
    }

    func registerOctopusInteraction(game: Game) {
        guard SnowGlobeTheme.current == .tropicalAquarium, octopusCooldown <= 0 else { return }
        octopusStartleTimer = 1.6
        octopusCooldown = 2.5
        game.screen.score += 5
        showEvent(isFrench ? "PIEUVRE ! +5" : "OCTOPUS! +5")
        if case .tickleOctopus = currentChallenge.kind {
            advanceChallenge(game: game)
        }
    }

    private func advanceChallenge(game: Game) {
        challengeProgress += 1
        if challengeProgress >= currentChallenge.targetCount {
            let fact = currentChallenge.localizedFact(isFrench: isFrench)
            activeFactToast = fact
            factToastTimer = 6.5
            game.screen.score += 15
            showEvent(isFrench ? "DÉFI RÉUSSI ! +15" : "CHALLENGE DONE! +15")
            challengeProgress = 0
            challengeIndex += 1
        }
    }

    private func showEvent(_ text: String) {
        eventBanner = text
        eventBannerTimer = 2.0
    }

    var hudStatusText: String {
        let ch = currentChallenge
        let prog = min(challengeProgress, ch.targetCount)
        var line = "★ \(ch.localizedTitle(isFrench: isFrench)) (\(prog)/\(ch.targetCount))"
        if comboMultiplier > 1 {
            line += "  ·  x\(comboMultiplier)"
        }
        return line
    }
}

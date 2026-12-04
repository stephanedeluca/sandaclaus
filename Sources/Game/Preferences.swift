//
//  Preferences.swift
//  Santa-Claus-Swift
//
//  Ported from Preferences.m.
//

import Foundation

@MainActor
enum Preferences {
    private static let defaults = UserDefaults.standard

    static func save(screen: GameScreenState) {
        defaults.set(Int(screen.overallRounds), forKey: "rounds")
        defaults.set(Int(screen.overallBestScore), forKey: "bestScore")
        defaults.set(screen.overallElapsed, forKey: "overallElapsed")

        defaults.set(screen.prefsMute, forKey: "mute")
        defaults.set(screen.prefsMusic, forKey: "music")
        defaults.set(screen.prefsSounds, forKey: "sounds")
    }

    static func load(into screen: inout GameScreenState) {
        screen.overallElapsed = Float(defaults.double(forKey: "overallElapsed"))
        screen.overallRounds = UInt(max(0, defaults.integer(forKey: "rounds")))
        screen.overallBestScore = UInt(max(0, defaults.integer(forKey: "bestScore")))

        screen.prefsMute = defaults.bool(forKey: "mute")
        if defaults.object(forKey: "music") != nil {
            screen.prefsMusic = defaults.bool(forKey: "music")
        } else {
            screen.prefsMusic = true
        }
        if defaults.object(forKey: "sounds") != nil {
            screen.prefsSounds = defaults.bool(forKey: "sounds")
        } else {
            screen.prefsSounds = true
        }
    }
}

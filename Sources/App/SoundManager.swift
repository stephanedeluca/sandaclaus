//
//  SoundManager.swift
//  Santa-Claus-Swift
//
//  Modern AVFoundation replacement for Sounds.m and AppController audio setup.
//

import AVFoundation
import Foundation

enum GameSound: Int, CaseIterable, Sendable {
    case plop = 0
    case pop = 1

    var resourceName: String {
        switch self {
        case .plop: return "plop"
        case .pop: return "Pop"
        }
    }
}

final class SoundManager: @unchecked Sendable {
    static let shared = SoundManager()

    private let audioQueue = DispatchQueue(label: "biz.dsei.SantaClausSwift.audio", qos: .userInitiated)
    private var songGameplay: AVAudioPlayer?
    private var songPages: AVAudioPlayer?
    private var effects: [GameSound: AVAudioPlayer] = [:]

    private init() {
        audioQueue.async { [self] in
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, mode: .default)
            try? session.setActive(true)

            songGameplay = loadPlayer(named: "Jingle bells", loops: -1, volume: 0)
            songPages = loadPlayer(named: "Jingle bells calm", loops: -1, volume: 0)

            for sound in GameSound.allCases {
                if let player = loadPlayer(named: sound.resourceName, loops: 0, volume: 1.0) {
                    effects[sound] = player
                }
            }
        }
    }

    private func loadPlayer(named name: String, loops: Int, volume: Float) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "caf") else {
            return nil
        }
        guard let player = try? AVAudioPlayer(contentsOf: url) else {
            return nil
        }
        player.prepareToPlay()
        player.volume = volume
        player.numberOfLoops = loops
        return player
    }

    func playGameplayMusic(volume: Float = 1.0) {
        audioQueue.async { [self] in
            guard let songGameplay else { return }
            songGameplay.volume = volume
            if !songGameplay.isPlaying {
                songGameplay.play()
            }
        }
    }

    func pauseGameplayMusic() {
        audioQueue.async { [self] in
            songGameplay?.pause()
        }
    }

    func setGameplayVolume(_ volume: Float) {
        audioQueue.async { [self] in
            songGameplay?.volume = volume
        }
    }

    func playPagesMusic(volume: Float = 1.0) {
        audioQueue.async { [self] in
            guard let songPages else { return }
            songPages.volume = volume
            if !songPages.isPlaying {
                songPages.play()
            }
        }
    }

    func pausePagesMusic() {
        audioQueue.async { [self] in
            songPages?.pause()
        }
    }

    func setPagesVolume(_ volume: Float) {
        audioQueue.async { [self] in
            songPages?.volume = volume
        }
    }

    func playEffect(_ sound: GameSound) {
        audioQueue.async { [self] in
            guard let player = effects[sound] else { return }
            player.currentTime = 0
            player.play()
        }
    }

    func stopAll() {
        audioQueue.async { [self] in
            songGameplay?.stop()
            songPages?.stop()
            for player in effects.values {
                player.stop()
            }
        }
    }
}

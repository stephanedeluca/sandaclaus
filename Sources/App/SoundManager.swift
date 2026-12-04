//
//  SoundManager.swift
//  Santa-Claus-Swift
//
//  Modern AVFoundation replacement for Sounds.m and AppController audio setup.
//

import AVFoundation
import Foundation
import MusicKit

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
    private var usingAppleMusic: Bool = false
    private var appleMusicCheckStarted: Bool = false
    private var isMuted: Bool = false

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
            isMuted = false
            if usingAppleMusic {
                Task { @MainActor in
                    try? await ApplicationMusicPlayer.shared.play()
                }
                return
            }
            if let songGameplay {
                songGameplay.volume = volume
                if !songGameplay.isPlaying {
                    songGameplay.play()
                }
            }
            startAppleMusicIfAvailable()
        }
    }

    func pauseGameplayMusic() {
        audioQueue.async { [self] in
            if usingAppleMusic {
                Task { @MainActor in
                    ApplicationMusicPlayer.shared.pause()
                }
            }
            songGameplay?.pause()
        }
    }

    func setGameplayVolume(_ volume: Float) {
        audioQueue.async { [self] in
            if usingAppleMusic { return }
            songGameplay?.volume = volume
        }
    }

    func playPagesMusic(volume: Float = 1.0) {
        audioQueue.async { [self] in
            isMuted = false
            if usingAppleMusic {
                Task { @MainActor in
                    try? await ApplicationMusicPlayer.shared.play()
                }
                return
            }
            guard let songPages else { return }
            songPages.volume = volume
            if !songPages.isPlaying {
                songPages.play()
            }
        }
    }

    func pausePagesMusic() {
        audioQueue.async { [self] in
            if usingAppleMusic {
                Task { @MainActor in
                    ApplicationMusicPlayer.shared.pause()
                }
            }
            songPages?.pause()
        }
    }

    func setPagesVolume(_ volume: Float) {
        audioQueue.async { [self] in
            if usingAppleMusic { return }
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
            isMuted = true
            if usingAppleMusic {
                Task { @MainActor in
                    ApplicationMusicPlayer.shared.pause()
                }
            }
            songGameplay?.stop()
            songPages?.stop()
            for player in effects.values {
                player.stop()
            }
        }
    }

    private func startAppleMusicIfAvailable() {
        guard !appleMusicCheckStarted else { return }
        appleMusicCheckStarted = true

        #if targetEnvironment(simulator)
        return
        #else
        Task { [weak self] in
            let authStatus = await MusicAuthorization.request()
            guard authStatus == .authorized else { return }

            do {
                let subscription = try await MusicSubscription.current
                guard subscription.canPlayCatalogContent else { return }

                var request = MusicCatalogSearchRequest(term: "Christmas Classics", types: [Song.self])
                request.limit = 20
                let response = try await request.response()
                guard !response.songs.isEmpty else { return }

                await MainActor.run {
                    let player = ApplicationMusicPlayer.shared
                    player.queue = ApplicationMusicPlayer.Queue(for: response.songs)
                    player.state.repeatMode = .all
                    player.state.shuffleMode = .songs
                }

                guard let self else { return }
                let shouldPlay: Bool = await withCheckedContinuation { cont in
                    self.audioQueue.async {
                        self.usingAppleMusic = true
                        self.songGameplay?.stop()
                        self.songPages?.stop()
                        cont.resume(returning: !self.isMuted)
                    }
                }
                if shouldPlay {
                    try await ApplicationMusicPlayer.shared.play()
                }
            } catch {
                // Keep local .caf music fallback on any MusicKit error
            }
        }
        #endif
    }
}

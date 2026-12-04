//
//  SoundManager.swift
//  Santa-Claus-Swift
//
//  Modern AVFoundation + MusicKit replacement for Sounds.m and AppController audio setup.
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

enum SantaVoiceClip: String, CaseIterable, Sendable {
    case intro = "santa_intro"
    case instructions = "santa_instructions"
    case roundComplete = "santa_round"
    case newRecord = "santa_record"
    case storm = "santa_storm"
    case catch1 = "santa_catch_1"
    case catch2 = "santa_catch_2"
    case catch3 = "santa_catch_3"
    case catch4 = "santa_catch_4"
    case catch5 = "santa_catch_5"
    case hit1 = "santa_hit_1"
    case hit2 = "santa_hit_2"
    case hit3 = "santa_hit_3"
    case grab1 = "santa_grab_1"
    case grab2 = "santa_grab_2"
    case grab3 = "santa_grab_3"
    case grab4 = "santa_grab_4"

    static let catches: [SantaVoiceClip] = [.catch1, .catch2, .catch3, .catch4, .catch5]
    static let hits: [SantaVoiceClip] = [.hit1, .hit2, .hit3]
    static let grabs: [SantaVoiceClip] = [.grab1, .grab2, .grab3, .grab4]
}

enum MusicSourceMode: String, CaseIterable, Sendable {
    case appleMusic
    case local
    case off

    var localizedTitle: String {
        switch self {
        case .appleMusic: return NSLocalizedString("music_mode_apple", comment: "")
        case .local: return NSLocalizedString("music_mode_local", comment: "")
        case .off: return NSLocalizedString("music_mode_off", comment: "")
        }
    }
}

final class SoundManager: @unchecked Sendable {
    static let shared = SoundManager()

    private static let modeKey = "musicSourceMode"

    private let audioQueue = DispatchQueue(label: "biz.dsei.SantaClausSwift.audio", qos: .userInitiated)
    private var songGameplay: AVAudioPlayer?
    private var songPages: AVAudioPlayer?
    private var santaVoicePlayer: AVAudioPlayer?
    private var lastSpeechTime: CFAbsoluteTime = 0
    private var voiceRestoreWorkItem: DispatchWorkItem?
    private let musicMixScale: Float = 0.26
    private let musicDuckVolume: Float = 0.08
    private var effects: [GameSound: AVAudioPlayer] = [:]
    private var usingAppleMusic: Bool = false
    private var appleMusicCheckStarted: Bool = false
    private var isMuted: Bool = false
    private(set) var sourceMode: MusicSourceMode

    @MainActor var onAppleMusicStateChanged: ((Bool) -> Void)?

    private init() {
        if let raw = UserDefaults.standard.string(forKey: Self.modeKey),
           let saved = MusicSourceMode(rawValue: raw) {
            self.sourceMode = saved
        } else {
            self.sourceMode = .appleMusic
        }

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
            switch sourceMode {
            case .off:
                return
            case .local:
                startLocalGameplay(volume: volume)
            case .appleMusic:
                if usingAppleMusic {
                    Task { @MainActor in
                        try? await ApplicationMusicPlayer.shared.play()
                    }
                    return
                }
                #if !targetEnvironment(simulator)
                if MusicAuthorization.currentStatus == .authorized {
                    // Already authorized: give MusicKit 1.8s before falling back to local music
                    startAppleMusicIfAvailable()
                    audioQueue.asyncAfter(deadline: .now() + 1.8) { [weak self] in
                        guard let self else { return }
                        if !self.usingAppleMusic && !self.isMuted && self.sourceMode == .appleMusic {
                            self.startLocalGameplay(volume: volume)
                        }
                    }
                } else {
                    startLocalGameplay(volume: volume)
                    startAppleMusicIfAvailable()
                }
                #else
                startLocalGameplay(volume: volume)
                #endif
            }
        }
    }

    private func startLocalGameplay(volume: Float) {
        guard let songGameplay else { return }
        let targetVol = (santaVoicePlayer?.isPlaying == true) ? musicDuckVolume : (volume * musicMixScale)
        songGameplay.volume = targetVol
        if !songGameplay.isPlaying {
            songGameplay.play()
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
            if usingAppleMusic || sourceMode == .off { return }
            let targetVol = (santaVoicePlayer?.isPlaying == true) ? min(musicDuckVolume, volume * musicMixScale) : (volume * musicMixScale)
            songGameplay?.volume = targetVol
        }
    }

    func playPagesMusic(volume: Float = 1.0) {
        audioQueue.async { [self] in
            isMuted = false
            if sourceMode == .off { return }
            if usingAppleMusic {
                Task { @MainActor in
                    try? await ApplicationMusicPlayer.shared.play()
                }
                return
            }
            guard let songPages else { return }
            songPages.volume = volume * musicMixScale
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
            if usingAppleMusic || sourceMode == .off { return }
            songPages?.volume = volume * musicMixScale
        }
    }

    func playEffect(_ sound: GameSound) {
        audioQueue.async { [self] in
            guard let player = effects[sound] else { return }
            player.currentTime = 0
            player.play()
        }
    }

    func playSantaClip(_ clip: SantaVoiceClip, minCooldown: TimeInterval = 2.8, interrupt: Bool = false) {
        audioQueue.async { [self] in
            if isMuted { return }
            let now = CFAbsoluteTimeGetCurrent()
            if !interrupt {
                if now - lastSpeechTime < minCooldown { return }
                if santaVoicePlayer?.isPlaying == true { return }
            }
            lastSpeechTime = now

            let isFrench = Locale.preferredLanguages.first?.hasPrefix("fr") ?? true
            let suffix = isFrench ? "fr" : "en"
            let name = "\(clip.rawValue)_\(suffix)"
            guard let url = Bundle.main.url(forResource: name, withExtension: "m4a") else { return }

            santaVoicePlayer?.stop()
            voiceRestoreWorkItem?.cancel()
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.volume = 1.0
                player.prepareToPlay()
                if !usingAppleMusic && sourceMode != .off {
                    songGameplay?.setVolume(musicDuckVolume, fadeDuration: 0.15)
                    songPages?.setVolume(musicDuckVolume, fadeDuration: 0.15)
                }
                player.play()
                santaVoicePlayer = player
                let item = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    if !self.usingAppleMusic && self.sourceMode != .off && !self.isMuted {
                        self.songGameplay?.setVolume(self.musicMixScale, fadeDuration: 0.45)
                        self.songPages?.setVolume(self.musicMixScale, fadeDuration: 0.45)
                    }
                }
                voiceRestoreWorkItem = item
                audioQueue.asyncAfter(deadline: .now() + player.duration + 0.05, execute: item)
            }
        }
    }

    func stopSantaVoice() {
        audioQueue.async { [self] in
            voiceRestoreWorkItem?.cancel()
            santaVoicePlayer?.stop()
            santaVoicePlayer = nil
            if !usingAppleMusic && sourceMode != .off && !isMuted {
                songGameplay?.setVolume(musicMixScale, fadeDuration: 0.3)
                songPages?.setVolume(musicMixScale, fadeDuration: 0.3)
            }
        }
    }

    func stopAll() {
        audioQueue.async { [self] in
            isMuted = true
            santaVoicePlayer?.stop()
            santaVoicePlayer = nil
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

    // MARK: - User Music Controls

    @MainActor
    var isAppleMusicPlaying: Bool {
        sourceMode == .appleMusic && usingAppleMusic && ApplicationMusicPlayer.shared.state.playbackStatus == .playing
    }

    @MainActor
    var currentAppleMusicTitle: String? {
        guard sourceMode == .appleMusic && usingAppleMusic,
              let entry = ApplicationMusicPlayer.shared.queue.currentEntry else {
            return nil
        }
        if let sub = entry.subtitle, !sub.isEmpty {
            return "\(entry.title) — \(sub)"
        }
        return entry.title
    }

    func skipToNextTrack() {
        Task { @MainActor in
            try? await ApplicationMusicPlayer.shared.skipToNextEntry()
        }
    }

    func setMusicSourceMode(_ mode: MusicSourceMode) {
        UserDefaults.standard.set(mode.rawValue, forKey: Self.modeKey)
        audioQueue.async { [self] in
            sourceMode = mode
            switch mode {
            case .off:
                usingAppleMusic = false
                songGameplay?.stop()
                songPages?.stop()
                Task { @MainActor in
                    ApplicationMusicPlayer.shared.pause()
                    self.onAppleMusicStateChanged?(false)
                }
            case .local:
                usingAppleMusic = false
                Task { @MainActor in
                    ApplicationMusicPlayer.shared.pause()
                    self.onAppleMusicStateChanged?(false)
                }
                if !isMuted {
                    startLocalGameplay(volume: 1.0)
                }
            case .appleMusic:
                appleMusicCheckStarted = false
                if !isMuted {
                    playGameplayMusic(volume: 1.0)
                }
            }
        }
    }

    // MARK: - Apple Music Playlist Loader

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

                // Prefer a curated Christmas playlist localized to the user's language
                let isFrench = Locale.current.language.languageCode?.identifier == "fr"
                let playlistTerms = isFrench
                    ? ["Classiques de Noël", "Christmas Classics", "Christmas Hits"]
                    : ["Christmas Classics", "Christmas Hits"]

                var loadedSongs: [Song] = []
                for term in playlistTerms {
                    var plReq = MusicCatalogSearchRequest(term: term, types: [Playlist.self])
                    plReq.limit = 5
                    let plResp = try await plReq.response()
                    for playlist in plResp.playlists {
                        if let detailed = try? await playlist.with([.tracks]),
                           let tracks = detailed.tracks {
                            let valid = tracks.compactMap { track -> Song? in
                                guard case .song(let song) = track,
                                      !song.id.rawValue.isEmpty else { return nil }
                                return song
                            }
                            if valid.count >= 8 {
                                loadedSongs = Array(valid.prefix(25))
                                break
                            }
                        }
                    }
                    if !loadedSongs.isEmpty { break }
                }

                if loadedSongs.isEmpty {
                    var songReq = MusicCatalogSearchRequest(term: "Christmas Classics", types: [Song.self])
                    songReq.limit = 25
                    let songResp = try await songReq.response()
                    loadedSongs = songResp.songs.filter { !$0.id.rawValue.isEmpty }
                }

                guard !loadedSongs.isEmpty else { return }

                let queueSongs = MusicItemCollection(loadedSongs)
                await MainActor.run {
                    let player = ApplicationMusicPlayer.shared
                    player.queue = ApplicationMusicPlayer.Queue(for: queueSongs)
                    player.state.repeatMode = .all
                    player.state.shuffleMode = .songs
                }

                guard let self else { return }
                let shouldPlay: Bool = await withCheckedContinuation { cont in
                    self.audioQueue.async {
                        guard self.sourceMode == .appleMusic else {
                            cont.resume(returning: false)
                            return
                        }
                        self.usingAppleMusic = true
                        // Smooth fade-out of local music if it started playing
                        if let gp = self.songGameplay, gp.isPlaying {
                            gp.setVolume(0, fadeDuration: 0.6)
                            self.audioQueue.asyncAfter(deadline: .now() + 0.65) { [weak gp] in
                                gp?.stop()
                            }
                        }
                        if let pg = self.songPages, pg.isPlaying {
                            pg.setVolume(0, fadeDuration: 0.6)
                            self.audioQueue.asyncAfter(deadline: .now() + 0.65) { [weak pg] in
                                pg?.stop()
                            }
                        }
                        cont.resume(returning: !self.isMuted)
                    }
                }
                if shouldPlay {
                    try await ApplicationMusicPlayer.shared.play()
                    await MainActor.run {
                        self.onAppleMusicStateChanged?(true)
                    }
                }
            } catch {
                // Keep local .caf music fallback on any MusicKit error
                guard let self else { return }
                self.audioQueue.async {
                    self.usingAppleMusic = false
                    if !self.isMuted && self.sourceMode == .appleMusic {
                        self.startLocalGameplay(volume: 1.0)
                    }
                }
            }
        }
        #endif
    }
}

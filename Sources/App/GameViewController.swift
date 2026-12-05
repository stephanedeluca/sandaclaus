//
//  GameViewController.swift
//  Santa-Claus-Swift
//

import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class GameViewController: UIViewController {
    private var gameView: MetalGameView!
    private let splashOverlayView = UIImageView(image: UIImage(named: "loading.png"))
    private let fpsGraphView = FPSGraphView()
    private let debugToggleButton = UIButton(type: .system)
    private let skipTrackButton = UIButton(type: .system)
    private let modeToggleButton = UIButton(type: .system)
    private let globesBarButton = UIButton(type: .system)
    private let settingsBarButton = UIButton(type: .system)
    private let topAppBar = UIStackView()
    private let topLeftAppBar = UIStackView()
    private let soundBarButton = UIButton(type: .system)
    private let viewZoomBarButton = UIButton(type: .system)
    private let globeTitleLabel = UILabel()
    private let challengeBannerLabel = UILabel()
    private let factToastLabel = UILabel()
    private static let savedDebugKey = "debugModeEnabled"
    private var isDebugMode: Bool = false

    override var prefersStatusBarHidden: Bool { true }

    override func loadView() {
        gameView = MetalGameView(frame: UIScreen.main.bounds, device: nil)
        view = gameView
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        splashOverlayView.translatesAutoresizingMaskIntoConstraints = false
        splashOverlayView.contentMode = .scaleAspectFill
        splashOverlayView.clipsToBounds = true
        view.addSubview(splashOverlayView)
        NSLayoutConstraint.activate([
            splashOverlayView.topAnchor.constraint(equalTo: view.topAnchor),
            splashOverlayView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            splashOverlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splashOverlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        debugToggleButton.translatesAutoresizingMaskIntoConstraints = false
        debugToggleButton.titleLabel?.font = .monospacedSystemFont(ofSize: 11, weight: .bold)
        debugToggleButton.layer.cornerRadius = 10
        debugToggleButton.layer.borderWidth = 1
        debugToggleButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        debugToggleButton.addTarget(self, action: #selector(toggleDebugMode), for: .touchUpInside)
        debugToggleButton.layer.zPosition = 1000
        view.addSubview(debugToggleButton)

        fpsGraphView.translatesAutoresizingMaskIntoConstraints = false
        fpsGraphView.layer.zPosition = 1000
        view.addSubview(fpsGraphView)

        let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)

        skipTrackButton.setImage(UIImage(systemName: "forward.end.fill", withConfiguration: cfg), for: .normal)
        skipTrackButton.tintColor = .white
        skipTrackButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 5, bottom: 4, right: 5)
        skipTrackButton.isHidden = !SoundManager.shared.isAppleMusicPlaying
        skipTrackButton.addTarget(self, action: #selector(skipTrackTapped), for: .touchUpInside)

        modeToggleButton.translatesAutoresizingMaskIntoConstraints = false
        modeToggleButton.titleLabel?.font = UIFont(name: "Chalkduster", size: 10.5) ?? .monospacedSystemFont(ofSize: 10.5, weight: .bold)
        modeToggleButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        modeToggleButton.addTarget(self, action: #selector(toggleGameplayMode), for: .touchUpInside)
        updateModeToggleAppearance()

        globesBarButton.setImage(UIImage(systemName: "snow", withConfiguration: cfg), for: .normal)
        globesBarButton.tintColor = .white
        globesBarButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        globesBarButton.addTarget(self, action: #selector(openGlobesTapped), for: .touchUpInside)

        settingsBarButton.setImage(UIImage(systemName: "gearshape.fill", withConfiguration: cfg), for: .normal)
        settingsBarButton.tintColor = .white
        settingsBarButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        settingsBarButton.addTarget(self, action: #selector(openSettingsTapped), for: .touchUpInside)

        topAppBar.translatesAutoresizingMaskIntoConstraints = false
        topAppBar.axis = .horizontal
        topAppBar.alignment = .center
        topAppBar.spacing = 4
        topAppBar.backgroundColor = UIColor(white: 0.06, alpha: 0.36)
        topAppBar.layer.cornerRadius = 12
        topAppBar.layer.borderWidth = 1
        topAppBar.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        topAppBar.isLayoutMarginsRelativeArrangement = true
        topAppBar.layoutMargins = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)
        topAppBar.layer.zPosition = 1000
        topAppBar.addArrangedSubview(modeToggleButton)
        topAppBar.addArrangedSubview(globesBarButton)
        topAppBar.addArrangedSubview(settingsBarButton)
        view.addSubview(topAppBar)

        soundBarButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        soundBarButton.addTarget(self, action: #selector(toggleSoundTapped), for: .touchUpInside)

        viewZoomBarButton.setImage(UIImage(systemName: "arrow.down.right.and.arrow.up.left", withConfiguration: cfg), for: .normal)
        viewZoomBarButton.tintColor = .white
        viewZoomBarButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        viewZoomBarButton.addTarget(self, action: #selector(toggleZoomTapped), for: .touchUpInside)

        topLeftAppBar.translatesAutoresizingMaskIntoConstraints = false
        topLeftAppBar.axis = .horizontal
        topLeftAppBar.alignment = .center
        topLeftAppBar.spacing = 4
        topLeftAppBar.backgroundColor = UIColor(white: 0.06, alpha: 0.36)
        topLeftAppBar.layer.cornerRadius = 12
        topLeftAppBar.layer.borderWidth = 1
        topLeftAppBar.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        topLeftAppBar.isLayoutMarginsRelativeArrangement = true
        topLeftAppBar.layoutMargins = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)
        topLeftAppBar.layer.zPosition = 1000
        topLeftAppBar.addArrangedSubview(skipTrackButton)
        topLeftAppBar.addArrangedSubview(soundBarButton)
        topLeftAppBar.addArrangedSubview(viewZoomBarButton)
        view.addSubview(topLeftAppBar)
        updateSoundBarAppearance()

        globeTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        globeTitleLabel.font = UIFont(name: "Chalkduster", size: 12.5) ?? .systemFont(ofSize: 12.5, weight: .bold)
        globeTitleLabel.textColor = UIColor(red: 1.0, green: 0.94, blue: 0.72, alpha: 0.95)
        globeTitleLabel.textAlignment = .center
        globeTitleLabel.layer.shadowColor = UIColor.black.cgColor
        globeTitleLabel.layer.shadowRadius = 2
        globeTitleLabel.layer.shadowOpacity = 0.8
        globeTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        globeTitleLabel.layer.zPosition = 999
        globeTitleLabel.text = SnowGlobeTheme.current.title
        view.addSubview(globeTitleLabel)

        challengeBannerLabel.translatesAutoresizingMaskIntoConstraints = false
        challengeBannerLabel.font = UIFont(name: "Chalkduster", size: 11.5) ?? .systemFont(ofSize: 11.5, weight: .semibold)
        challengeBannerLabel.textColor = .white
        challengeBannerLabel.textAlignment = .center
        challengeBannerLabel.backgroundColor = UIColor(white: 0.04, alpha: 0.56)
        challengeBannerLabel.layer.cornerRadius = 10
        challengeBannerLabel.layer.masksToBounds = true
        challengeBannerLabel.layer.borderWidth = 1
        challengeBannerLabel.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        challengeBannerLabel.layer.zPosition = 999
        view.addSubview(challengeBannerLabel)

        factToastLabel.translatesAutoresizingMaskIntoConstraints = false
        factToastLabel.font = UIFont(name: "Chalkduster", size: 12.0) ?? .systemFont(ofSize: 12.5, weight: .medium)
        factToastLabel.textColor = UIColor(red: 1.0, green: 0.96, blue: 0.80, alpha: 1)
        factToastLabel.textAlignment = .center
        factToastLabel.numberOfLines = 0
        factToastLabel.backgroundColor = UIColor(red: 0.05, green: 0.14, blue: 0.24, alpha: 0.86)
        factToastLabel.layer.cornerRadius = 12
        factToastLabel.layer.masksToBounds = true
        factToastLabel.layer.borderWidth = 1.2
        factToastLabel.layer.borderColor = UIColor.systemYellow.withAlphaComponent(0.7).cgColor
        factToastLabel.layer.zPosition = 1000
        factToastLabel.isHidden = true
        view.addSubview(factToastLabel)

        NSLayoutConstraint.activate([
            topLeftAppBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 16),
            topLeftAppBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            topLeftAppBar.heightAnchor.constraint(equalToConstant: 28),

            topAppBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 16),
            topAppBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            topAppBar.heightAnchor.constraint(equalToConstant: 28),

            globeTitleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            globeTitleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            challengeBannerLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 64),
            challengeBannerLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            challengeBannerLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -24),
            challengeBannerLabel.heightAnchor.constraint(equalToConstant: 24),

            debugToggleButton.topAnchor.constraint(equalTo: challengeBannerLabel.bottomAnchor, constant: 6),
            debugToggleButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 10),

            factToastLabel.topAnchor.constraint(equalTo: challengeBannerLabel.bottomAnchor, constant: 6),
            factToastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            factToastLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -32),

            fpsGraphView.topAnchor.constraint(equalTo: challengeBannerLabel.bottomAnchor, constant: 6),
            fpsGraphView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            fpsGraphView.widthAnchor.constraint(equalToConstant: 204),
            fpsGraphView.heightAnchor.constraint(equalToConstant: 294),
        ])
        SoundManager.shared.onAppleMusicStateChanged = { [weak self] active in
            self?.skipTrackButton.isHidden = !active
        }
        fpsGraphView.onHourChanged = { hour in
            CelestialLightingManager.shared.overrideHour = hour
        }
        gameView.onFrameDelta = { [weak self] rawDt in
            guard let self else { return }
            self.fpsGraphView.record(dt: rawDt)
            // Instruction dialogs must sit above every layer: fade out UIKit overlays meanwhile
            let overlayAlpha: CGFloat = Bulb.isDialogVisible ? 0 : 1
            for v in [self.fpsGraphView, self.debugToggleButton, self.topAppBar, self.topLeftAppBar, self.globeTitleLabel, self.challengeBannerLabel, self.factToastLabel] as [UIView] where v.alpha != overlayAlpha {
                UIView.animate(withDuration: 0.2) { v.alpha = overlayAlpha }
            }
            self.globeTitleLabel.text = SnowGlobeTheme.current.title
            let gp = GlobeGameplay.shared
            if let ev = gp.eventBanner {
                self.challengeBannerLabel.text = "  \(ev)  "
                self.challengeBannerLabel.backgroundColor = UIColor(red: 0.72, green: 0.42, blue: 0.04, alpha: 0.85)
            } else {
                self.challengeBannerLabel.text = "  \(gp.hudStatusText)  "
                self.challengeBannerLabel.backgroundColor = UIColor(white: 0.04, alpha: 0.56)
            }
            if let fact = gp.activeFactToast {
                self.factToastLabel.text = "  💡 \(fact)  "
                self.factToastLabel.isHidden = false
            } else {
                self.factToastLabel.isHidden = true
            }
            if !self.splashOverlayView.isHidden && Game.shared.textureSplash != nil {
                UIView.animate(withDuration: 0.15, animations: {
                    self.splashOverlayView.alpha = 0
                }, completion: { _ in
                    self.splashOverlayView.isHidden = true
                })
            }
        }
        applyDebugModeState()

        Game.shared.onIntroCompleted = { [weak self] in
            guard let self else { return }
            self.isDebugMode = UserDefaults.standard.bool(forKey: Self.savedDebugKey)
            self.applyDebugModeState()
        }

        Game.shared.onShareRequested = { [weak self] score, bestScore in
            self?.presentShareSheet(score: score, bestScore: bestScore)
        }

        if !Game.shared.screen.prefsMute && Game.shared.screen.prefsMusic {
            SoundManager.shared.playGameplayMusic(volume: 1.0)
        }
    }

    @objc private func skipTrackTapped() {
        SoundManager.shared.skipToNextTrack()
    }

    @objc private func toggleSoundTapped() {
        if Game.shared.screen.prefsMute {
            Game.shared.unmute()
        } else {
            Game.shared.mute()
        }
        updateSoundBarAppearance()
    }

    private func updateSoundBarAppearance() {
        let cfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        let muted = Game.shared.screen.prefsMute
        soundBarButton.setImage(UIImage(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill", withConfiguration: cfg), for: .normal)
        soundBarButton.tintColor = muted ? .systemRed : .white
    }

    @objc private func toggleZoomTapped() {
        let zoomedIn = gameView.toggleZoomView()
        let cfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        viewZoomBarButton.setImage(UIImage(systemName: zoomedIn ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", withConfiguration: cfg), for: .normal)
    }

    @objc private func openGlobesTapped() {
        Game.shared.gamePaused = true
        let picker = SnowGlobePickerViewController()
        picker.onDismiss = {
            Game.shared.gamePaused = false
        }
        picker.modalPresentationStyle = .pageSheet
        if let sheet = picker.sheetPresentationController {
            sheet.detents = [.medium()]
        }
        present(picker, animated: true)
    }

    @objc private func openSettingsTapped() {
        Game.shared.gamePaused = true
        let settings = AudioSettingsViewController()
        settings.onDismiss = {
            Game.shared.gamePaused = false
        }
        settings.modalPresentationStyle = .pageSheet
        if let sheet = settings.sheetPresentationController {
            sheet.detents = [.medium()]
        }
        present(settings, animated: true)
    }

    @objc private func toggleGameplayMode() {
        GlobeGameplay.shared.mode = (GlobeGameplay.shared.mode == .arcade) ? .zen : .arcade
        updateModeToggleAppearance()
    }

    private func updateModeToggleAppearance() {
        let isZen = (GlobeGameplay.shared.mode == .zen)
        modeToggleButton.setTitle(isZen ? "ZEN ∞" : "DÉFI ⏱", for: .normal)
        modeToggleButton.setTitleColor(isZen ? .systemCyan : .systemYellow, for: .normal)
        modeToggleButton.backgroundColor = .clear
    }

    @objc private func toggleDebugMode() {
        isDebugMode.toggle()
        UserDefaults.standard.set(isDebugMode, forKey: Self.savedDebugKey)
        applyDebugModeState()
    }

    private var appBuildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    private var appVersionSummary: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "v\(short) (build \(appBuildNumber))"
    }

    private func applyDebugModeState() {
        fpsGraphView.isHidden = !isDebugMode
        view.bringSubviewToFront(fpsGraphView)
        view.bringSubviewToFront(debugToggleButton)
        view.bringSubviewToFront(skipTrackButton)
        Game.shared.debugMode = isDebugMode
        if isDebugMode {
            debugToggleButton.setTitle("DBG ON · #\(appBuildNumber)", for: .normal)
            debugToggleButton.setTitleColor(.systemGreen, for: .normal)
            debugToggleButton.backgroundColor = UIColor(white: 0.05, alpha: 0.72)
            debugToggleButton.layer.borderColor = UIColor.systemGreen.withAlphaComponent(0.7).cgColor
        } else {
            debugToggleButton.setTitle("DBG OFF · #\(appBuildNumber)", for: .normal)
            debugToggleButton.setTitleColor(UIColor(white: 0.85, alpha: 0.9), for: .normal)
            debugToggleButton.backgroundColor = UIColor(white: 0.05, alpha: 0.45)
            debugToggleButton.layer.borderColor = UIColor(white: 0.5, alpha: 0.5).cgColor
        }
    }

    private func presentShareSheet(score: UInt, bestScore: UInt) {
        Game.shared.gamePaused = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let subtitle = String(format: NSLocalizedString("info_subtitle", comment: ""), Int(score), Int(bestScore))
            var infoMessage = "\(subtitle)\n\(self.appVersionSummary)"
            if let trackTitle = SoundManager.shared.currentAppleMusicTitle {
                infoMessage += "\n♪ \(trackTitle)"
            }
            let menu = UIAlertController(
                title: NSLocalizedString("info_title", comment: ""),
                message: infoMessage,
                preferredStyle: .actionSheet
            )

            if SoundManager.shared.sourceMode == .appleMusic {
                menu.addAction(UIAlertAction(title: NSLocalizedString("info_next_track", comment: ""), style: .default) { _ in
                    SoundManager.shared.skipToNextTrack()
                    Game.shared.gamePaused = false
                })
            }

            let modes = MusicSourceMode.allCases
            let currentIdx = modes.firstIndex(of: SoundManager.shared.sourceMode) ?? 0
            let nextMode = modes[(currentIdx + 1) % modes.count]
            let musicTitle = String(format: NSLocalizedString("info_music_source", comment: ""), SoundManager.shared.sourceMode.localizedTitle)
            menu.addAction(UIAlertAction(title: musicTitle, style: .default) { _ in
                SoundManager.shared.setMusicSourceMode(nextMode)
                Game.shared.gamePaused = false
            })

            menu.addAction(UIAlertAction(title: NSLocalizedString("info_share", comment: ""), style: .default) { [weak self] _ in
                guard let self else { return }
                let message = String(format: NSLocalizedString("share_message", comment: ""), Int(score), Int(bestScore))
                let activityVC = UIActivityViewController(activityItems: [message], applicationActivities: nil)
                activityVC.completionWithItemsHandler = { _, _, _, _ in
                    Task { @MainActor in
                        Game.shared.gamePaused = false
                    }
                }
                if let popover = activityVC.popoverPresentationController {
                    popover.sourceView = self.view
                    popover.sourceRect = CGRect(x: self.view.bounds.maxX - 24, y: self.view.bounds.maxY - 24, width: 1, height: 1)
                }
                self.present(activityVC, animated: true)
            })

            menu.addAction(UIAlertAction(title: NSLocalizedString("info_choose_globe", comment: ""), style: .default) { [weak self] _ in
                guard let self else { return }
                let picker = SnowGlobePickerViewController()
                picker.onDismiss = {
                    Game.shared.gamePaused = false
                }
                picker.modalPresentationStyle = .formSheet
                if let sheet = picker.sheetPresentationController {
                    sheet.detents = [.medium()]
                    sheet.prefersGrabberVisible = true
                }
                self.present(picker, animated: true)
            })

            menu.addAction(UIAlertAction(title: NSLocalizedString("info_settings", comment: ""), style: .default) { [weak self] _ in
                guard let self else { return }
                let settingsVC = AudioSettingsViewController()
                settingsVC.onDismiss = {
                    Game.shared.gamePaused = false
                }
                settingsVC.modalPresentationStyle = .formSheet
                if let sheet = settingsVC.sheetPresentationController {
                    sheet.detents = [.medium()]
                    sheet.prefersGrabberVisible = true
                }
                self.present(settingsVC, animated: true)
            })

            menu.addAction(UIAlertAction(title: NSLocalizedString("info_credits", comment: ""), style: .default) { [weak self] _ in
                guard let self else { return }
                let credits = UIAlertController(
                    title: NSLocalizedString("info_credits", comment: ""),
                    message: NSLocalizedString("credits_body", comment: ""),
                    preferredStyle: .alert
                )
                credits.addAction(UIAlertAction(title: NSLocalizedString("info_close", comment: ""), style: .default) { _ in
                    Game.shared.gamePaused = false
                })
                self.present(credits, animated: true)
            })

            menu.addAction(UIAlertAction(title: NSLocalizedString("info_close", comment: ""), style: .cancel) { _ in
                Game.shared.gamePaused = false
            })

            if let popover = menu.popoverPresentationController {
                popover.sourceView = self.view
                popover.sourceRect = CGRect(x: self.view.bounds.maxX - 24, y: self.view.bounds.maxY - 24, width: 1, height: 1)
            }
            self.present(menu, animated: true)
        }
    }
}

@MainActor
private final class AudioSettingsViewController: UIViewController {
    var onDismiss: (() -> Void)?

    private let voiceSlider = UISlider()
    private let voiceValueLabel = UILabel()
    private let musicSlider = UISlider()
    private let musicValueLabel = UILabel()
    private let systemVolumeView = MPVolumeView(frame: .zero)
    private var isAppleMusicMode = false
    private var outputVolumeObs: NSKeyValueObservation?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let titleLabel = UILabel()
        titleLabel.text = NSLocalizedString("settings_title", comment: "")
        titleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let closeButton = UIButton(type: .system)
        closeButton.setTitle(NSLocalizedString("info_close", comment: ""), for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        let voiceTitle = makeTitleLabel(NSLocalizedString("settings_voice_volume", comment: ""))
        voiceValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        voiceValueLabel.textColor = .secondaryLabel
        voiceValueLabel.translatesAutoresizingMaskIntoConstraints = false

        voiceSlider.minimumValue = 0
        voiceSlider.maximumValue = 1
        voiceSlider.value = SoundManager.shared.voiceVolume
        voiceSlider.tintColor = .systemRed
        voiceSlider.addTarget(self, action: #selector(voiceChanged), for: .valueChanged)
        voiceSlider.addTarget(self, action: #selector(voicePreview), for: [.touchUpInside, .touchUpOutside])
        voiceSlider.translatesAutoresizingMaskIntoConstraints = false

        let musicTitle = makeTitleLabel(NSLocalizedString("settings_music_volume", comment: ""))
        musicValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        musicValueLabel.textColor = .secondaryLabel
        musicValueLabel.translatesAutoresizingMaskIntoConstraints = false

        let isAppleMusic = SoundManager.shared.isAppleMusicActive
        isAppleMusicMode = isAppleMusic
        musicSlider.minimumValue = 0
        musicSlider.maximumValue = 1
        musicSlider.value = SoundManager.shared.musicVolume
        musicSlider.tintColor = .systemGreen
        musicSlider.isHidden = isAppleMusic
        musicSlider.addTarget(self, action: #selector(musicChanged), for: .valueChanged)
        musicSlider.translatesAutoresizingMaskIntoConstraints = false

        systemVolumeView.showsVolumeSlider = true
        systemVolumeView.showsRouteButton = false
        systemVolumeView.tintColor = .systemGreen
        systemVolumeView.isHidden = !isAppleMusic
        systemVolumeView.translatesAutoresizingMaskIntoConstraints = false
        if isAppleMusic {
            outputVolumeObs = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.refreshLabels()
                }
            }
        }

        let appleMusicNote = UILabel()
        appleMusicNote.text = NSLocalizedString("settings_music_apple_note", comment: "")
        appleMusicNote.font = .systemFont(ofSize: 12, weight: .regular)
        appleMusicNote.textColor = .secondaryLabel
        appleMusicNote.numberOfLines = 0
        appleMusicNote.isHidden = !isAppleMusic
        appleMusicNote.translatesAutoresizingMaskIntoConstraints = false

        let resetButton = UIButton(type: .system)
        resetButton.setTitle(NSLocalizedString("settings_reset", comment: ""), for: .normal)
        resetButton.setTitleColor(.systemRed, for: .normal)
        resetButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        resetButton.addTarget(self, action: #selector(resetTapped), for: .touchUpInside)
        resetButton.translatesAutoresizingMaskIntoConstraints = false

        for v in [titleLabel, closeButton, voiceTitle, voiceValueLabel, voiceSlider, musicTitle, musicValueLabel, musicSlider, systemVolumeView, appleMusicNote, resetButton] {
            view.addSubview(v)
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            voiceTitle.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 28),
            voiceTitle.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            voiceValueLabel.centerYAnchor.constraint(equalTo: voiceTitle.centerYAnchor),
            voiceValueLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            voiceSlider.topAnchor.constraint(equalTo: voiceTitle.bottomAnchor, constant: 10),
            voiceSlider.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            voiceSlider.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            musicTitle.topAnchor.constraint(equalTo: voiceSlider.bottomAnchor, constant: 24),
            musicTitle.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            musicValueLabel.centerYAnchor.constraint(equalTo: musicTitle.centerYAnchor),
            musicValueLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            musicSlider.topAnchor.constraint(equalTo: musicTitle.bottomAnchor, constant: 10),
            musicSlider.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            musicSlider.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            systemVolumeView.topAnchor.constraint(equalTo: musicTitle.bottomAnchor, constant: 10),
            systemVolumeView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            systemVolumeView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            systemVolumeView.heightAnchor.constraint(equalToConstant: 34),

            appleMusicNote.topAnchor.constraint(equalTo: musicSlider.bottomAnchor, constant: 8),
            appleMusicNote.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            appleMusicNote.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            resetButton.topAnchor.constraint(equalTo: isAppleMusic ? appleMusicNote.bottomAnchor : musicSlider.bottomAnchor, constant: 24),
            resetButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])

        refreshLabels()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed {
            onDismiss?()
        }
    }

    private func makeTitleLabel(_ text: String) -> UILabel {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: 16, weight: .semibold)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        return lbl
    }

    private func refreshLabels() {
        voiceValueLabel.text = "\(Int(roundf(voiceSlider.value * 100))) %"
        if isAppleMusicMode {
            let sysVol = AVAudioSession.sharedInstance().outputVolume
            musicValueLabel.text = "\(Int(roundf(sysVol * 100))) % · iOS"
        } else {
            musicValueLabel.text = "\(Int(roundf(musicSlider.value * 100))) %"
        }
    }

    @objc private func voiceChanged() {
        SoundManager.shared.voiceVolume = voiceSlider.value
        refreshLabels()
    }

    @objc private func voicePreview() {
        SoundManager.shared.playSantaClip(.catch1, minCooldown: 0, interrupt: true)
    }

    @objc private func musicChanged() {
        SoundManager.shared.musicVolume = musicSlider.value
        refreshLabels()
    }

    @objc private func resetTapped() {
        voiceSlider.value = 1.0
        musicSlider.value = 0.35
        SoundManager.shared.voiceVolume = 1.0
        SoundManager.shared.musicVolume = 0.35
        refreshLabels()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

@MainActor
private final class SnowGlobePickerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onDismiss: (() -> Void)?
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let themes = SnowGlobeTheme.allCases

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground

        let titleLabel = UILabel()
        titleLabel.text = NSLocalizedString("globe_picker_title", comment: "")
        titleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let closeButton = UIButton(type: .system)
        closeButton.setTitle(NSLocalizedString("info_close", comment: ""), for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(titleLabel)
        view.addSubview(closeButton)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            tableView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed {
            onDismiss?()
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        themes.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "GlobeCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "GlobeCell")
        let theme = themes[indexPath.row]
        var cfg = cell.defaultContentConfiguration()
        cfg.text = theme.title
        cfg.secondaryText = theme.subtitle
        cfg.image = UIImage(systemName: "snow")?.withTintColor(theme.badgeColor, renderingMode: .alwaysOriginal)
        cell.contentConfiguration = cfg
        cell.accessoryType = (theme == SnowGlobeTheme.current) ? .checkmark : .none
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let newTheme = themes[indexPath.row]
        if newTheme != SnowGlobeTheme.current {
            SnowGlobeTheme.current = newTheme
            Game.shared.restartForNewGlobe()
            if let gvc = presentingViewController as? GameViewController,
               let metalView = gvc.view as? MetalGameView {
                metalView.restartIntro()
            }
        }
        tableView.reloadData()
        dismiss(animated: true)
    }
}

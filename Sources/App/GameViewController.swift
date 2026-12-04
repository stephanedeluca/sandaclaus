//
//  GameViewController.swift
//  Santa-Claus-Swift
//

import UIKit

@MainActor
final class GameViewController: UIViewController {
    private var gameView: MetalGameView!
    private let splashOverlayView = UIImageView(image: UIImage(named: "loading.png"))
    private let fpsGraphView = FPSGraphView()
    private let debugToggleButton = UIButton(type: .system)
    private let skipTrackButton = UIButton(type: .system)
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
        view.addSubview(debugToggleButton)

        fpsGraphView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(fpsGraphView)

        skipTrackButton.translatesAutoresizingMaskIntoConstraints = false
        skipTrackButton.setTitle("⏭", for: .normal)
        skipTrackButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        skipTrackButton.setTitleColor(.white, for: .normal)
        skipTrackButton.backgroundColor = UIColor(white: 0.05, alpha: 0.55)
        skipTrackButton.layer.cornerRadius = 14
        skipTrackButton.layer.borderWidth = 1
        skipTrackButton.layer.borderColor = UIColor.white.withAlphaComponent(0.3).cgColor
        skipTrackButton.isHidden = !SoundManager.shared.isAppleMusicPlaying
        skipTrackButton.addTarget(self, action: #selector(skipTrackTapped), for: .touchUpInside)
        view.addSubview(skipTrackButton)

        NSLayoutConstraint.activate([
            debugToggleButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 58),
            debugToggleButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),

            fpsGraphView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 58),
            fpsGraphView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            fpsGraphView.widthAnchor.constraint(equalToConstant: 204),
            fpsGraphView.heightAnchor.constraint(equalToConstant: 294),

            skipTrackButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -42),
            skipTrackButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10),
            skipTrackButton.widthAnchor.constraint(equalToConstant: 32),
            skipTrackButton.heightAnchor.constraint(equalToConstant: 28),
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

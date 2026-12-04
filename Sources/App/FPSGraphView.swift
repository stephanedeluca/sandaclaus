//
//  FPSGraphView.swift
//  Santa-Claus-Swift
//
//  Debugging HUD layer: live FPS curve + time-of-day slider + live Puppet physics controls.
//

import UIKit

@MainActor
final class FPSGraphView: UIView {
    private let maxSamples = 120
    private var samples: [Double] = []
    private var lastUpdateTime: CFTimeInterval = 0

    private let titleLabel = UILabel()
    private let buildLabel = UILabel()
    private let graphLayer = CAShapeLayer()
    private let fillLayer = CAShapeLayer()
    private let ref60Layer = CAShapeLayer()
    private let ref30Layer = CAShapeLayer()

    private let timeLabel = UILabel()
    private let timeSlider = UISlider()
    private let autoButton = UIButton(type: .system)
    private let physicsHeaderLabel = UILabel()
    private let razButton = UIButton(type: .system)

    private var dampLabel = UILabel()
    private var dampSlider = UISlider()
    private var gravLabel = UILabel()
    private var gravSlider = UISlider()
    private var fingerLabel = UILabel()
    private var fingerSlider = UISlider()
    private var speedLabel = UILabel()
    private var speedSlider = UISlider()
    private var lifeLabel = UILabel()
    private var lifeSlider = UISlider()
    private let axesLabel = UILabel()
    private let axesButton = UIButton(type: .system)

    private static let savedHourKey = "debugOverrideHour"
    var onHourChanged: ((Double?) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func makeMiniLabel() -> UILabel {
        let lbl = UILabel()
        lbl.font = UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium)
        lbl.textColor = UIColor(white: 0.9, alpha: 1)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        return lbl
    }

    private func makeMiniSlider(min: Float, max: Float, value: Float, tint: UIColor, action: Selector) -> UISlider {
        let s = UISlider()
        s.minimumValue = min
        s.maximumValue = max
        s.value = value
        s.minimumTrackTintColor = tint
        s.maximumTrackTintColor = UIColor.white.withAlphaComponent(0.22)
        s.transform = CGAffineTransform(scaleX: 0.78, y: 0.78)
        s.addTarget(self, action: action, for: .valueChanged)
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }

    private func setupUI() {
        isUserInteractionEnabled = true
        backgroundColor = UIColor.black.withAlphaComponent(0.72)
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        clipsToBounds = true

        titleLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.text = "FPS --"
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        buildLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
        buildLabel.textColor = .systemCyan
        buildLabel.textAlignment = .right
        buildLabel.text = "#\(buildNumber)"
        buildLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(buildLabel)

        timeLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .medium)
        timeLabel.textColor = UIColor(white: 0.9, alpha: 1)
        timeLabel.text = "Heure: Auto"
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(timeLabel)

        autoButton.setTitle("Auto", for: .normal)
        autoButton.titleLabel?.font = UIFont.systemFont(ofSize: 9.5, weight: .bold)
        autoButton.setTitleColor(.systemCyan, for: .normal)
        autoButton.addTarget(self, action: #selector(autoTapped), for: .touchUpInside)
        autoButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(autoButton)

        timeSlider.minimumValue = 0
        timeSlider.maximumValue = 24
        if let saved = UserDefaults.standard.object(forKey: Self.savedHourKey) as? Double {
            timeSlider.value = Float(saved)
            let hh = Int(saved) % 24
            let mm = Int((saved - floor(saved)) * 60.0)
            timeLabel.text = String(format: "%02d:%02d", hh, mm)
            CelestialLightingManager.shared.overrideHour = saved
        } else {
            let cal = Calendar.current
            let now = Date()
            let h = Float(cal.component(.hour, from: now))
            let m = Float(cal.component(.minute, from: now)) / 60.0
            timeSlider.value = h + m
            timeLabel.text = "Heure: Auto"
            CelestialLightingManager.shared.overrideHour = nil
        }
        timeSlider.minimumTrackTintColor = .systemOrange
        timeSlider.maximumTrackTintColor = UIColor.white.withAlphaComponent(0.25)
        timeSlider.transform = CGAffineTransform(scaleX: 0.82, y: 0.82)
        timeSlider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        timeSlider.translatesAutoresizingMaskIntoConstraints = false
        addSubview(timeSlider)

        let cfg = PuppetPhysicsSettings.shared
        physicsHeaderLabel.font = UIFont.systemFont(ofSize: 9, weight: .semibold)
        physicsHeaderLabel.textColor = UIColor(white: 0.72, alpha: 1)
        physicsHeaderLabel.text = "Physique Puppet"
        physicsHeaderLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(physicsHeaderLabel)

        razButton.setTitle("RAZ", for: .normal)
        razButton.titleLabel?.font = UIFont.systemFont(ofSize: 9.5, weight: .bold)
        razButton.setTitleColor(.systemRed, for: .normal)
        razButton.addTarget(self, action: #selector(razTapped), for: .touchUpInside)
        razButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(razButton)

        dampLabel = makeMiniLabel()
        dampLabel.text = String(format: "Damp %.3f", cfg.damping)
        dampSlider = makeMiniSlider(min: 0.75, max: 0.995, value: cfg.damping, tint: .systemTeal, action: #selector(physicsSliderChanged))

        gravLabel = makeMiniLabel()
        gravLabel.text = String(format: "Grav %.2f", cfg.gravityScale)
        gravSlider = makeMiniSlider(min: 0.0, max: 2.50, value: cfg.gravityScale, tint: .systemMint, action: #selector(physicsSliderChanged))

        fingerLabel = makeMiniLabel()
        fingerLabel.text = String(format: "Doigt %.1f", cfg.fingerPower)
        fingerSlider = makeMiniSlider(min: 0.5, max: 10.0, value: cfg.fingerPower, tint: .systemPink, action: #selector(physicsSliderChanged))

        speedLabel = makeMiniLabel()
        speedLabel.text = String(format: "Vmax %.1f", cfg.maxSpeed)
        speedSlider = makeMiniSlider(min: 0.5, max: 6.0, value: cfg.maxSpeed, tint: .systemYellow, action: #selector(physicsSliderChanged))

        lifeLabel = makeMiniLabel()
        lifeLabel.text = String(format: "Vie %.1f", cfg.autonomousLife)
        lifeSlider = makeMiniSlider(min: 0.0, max: 5.0, value: cfg.autonomousLife, tint: .systemOrange, action: #selector(physicsSliderChanged))

        for v in [dampLabel, dampSlider, gravLabel, gravSlider, fingerLabel, fingerSlider, speedLabel, speedSlider, lifeLabel, lifeSlider] {
            addSubview(v)
        }

        axesLabel.text = "Axe 3D"
        axesLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        axesLabel.textColor = UIColor(white: 0.9, alpha: 1)
        axesLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(axesLabel)

        axesButton.titleLabel?.font = UIFont.monospacedSystemFont(ofSize: 10, weight: .bold)
        axesButton.layer.cornerRadius = 6
        axesButton.layer.borderWidth = 1
        axesButton.addTarget(self, action: #selector(axesTapped), for: .touchUpInside)
        axesButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(axesButton)
        refreshAxesButton()

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: buildLabel.leadingAnchor, constant: -4),

            buildLabel.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            buildLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            timeLabel.topAnchor.constraint(equalTo: topAnchor, constant: 62),
            timeLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),

            autoButton.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            autoButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            timeSlider.topAnchor.constraint(equalTo: timeLabel.bottomAnchor, constant: 3),
            timeSlider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: -8),
            timeSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 8),
            timeSlider.heightAnchor.constraint(equalToConstant: 22),

            physicsHeaderLabel.topAnchor.constraint(equalTo: timeSlider.bottomAnchor, constant: 8),
            physicsHeaderLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),

            razButton.centerYAnchor.constraint(equalTo: physicsHeaderLabel.centerYAnchor),
            razButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            dampLabel.topAnchor.constraint(equalTo: physicsHeaderLabel.bottomAnchor, constant: 8),
            dampLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            dampLabel.widthAnchor.constraint(equalToConstant: 66),
            dampSlider.centerYAnchor.constraint(equalTo: dampLabel.centerYAnchor),
            dampSlider.leadingAnchor.constraint(equalTo: dampLabel.trailingAnchor, constant: -8),
            dampSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 8),
            dampSlider.heightAnchor.constraint(equalToConstant: 22),

            gravLabel.topAnchor.constraint(equalTo: dampLabel.bottomAnchor, constant: 13),
            gravLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            gravLabel.widthAnchor.constraint(equalToConstant: 66),
            gravSlider.centerYAnchor.constraint(equalTo: gravLabel.centerYAnchor),
            gravSlider.leadingAnchor.constraint(equalTo: gravLabel.trailingAnchor, constant: -8),
            gravSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 8),
            gravSlider.heightAnchor.constraint(equalToConstant: 22),

            fingerLabel.topAnchor.constraint(equalTo: gravLabel.bottomAnchor, constant: 13),
            fingerLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            fingerLabel.widthAnchor.constraint(equalToConstant: 66),
            fingerSlider.centerYAnchor.constraint(equalTo: fingerLabel.centerYAnchor),
            fingerSlider.leadingAnchor.constraint(equalTo: fingerLabel.trailingAnchor, constant: -8),
            fingerSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 8),
            fingerSlider.heightAnchor.constraint(equalToConstant: 22),

            speedLabel.topAnchor.constraint(equalTo: fingerLabel.bottomAnchor, constant: 13),
            speedLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            speedLabel.widthAnchor.constraint(equalToConstant: 66),
            speedSlider.centerYAnchor.constraint(equalTo: speedLabel.centerYAnchor),
            speedSlider.leadingAnchor.constraint(equalTo: speedLabel.trailingAnchor, constant: -8),
            speedSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 8),
            speedSlider.heightAnchor.constraint(equalToConstant: 22),

            lifeLabel.topAnchor.constraint(equalTo: speedLabel.bottomAnchor, constant: 13),
            lifeLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            lifeLabel.widthAnchor.constraint(equalToConstant: 66),
            lifeSlider.centerYAnchor.constraint(equalTo: lifeLabel.centerYAnchor),
            lifeSlider.leadingAnchor.constraint(equalTo: lifeLabel.trailingAnchor, constant: -8),
            lifeSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 8),
            lifeSlider.heightAnchor.constraint(equalToConstant: 22),

            axesLabel.topAnchor.constraint(equalTo: lifeLabel.bottomAnchor, constant: 14),
            axesLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            axesButton.centerYAnchor.constraint(equalTo: axesLabel.centerYAnchor),
            axesButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            axesButton.widthAnchor.constraint(equalToConstant: 46),
            axesButton.heightAnchor.constraint(equalToConstant: 22),
        ])

        ref60Layer.strokeColor = UIColor.systemGreen.withAlphaComponent(0.35).cgColor
        ref60Layer.lineWidth = 0.75
        ref60Layer.lineDashPattern = [3, 3]
        layer.addSublayer(ref60Layer)

        ref30Layer.strokeColor = UIColor.systemYellow.withAlphaComponent(0.35).cgColor
        ref30Layer.lineWidth = 0.75
        ref30Layer.lineDashPattern = [3, 3]
        layer.addSublayer(ref30Layer)

        fillLayer.strokeColor = nil
        fillLayer.fillColor = UIColor.systemGreen.withAlphaComponent(0.22).cgColor
        layer.addSublayer(fillLayer)

        graphLayer.fillColor = nil
        graphLayer.strokeColor = UIColor.systemGreen.cgColor
        graphLayer.lineWidth = 1.5
        graphLayer.lineJoin = .round
        graphLayer.lineCap = .round
        layer.addSublayer(graphLayer)
    }

    @objc private func sliderChanged() {
        let val = Double(timeSlider.value)
        let hh = Int(val) % 24
        let mm = Int((val - floor(val)) * 60.0)
        timeLabel.text = String(format: "%02d:%02d", hh, mm)
        UserDefaults.standard.set(val, forKey: Self.savedHourKey)
        onHourChanged?(val)
    }

    @objc private func autoTapped() {
        UserDefaults.standard.removeObject(forKey: Self.savedHourKey)
        let cal = Calendar.current
        let now = Date()
        timeSlider.value = Float(cal.component(.hour, from: now)) + Float(cal.component(.minute, from: now)) / 60.0
        timeLabel.text = "Heure: Auto"
        onHourChanged?(nil)
    }

    @objc private func axesTapped() {
        Game.shared.showDebugAxes.toggle()
        refreshAxesButton()
    }

    private func refreshAxesButton() {
        let on = Game.shared.showDebugAxes
        axesButton.setTitle(on ? "ON" : "OFF", for: .normal)
        axesButton.setTitleColor(on ? .systemGreen : UIColor(white: 0.72, alpha: 1), for: .normal)
        axesButton.backgroundColor = on
            ? UIColor.systemGreen.withAlphaComponent(0.18)
            : UIColor(white: 1, alpha: 0.08)
        axesButton.layer.borderColor = (on ? UIColor.systemGreen : UIColor(white: 1, alpha: 0.28)).cgColor
    }

    @objc private func physicsSliderChanged() {
        let cfg = PuppetPhysicsSettings.shared
        cfg.damping = dampSlider.value
        cfg.gravityScale = gravSlider.value
        cfg.fingerPower = fingerSlider.value
        cfg.maxSpeed = speedSlider.value
        cfg.autonomousLife = lifeSlider.value

        dampLabel.text = String(format: "Damp %.3f", cfg.damping)
        gravLabel.text = String(format: "Grav %.2f", cfg.gravityScale)
        fingerLabel.text = String(format: "Doigt %.1f", cfg.fingerPower)
        speedLabel.text = String(format: "Vmax %.1f", cfg.maxSpeed)
        lifeLabel.text = String(format: "Vie %.1f", cfg.autonomousLife)
    }

    @objc private func razTapped() {
        let cfg = PuppetPhysicsSettings.shared
        cfg.resetToDefaults()
        dampSlider.value = cfg.damping
        gravSlider.value = cfg.gravityScale
        fingerSlider.value = cfg.fingerPower
        speedSlider.value = cfg.maxSpeed
        lifeSlider.value = cfg.autonomousLife
        dampLabel.text = String(format: "Damp %.3f", cfg.damping)
        gravLabel.text = String(format: "Grav %.2f", cfg.gravityScale)
        fingerLabel.text = String(format: "Doigt %.1f", cfg.fingerPower)
        speedLabel.text = String(format: "Vmax %.1f", cfg.maxSpeed)
        lifeLabel.text = String(format: "Vie %.1f", cfg.autonomousLife)
    }

    func record(dt: CFTimeInterval) {
        guard dt > 0.0001 else { return }
        let fps = min(240.0, 1.0 / dt)
        samples.append(fps)
        if samples.count > maxSamples {
            samples.removeFirst(samples.count - maxSamples)
        }

        let now = CACurrentMediaTime()
        if now - lastUpdateTime >= 0.08 {
            lastUpdateTime = now
            refreshDisplay()
        }
    }

    private func refreshDisplay() {
        guard !samples.isEmpty else { return }
        let current = samples.last ?? 0
        let minVal = samples.min() ?? 0

        titleLabel.text = String(format: "%.0f FPS  min %.0f", current, minVal)

        let color: UIColor
        if current >= 55 {
            color = .systemGreen
        } else if current >= 30 {
            color = .systemYellow
        } else {
            color = .systemRed
        }
        graphLayer.strokeColor = color.cgColor
        fillLayer.fillColor = color.withAlphaComponent(0.22).cgColor

        let plotTop: CGFloat = 18
        let plotBottom: CGFloat = 58
        let plotHeight = max(1, plotBottom - plotTop)
        let plotWidth = max(1, bounds.width - 8)
        let leftPad: CGFloat = 4

        let maxScale: Double = (samples.max() ?? 60) > 70 ? 120.0 : 70.0

        func yForFPS(_ fps: Double) -> CGFloat {
            let norm = CGFloat(min(1.0, max(0.0, fps / maxScale)))
            return plotBottom - norm * plotHeight
        }

        let path60 = UIBezierPath()
        let y60 = yForFPS(60)
        path60.move(to: CGPoint(x: leftPad, y: y60))
        path60.addLine(to: CGPoint(x: leftPad + plotWidth, y: y60))
        ref60Layer.path = path60.cgPath

        let path30 = UIBezierPath()
        let y30 = yForFPS(30)
        path30.move(to: CGPoint(x: leftPad, y: y30))
        path30.addLine(to: CGPoint(x: leftPad + plotWidth, y: y30))
        ref30Layer.path = path30.cgPath

        let linePath = UIBezierPath()
        let fillPath = UIBezierPath()
        let count = samples.count
        let stepX = count > 1 ? plotWidth / CGFloat(maxSamples - 1) : plotWidth
        let startX = leftPad + plotWidth - stepX * CGFloat(max(0, count - 1))

        for (i, fps) in samples.enumerated() {
            let x = startX + CGFloat(i) * stepX
            let y = yForFPS(fps)
            if i == 0 {
                linePath.move(to: CGPoint(x: x, y: y))
                fillPath.move(to: CGPoint(x: x, y: plotBottom))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            } else {
                linePath.addLine(to: CGPoint(x: x, y: y))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        if count > 0 {
            let endX = startX + CGFloat(count - 1) * stepX
            fillPath.addLine(to: CGPoint(x: endX, y: plotBottom))
            fillPath.close()
        }

        graphLayer.path = linePath.cgPath
        fillLayer.path = fillPath.cgPath
    }
}

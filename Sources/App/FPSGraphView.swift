//
//  FPSGraphView.swift
//  Santa-Claus-Swift
//
//  Debugging HUD layer: live FPS curve + time-of-day slider for Sun/Moon testing.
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

    private func setupUI() {
        isUserInteractionEnabled = true
        backgroundColor = UIColor.black.withAlphaComponent(0.68)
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

        timeLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium)
        timeLabel.textColor = UIColor(white: 0.9, alpha: 1)
        timeLabel.text = "Heure: Auto"
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(timeLabel)

        autoButton.setTitle("Auto", for: .normal)
        autoButton.titleLabel?.font = UIFont.systemFont(ofSize: 10, weight: .bold)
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
        timeSlider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        timeSlider.translatesAutoresizingMaskIntoConstraints = false
        addSubview(timeSlider)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: buildLabel.leadingAnchor, constant: -4),

            buildLabel.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            buildLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            timeLabel.bottomAnchor.constraint(equalTo: timeSlider.topAnchor, constant: -2),
            timeLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),

            autoButton.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            autoButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),

            timeSlider.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            timeSlider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            timeSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            timeSlider.heightAnchor.constraint(equalToConstant: 20),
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
        let avg = samples.reduce(0, +) / Double(samples.count)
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

        let plotTop: CGFloat = 20
        let plotBottom = bounds.height - 44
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
        let stepX = samples.count > 1 ? plotWidth / CGFloat(maxSamples - 1) : plotWidth
        let startX = leftPad + plotWidth - CGFloat(samples.count - 1) * stepX

        for (idx, fps) in samples.enumerated() {
            let x = startX + CGFloat(idx) * stepX
            let y = yForFPS(fps)
            let pt = CGPoint(x: x, y: y)
            if idx == 0 {
                linePath.move(to: pt)
                fillPath.move(to: CGPoint(x: x, y: plotBottom))
                fillPath.addLine(to: pt)
            } else {
                linePath.addLine(to: pt)
                fillPath.addLine(to: pt)
            }
        }
        if let lastIdx = samples.indices.last {
            let lastX = startX + CGFloat(lastIdx) * stepX
            fillPath.addLine(to: CGPoint(x: lastX, y: plotBottom))
            fillPath.close()
        }

        graphLayer.path = linePath.cgPath
        fillLayer.path = fillPath.cgPath
    }
}

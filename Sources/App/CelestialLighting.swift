//
//  CelestialLighting.swift
//  Santa-Claus-Swift
//
//  Computes real-time Sun and Moon sky positions (altitude & azimuth)
//  from the device's current date/time (or debug slider override) and CoreLocation coordinates.
//

import CoreLocation
import Foundation
import simd

struct CelestialState {
    let isDaylight: Bool
    let bodyName: String
    let altitudeRadians: Float
    let azimuthRadians: Float
    let moonPhase: Float          // 0 = new, 0.5 = full, 1 = new
    let lightDirectionWorld: SIMD3<Float>
    let skyBodyPositionWorld: SIMD3<Float>
    let lightColor: SIMD3<Float>
    let ambientTint: SIMD3<Float>
}

@MainActor
final class CelestialLightingManager: NSObject, CLLocationManagerDelegate {
    static let shared = CelestialLightingManager()

    private let locationManager = CLLocationManager()
    private var latitudeDeg: Double = 48.8566
    private var longitudeDeg: Double = 2.3522

    /// When non-nil, overrides the local hour of day (0.0 ... 24.0) for debugging.
    var overrideHour: Double? = nil

    private override init() {
        super.init()
        estimateLocationFromTimeZone()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways {
            locationManager.requestLocation()
        }
    }

    private func estimateLocationFromTimeZone() {
        let tzHours = Double(TimeZone.current.secondsFromGMT()) / 3600.0
        longitudeDeg = tzHours * 15.0
        latitudeDeg = 46.0
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.locationManager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coord = locations.last?.coordinate else { return }
        Task { @MainActor in
            self.latitudeDeg = coord.latitude
            self.longitudeDeg = coord.longitude
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    func effectiveDate(base: Date = Date()) -> Date {
        guard let overrideHour else { return base }
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: base)
        let wholeHour = Int(overrideHour) % 24
        let mins = Int((overrideHour - floor(overrideHour)) * 60.0)
        comps.hour = wholeHour
        comps.minute = mins
        comps.second = 0
        return cal.date(from: comps) ?? base
    }

    func currentState(date: Date = Date()) -> CelestialState {
        let targetDate = effectiveDate(base: date)
        let jd = julianDay(from: targetDate)
        let d = jd - 2451545.0

        let sun = solarAltAz(d: d, latDeg: latitudeDeg, lonDeg: longitudeDeg)
        let sunAltDeg = sun.altitude * 180.0 / .pi
        let moon = lunarAltAz(d: d, latDeg: latitudeDeg, lonDeg: longitudeDeg)
        let phase = Float(lunarPhase(d: d))

        if sunAltDeg > -4.0 {
            let alt = Float(max(0.08, sun.altitude))
            let az = Float(sun.azimuth)
            let dir = worldDirection(altitude: alt, azimuth: az)
            let skyPos = visibleSkyPosition(altitude: alt, azimuth: az)
            let warmth = Float(max(0.0, min(1.0, (sunAltDeg + 4.0) / 24.0)))
            let color = simd_mix(
                SIMD3<Float>(1.0, 0.56, 0.26),
                SIMD3<Float>(1.0, 0.97, 0.90),
                SIMD3<Float>(repeating: warmth)
            )
            let ambient = simd_mix(
                SIMD3<Float>(0.58, 0.46, 0.52),
                SIMD3<Float>(0.90, 0.94, 1.00),
                SIMD3<Float>(repeating: warmth)
            )
            return CelestialState(
                isDaylight: true,
                bodyName: "Sun",
                altitudeRadians: alt,
                azimuthRadians: az,
                moonPhase: phase,
                lightDirectionWorld: dir,
                skyBodyPositionWorld: skyPos,
                lightColor: color,
                ambientTint: ambient
            )
        } else {
            let effectiveAlt = Float(max(moon.altitude, 0.28))
            let az = Float(moon.azimuth)
            let dir = worldDirection(altitude: effectiveAlt, azimuth: az)
            let skyPos = visibleSkyPosition(altitude: effectiveAlt, azimuth: az)
            return CelestialState(
                isDaylight: false,
                bodyName: "Moon",
                altitudeRadians: effectiveAlt,
                azimuthRadians: az,
                moonPhase: phase,
                lightDirectionWorld: dir,
                skyBodyPositionWorld: skyPos,
                lightColor: SIMD3<Float>(0.68, 0.80, 1.0),
                ambientTint: SIMD3<Float>(0.36, 0.45, 0.68)
            )
        }
    }

    private func worldDirection(altitude: Float, azimuth: Float) -> SIMD3<Float> {
        let clampedAlt = max(0.18, altitude)
        let cosAlt = cosf(clampedAlt)
        let lx = cosAlt * sinf(azimuth)
        let ly = -0.38 - 0.35 * cosf(azimuth) * cosAlt
        let lz = sinf(clampedAlt)
        return SIMD3<Float>(lx, ly, lz).normalizedSafe()
    }

    private func visibleSkyPosition(altitude: Float, azimuth: Float) -> SIMD3<Float> {
        // Place the visible Sun/Moon inside the upper sky dome so it's always clearly visible
        let clampedAlt = max(0.15, min(1.25, altitude))
        let x = cosf(clampedAlt) * sinf(azimuth) * 0.78
        let z = max(0.15, sinf(clampedAlt) * 0.82)
        return SIMD3<Float>(x, 0.55, z)
    }

    // MARK: - Astronomical Calculations

    private func julianDay(from date: Date) -> Double {
        date.timeIntervalSince1970 / 86400.0 + 2440587.5
    }

    private func deg2rad(_ deg: Double) -> Double { deg * .pi / 180.0 }

    private func normalizeDeg(_ deg: Double) -> Double {
        var r = deg.truncatingRemainder(dividingBy: 360.0)
        if r < 0 { r += 360.0 }
        return r
    }

    private func solarAltAz(d: Double, latDeg: Double, lonDeg: Double) -> (altitude: Double, azimuth: Double) {
        let g = deg2rad(normalizeDeg(357.529 + 0.98560028 * d))
        let q = normalizeDeg(280.459 + 0.98564736 * d)
        let L = deg2rad(normalizeDeg(q + 1.915 * sin(g) + 0.020 * sin(2 * g)))
        let e = deg2rad(23.439 - 0.00000036 * d)

        let ra = atan2(cos(e) * sin(L), cos(L))
        let dec = asin(sin(e) * sin(L))
        return equatorialToHorizontal(raRad: ra, decRad: dec, d: d, latDeg: latDeg, lonDeg: lonDeg)
    }

    private func lunarAltAz(d: Double, latDeg: Double, lonDeg: Double) -> (altitude: Double, azimuth: Double) {
        let L = deg2rad(normalizeDeg(218.316 + 13.176396 * d))
        let M = deg2rad(normalizeDeg(134.963 + 13.064993 * d))
        let F = deg2rad(normalizeDeg(93.272 + 13.229350 * d))

        let lon = L + deg2rad(6.289) * sin(M)
        let lat = deg2rad(5.128) * sin(F)
        let e = deg2rad(23.439 - 0.00000036 * d)

        let ra = atan2(sin(lon) * cos(e) - tan(lat) * sin(e), cos(lon))
        let dec = asin(sin(lat) * cos(e) + cos(lat) * sin(e) * sin(lon))
        return equatorialToHorizontal(raRad: ra, decRad: dec, d: d, latDeg: latDeg, lonDeg: lonDeg)
    }

    private func lunarPhase(d: Double) -> Double {
        let sunLon = normalizeDeg(280.459 + 0.98564736 * d)
        let moonLon = normalizeDeg(218.316 + 13.176396 * d)
        return normalizeDeg(moonLon - sunLon) / 360.0
    }

    private func equatorialToHorizontal(raRad: Double, decRad: Double, d: Double, latDeg: Double, lonDeg: Double) -> (altitude: Double, azimuth: Double) {
        let gmstDeg = normalizeDeg(280.46061837 + 360.98564736629 * d)
        let lstRad = deg2rad(normalizeDeg(gmstDeg + lonDeg))
        let ha = lstRad - raRad
        let latRad = deg2rad(latDeg)

        let sinAlt = sin(latRad) * sin(decRad) + cos(latRad) * cos(decRad) * cos(ha)
        let alt = asin(max(-1.0, min(1.0, sinAlt)))
        let az = atan2(-sin(ha), tan(decRad) * cos(latRad) - sin(latRad) * cos(ha))
        return (alt, az)
    }
}

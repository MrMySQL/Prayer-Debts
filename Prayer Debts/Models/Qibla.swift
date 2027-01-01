import CoreLocation

/// Pure direction math, kept free of sensors and UI.
nonisolated enum Qibla {
    static let kaaba = CLLocationCoordinate2D(latitude: 21.422487, longitude: 39.826206)

    /// Initial great-circle bearing to the Kaaba, in degrees clockwise from true north (0..<360).
    static func bearing(from origin: CLLocationCoordinate2D) -> Double {
        let lat1 = origin.latitude * .pi / 180
        let lat2 = kaaba.latitude * .pi / 180
        let deltaLon = (kaaba.longitude - origin.longitude) * .pi / 180

        let y = sin(deltaLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLon)
        let degrees = atan2(y, x) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// Wraps any angle to -180...180: positive means clockwise (to the right).
    static func signedAngle(_ degrees: Double) -> Double {
        degrees.remainder(dividingBy: 360)
    }

    /// Moves `current` to `target` the short way round without wrapping at 360,
    /// so an animated dial doesn't spin backwards when crossing north.
    static func unwrapped(_ target: Double, near current: Double) -> Double {
        current + signedAngle(target - current)
    }
}

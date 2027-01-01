import CoreLocation
import Observation

/// Live location and heading for the Qibla screen. Runs only while that screen
/// is open; the location stays in memory and is never stored or sent anywhere.
@Observable
final class QiblaCompass: NSObject, CLLocationManagerDelegate {
    /// What the screen needs to draw itself.
    enum Reading: Equatable {
        case locating
        case denied
        /// Direction is known, but there is no trustworthy heading to turn the dial with.
        case bearingOnly(bearing: Double, hasCompass: Bool)
        /// `heading` is continuous (it doesn't wrap at 360) so the dial can animate through north.
        case live(bearing: Double, heading: Double, needsCalibration: Bool, isAligned: Bool)
    }

    private(set) var reading: Reading = .locating

    /// Facing the Qibla starts within 3° and is released past 6°, so it doesn't flicker on the edge.
    private static let alignTolerance = 3.0
    private static let releaseTolerance = 6.0
    /// Beyond this reported error the compass can't honestly claim "you're facing it".
    private static let maxHeadingError = 25.0

    @ObservationIgnored private lazy var manager = CLLocationManager()
    @ObservationIgnored private var bearing: Double?
    @ObservationIgnored private var heading: Double?
    @ObservationIgnored private var headingError = 0.0
    @ObservationIgnored private var isAligned = false
    @ObservationIgnored private var hasRetriedHeading = false

    /// Setting the delegate makes CoreLocation report the current authorization,
    /// which then either asks for permission or starts the updates.
    func start() {
        hasRetriedHeading = false
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.headingFilter = 1
        manager.delegate = self
    }

    func stop() {
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
        manager.delegate = nil
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            if let known = manager.location {
                bearing = Qibla.bearing(from: known.coordinate)
            }
            // True heading is only valid while location updates are running.
            manager.startUpdatingLocation()
            if CLLocationManager.headingAvailable() {
                manager.startUpdatingHeading()
            }
        default:
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
            bearing = nil
            heading = nil
        }
        refresh()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last, location.horizontalAccuracy >= 0 else { return }
        bearing = Qibla.bearing(from: location.coordinate)
        // A heading delivered before the first location has no true north, and the next one
        // only comes once the phone turns. Ask again now that the location is known.
        if heading == nil, !hasRetriedHeading, CLLocationManager.headingAvailable() {
            hasRetriedHeading = true
            manager.stopUpdatingHeading()
            manager.startUpdatingHeading()
        }
        refresh()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        if newHeading.headingAccuracy >= 0, newHeading.trueHeading >= 0 {
            heading = Qibla.unwrapped(newHeading.trueHeading, near: heading ?? 0)
            headingError = newHeading.headingAccuracy
        } else {
            // Never fall back to magnetic north: it can be tens of degrees off.
            heading = nil
        }
        refresh()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Denial arrives through the authorization callback; for anything else
        // CoreLocation keeps trying, so the screen just stays on its last reading.
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }

    // MARK: - Reading

    private func refresh() {
        reading = makeReading()
    }

    private func makeReading() -> Reading {
        switch manager.authorizationStatus {
        case .denied, .restricted: return .denied
        default: break
        }
        guard let bearing else { return .locating }
        guard let heading else {
            isAligned = false
            return .bearingOnly(bearing: bearing, hasCompass: CLLocationManager.headingAvailable())
        }

        let needsCalibration = headingError > Self.maxHeadingError
        let offset = abs(Qibla.signedAngle(bearing - heading))
        let tolerance = isAligned ? Self.releaseTolerance : Self.alignTolerance
        isAligned = !needsCalibration && offset <= tolerance
        return .live(
            bearing: bearing,
            heading: heading,
            needsCalibration: needsCalibration,
            isAligned: isAligned
        )
    }
}

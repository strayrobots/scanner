import CoreLocation
import Foundation

/// Created on the recording screen's main run loop, where Core Location delivers its callbacks.
final class LocationRecorder: NSObject, CLLocationManagerDelegate {
    private static let header = [
        "timestamp", "unix_timestamp", "latitude_deg", "longitude_deg",
        "altitude_m", "ellipsoidal_altitude_m", "horizontal_accuracy_m", "vertical_accuracy_m",
        "speed_m_s", "speed_accuracy_m_s", "course_deg", "course_accuracy_deg"
    ].joined(separator: ",") + "\n"

    private let manager: CLLocationManager
    private let startUptime = ProcessInfo.processInfo.systemUptime
    private var fileHandle: FileHandle?

    init?(url: URL) {
        do {
            try Data().write(to: url, options: .withoutOverwriting)
            let handle = try FileHandle(forWritingTo: url)
            try handle.write(contentsOf: Data(Self.header.utf8))
            fileHandle = handle
        } catch {
            print("Could not create location.csv: \(error.localizedDescription)")
            return nil
        }
        manager = CLLocationManager()
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.pausesLocationUpdatesAutomatically = false
        manager.delegate = self
    }

    // Core Location sends the initial authorization status and any subsequent changes.
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard fileHandle != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        default:
            manager.stopUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fileHandle = fileHandle,
              manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways
        else { return }
        let receivedAt = Date()
        let uptime = ProcessInfo.processInfo.systemUptime
        var data = Data()
        for location in locations {
            // Convert the measurement time to the camera clock, including for delayed batches.
            let timestamp = uptime + location.timestamp.timeIntervalSince(receivedAt)
            guard timestamp >= startUptime, timestamp <= uptime,
                  let row = Self.csvRow(for: location, timestamp: timestamp) else { continue }
            data.append(contentsOf: row.utf8)
        }
        guard !data.isEmpty else { return }
        do {
            try fileHandle.write(contentsOf: data)
        } catch {
            print("Could not write location.csv: \(error.localizedDescription)")
            stop()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location update unavailable: \(error.localizedDescription)")
    }

    func stop() {
        guard let fileHandle = fileHandle else { return }
        self.fileHandle = nil
        manager.delegate = nil
        manager.stopUpdatingLocation()
        do {
            try fileHandle.close()
        } catch {
            print("Could not close location.csv: \(error.localizedDescription)")
        }
    }

    private static func csvRow(for location: CLLocation, timestamp: TimeInterval) -> String? {
        let coordinate = location.coordinate
        guard CLLocationCoordinate2DIsValid(coordinate), isNonnegative(location.horizontalAccuracy) else {
            return nil
        }
        let hasAltitude = location.verticalAccuracy.isFinite && location.verticalAccuracy > 0
        var ellipsoidalAltitude: Double?
        if #available(iOS 15.0, *), hasAltitude {
            ellipsoidalAltitude = location.ellipsoidalAltitude
        }
        let hasSpeed = isNonnegative(location.speed) && isNonnegative(location.speedAccuracy)
        let hasCourse = (0..<360).contains(location.course) && isNonnegative(location.courseAccuracy)
        let fields: [Double?] = [
            timestamp, location.timestamp.timeIntervalSince1970, coordinate.latitude, coordinate.longitude,
            hasAltitude ? location.altitude : nil, ellipsoidalAltitude,
            location.horizontalAccuracy, hasAltitude ? location.verticalAccuracy : nil,
            hasSpeed ? location.speed : nil, hasSpeed ? location.speedAccuracy : nil,
            hasCourse ? location.course : nil, hasCourse ? location.courseAccuracy : nil
        ]
        return fields.map { value in
            guard let value = value, value.isFinite else { return "" }
            return String(value)
        }.joined(separator: ",") + "\n"
    }

    private static func isNonnegative(_ value: Double) -> Bool {
        return value.isFinite && value >= 0
    }
}

//
//  LocationEncoder.swift
//  StrayScanner
//
//  Copyright © 2026 Stray Robots. All rights reserved.
//

import Foundation
import CoreLocation

/// Writes GPS fixes to a csv file. The file is only created once there is a fix to write,
/// so recordings made without location access don't contain one.
class LocationEncoder {
    private let path: URL
    private var fileHandle: FileHandle?
    private var closed = false

    init(url: URL) {
        self.path = url
    }

    func add(location: CLLocation) {
        // A negative horizontal accuracy means that the coordinate is invalid.
        guard location.horizontalAccuracy >= 0, let fileHandle = openFile() else { return }

        // CLLocation uses wall clock time, while ARKit and CoreMotion timestamps are seconds since boot.
        // Convert, so that all the files in the dataset share the same clock.
        let unixTimestamp = location.timestamp.timeIntervalSince1970
        let timestamp = ProcessInfo.processInfo.systemUptime - Date().timeIntervalSince(location.timestamp)

        // Altitudes are only valid when the vertical accuracy is positive.
        var altitude = ""
        var ellipsoidalAltitude = ""
        var verticalAccuracy = ""
        if location.verticalAccuracy > 0 {
            altitude = "\(location.altitude)"
            verticalAccuracy = "\(location.verticalAccuracy)"
            if #available(iOS 15.0, *) {
                ellipsoidalAltitude = "\(location.ellipsoidalAltitude)"
            }
        }

        let line = "\(timestamp), \(unixTimestamp), \(location.coordinate.latitude), \(location.coordinate.longitude), \(altitude), \(ellipsoidalAltitude), \(location.horizontalAccuracy), \(verticalAccuracy)\n"
        fileHandle.write(line.data(using: .utf8)!)
    }

    func done() {
        do {
            try fileHandle?.close()
        } catch let error {
            print("Closing gps \(path.absoluteString) file handle failed. \(error.localizedDescription)")
        }
        fileHandle = nil
        closed = true
    }

    private func openFile() -> FileHandle? {
        if fileHandle != nil || closed {
            return fileHandle
        }
        do {
            let heading = "timestamp, unix_timestamp, latitude, longitude, altitude, ellipsoidal_altitude, horizontal_accuracy, vertical_accuracy\n"
            try heading.write(to: path, atomically: true, encoding: .utf8)
            let handle = try FileHandle(forWritingTo: path)
            handle.seekToEndOfFile()
            fileHandle = handle
        } catch let error {
            // Missing location data should not ruin the rest of the recording.
            print("Can't create file \(path.absoluteString). \(error.localizedDescription)")
            closed = true
        }
        return fileHandle
    }
}

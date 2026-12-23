//
//  RecordingSettings.swift
//  StrayScanner
//

import ARKit

// Recording options, shared by the settings screen and the recording screen.
enum RecordingSettings {
    static let fpsKey = "FPSValue"
    static let legacyFpsIndexKey = "FPS" // Index into the old [60, 30, 15, 5, 1] list.
    static let use4KKey = "Use4KVideo"

    // Frame rates the user can pick from. Only the ones that evenly divide the
    // active video format's native frame rate are offered (60 fps -> 60/30/15/5/1,
    // 30 fps -> 30/15/5/1), since frames are kept by skipping every n-th frame.
    static let candidateFps: [Int] = [60, 30, 15, 5, 1]

    // ARKit's default format, 1920x1440 binned from the sensor.
    static let standardVideoFormat: ARConfiguration.VideoFormat = ARWorldTrackingConfiguration().videoFormat

    // 3840x2160. nil if the device can't do 4K with world tracking (needs iPhone 11 or newer).
    static let fourKVideoFormat: ARConfiguration.VideoFormat? = ARWorldTrackingConfiguration.recommendedVideoFormatFor4KResolution

    // The rate to use until the user picks one, taken from the old setting if there is one.
    static var defaultFps: Int {
        let legacyIndex = UserDefaults.standard.integer(forKey: legacyFpsIndexKey)
        return candidateFps.indices.contains(legacyIndex) ? candidateFps[legacyIndex] : 60
    }

    static func videoFormat(use4K: Bool) -> ARConfiguration.VideoFormat {
        if use4K, let format = fourKVideoFormat {
            return format
        }
        return standardVideoFormat
    }

    static func availableFps(use4K: Bool) -> [Int] {
        let nativeFps = videoFormat(use4K: use4K).framesPerSecond
        return candidateFps.filter { $0 <= nativeFps && nativeFps % $0 == 0 }
    }

    // The rate actually used for a resolution. If the preferred rate isn't available
    // (e.g. 60 fps was chosen and 4K runs at 30 fps), fall back to the highest rate
    // below it. The preference is kept, so switching back to HD restores it.
    static func effectiveFps(preferredFps: Int, use4K: Bool) -> Int {
        let options = availableFps(use4K: use4K)
        return options.first { $0 <= preferredFps } ?? options.last ?? preferredFps
    }
}

import Foundation

/// The only values product code may submit to the analytics client.
/// Content, app identities and arbitrary property dictionaries have no entry point.
public enum UsageEvent: Sendable, Equatable {
    public enum Feature: String, Sendable, CaseIterable {
        case menuBar, notch, nowPlaying, calendar, shelf, mirror, clipboard, settings, timer
    }

    public enum Action: String, Sendable, CaseIterable {
        case reveal, collapse, changeGroup, arrange, permissionRequest, update, resetAnalyticsID
    }

    public enum Result: String, Sendable, CaseIterable {
        case succeeded, declined, cancelled, unavailable, failed
    }

    public enum Failure: String, Sendable, CaseIterable {
        case visibilityUnavailable, policyConflict, permissionDenied, updateFailed, serviceUnavailable
        case preferenceSaveFailed
        case loginItemFailed
        case clipboardFailed
        case timerFailed
        case linkFailed
        // Lock screen service failures
        case lockScreenUnavailable
        case lockScreenBusy
        case lockScreenPresentationFailed
        case lockScreenCleanupFailed
        // Sound HUD and other runtime service failures
        case volumeControlFailed
        case cameraServiceFailed
        case clipboardServiceFailed
        case mediaServiceFailed
        case calendarServiceFailed
        case batteryServiceFailed
        case devicesServiceFailed
        // Widget operation failures
        case mediaCommandFailed
        case mediaOpenSourceFailed
        case calendarOpenFailed
        case clipboardCaptureFailed
        case clipboardRestoreFailed
        case clipboardCaptureDropped
        case clipboardCopyFailed
        case clipboardRemoveFailed
        case clipboardClearFailed
        case clipboardOpenLinkFailed
        case shelfLoadFailed
        case shelfCopyFailed
        case shelfBusy
        case shelfDropLimited
        case shelfOpenFailed
        case shelfShareFailed
        case shelfPasteboardFailed
        case shelfRemoveFailed
        // Updater failures
        case updateVersionInvalid
        case updateDownloadFailed
        case updateInstallFailed

        /// Fixed subsystem label for PostHog filtering and local logs.
        public var subsystem: String {
            switch self {
            case .visibilityUnavailable, .policyConflict: "menu_bar"
            case .permissionDenied: "permissions"
            case .preferenceSaveFailed, .loginItemFailed, .clipboardFailed: "settings"
            case .lockScreenUnavailable, .lockScreenBusy, .lockScreenPresentationFailed, .lockScreenCleanupFailed: "lock_screen"
            case .volumeControlFailed: "sound_hud"
            case .cameraServiceFailed: "camera"
            case .clipboardServiceFailed, .clipboardCaptureFailed, .clipboardRestoreFailed,
                 .clipboardCaptureDropped, .clipboardCopyFailed, .clipboardRemoveFailed,
                 .clipboardClearFailed, .clipboardOpenLinkFailed: "clipboard"
            case .mediaServiceFailed, .mediaCommandFailed, .mediaOpenSourceFailed: "media"
            case .calendarServiceFailed, .calendarOpenFailed: "calendar"
            case .batteryServiceFailed: "battery"
            case .devicesServiceFailed: "devices"
            case .shelfLoadFailed, .shelfCopyFailed, .shelfBusy, .shelfDropLimited,
                 .shelfOpenFailed, .shelfShareFailed, .shelfPasteboardFailed, .shelfRemoveFailed: "shelf"
            case .updateFailed, .updateVersionInvalid, .updateDownloadFailed, .updateInstallFailed: "update"
            case .timerFailed: "timer"
            case .linkFailed: "links"
            case .serviceUnavailable: "runtime"
            }
        }

        /// Fixed exception type shown as the issue title in PostHog Error Tracking.
        public var exceptionType: String {
            switch self {
            case .visibilityUnavailable, .policyConflict: "FluxMenuBarFailure"
            case .permissionDenied: "FluxPermissionFailure"
            case .preferenceSaveFailed, .loginItemFailed, .clipboardFailed: "FluxSettingsFailure"
            case .lockScreenUnavailable, .lockScreenBusy, .lockScreenPresentationFailed, .lockScreenCleanupFailed: "FluxLockScreenFailure"
            case .volumeControlFailed: "FluxSoundHUDFailure"
            case .cameraServiceFailed: "FluxCameraFailure"
            case .clipboardServiceFailed, .clipboardCaptureFailed, .clipboardRestoreFailed,
                 .clipboardCaptureDropped, .clipboardCopyFailed, .clipboardRemoveFailed,
                 .clipboardClearFailed, .clipboardOpenLinkFailed: "FluxClipboardFailure"
            case .mediaServiceFailed, .mediaCommandFailed, .mediaOpenSourceFailed: "FluxMediaFailure"
            case .calendarServiceFailed, .calendarOpenFailed: "FluxCalendarFailure"
            case .batteryServiceFailed: "FluxBatteryFailure"
            case .devicesServiceFailed: "FluxDevicesFailure"
            case .shelfLoadFailed, .shelfCopyFailed, .shelfBusy, .shelfDropLimited,
                 .shelfOpenFailed, .shelfShareFailed, .shelfPasteboardFailed, .shelfRemoveFailed: "FluxShelfFailure"
            case .updateFailed, .updateVersionInvalid, .updateDownloadFailed, .updateInstallFailed: "FluxUpdateFailure"
            case .timerFailed: "FluxTimerFailure"
            case .linkFailed: "FluxLinkFailure"
            case .serviceUnavailable: "FluxOperationFailure"
            }
        }

        /// Fixed, content-free diagnostic summary shown as the issue message in PostHog.
        public var summary: String {
            switch self {
            case .visibilityUnavailable: "Menu bar visibility recovery failed during shutdown"
            case .policyConflict: "Menu bar layout policy conflict prevented update"
            case .permissionDenied: "Required macOS permission was denied"
            case .updateFailed: "Application update failed"
            case .serviceUnavailable: "A Flux background service was unavailable"
            case .preferenceSaveFailed: "Failed to save user preferences"
            case .loginItemFailed: "Failed to update Launch at Login item"
            case .clipboardFailed: "Failed to update clipboard settings or clear history"
            case .timerFailed: "Failed to start or update notch timer"
            case .linkFailed: "Failed to open external link or license file"
            case .lockScreenUnavailable: "Lock screen SkyLight bridge is unavailable"
            case .lockScreenBusy: "Lock screen service handle is already active"
            case .lockScreenPresentationFailed: "Lock screen failed to attach or present windows in the SkyLight space"
            case .lockScreenCleanupFailed: "Lock screen failed to detach windows from the SkyLight space"
            case .volumeControlFailed: "Sound HUD failed to apply CoreAudio volume or mute change"
            case .cameraServiceFailed: "Camera service failed to start"
            case .clipboardServiceFailed: "Clipboard monitor service failed to start"
            case .mediaServiceFailed: "Media remote service failed to start"
            case .calendarServiceFailed: "Calendar feed service failed to start"
            case .batteryServiceFailed: "Battery monitor service failed to start"
            case .devicesServiceFailed: "Bluetooth devices service failed to start"
            case .mediaCommandFailed: "Now Playing failed to send media control command"
            case .mediaOpenSourceFailed: "Now Playing failed to activate or launch source app"
            case .calendarOpenFailed: "Calendar widget failed to open Calendar app"
            case .clipboardCaptureFailed: "Clipboard widget failed to persist a captured item"
            case .clipboardRestoreFailed: "Clipboard widget failed to restore saved history from disk"
            case .clipboardCaptureDropped: "Clipboard capture dropped because pending queue was full"
            case .clipboardCopyFailed: "Clipboard widget failed to write selected item to pasteboard"
            case .clipboardRemoveFailed: "Clipboard widget failed to remove an item from history"
            case .clipboardClearFailed: "Clipboard widget failed to clear clipboard history"
            case .clipboardOpenLinkFailed: "Clipboard widget failed to open link in browser"
            case .shelfLoadFailed: "File Shelf failed to load saved files manifest"
            case .shelfCopyFailed: "File Shelf failed to copy dropped files into storage"
            case .shelfBusy: "File Shelf rejected a drop while another copy job was running"
            case .shelfDropLimited: "File Shelf trimmed a drop that exceeded the 20-file limit"
            case .shelfOpenFailed: "File Shelf failed to open or reveal a shelved file"
            case .shelfShareFailed: "File Shelf could not start AirDrop sharing"
            case .shelfPasteboardFailed: "File Shelf failed to copy a shelved file to pasteboard"
            case .shelfRemoveFailed: "File Shelf failed to remove or expire shelved files"
            case .updateVersionInvalid: "Updater could not parse the current Flux app version"
            case .updateDownloadFailed: "Updater failed to download release disk image"
            case .updateInstallFailed: "Updater failed to stage or hand off release update"
            }
        }
    }

    case launched
    case opened(Feature)
    case completed(Action, Result)
    case failed(Failure)
    case exposure(UsageFlag, UsageVariant)
    case surveyShown(UUID)
    case surveyDismissed(UUID)
    case surveyAnswered(survey: UUID, question: UUID, rating: UsageRating, submission: UUID)

    var name: String {
        switch self {
        case .launched: "flux_launched"
        case .opened: "flux_feature_opened"
        case .completed: "flux_action_completed"
        case .failed: "$exception"
        case .exposure: "$feature_flag_called"
        case .surveyShown: "survey shown"
        case .surveyDismissed: "survey dismissed"
        case .surveyAnswered: "survey sent"
        }
    }

    var properties: [String: String] {
        switch self {
        case .launched: [:]
        case .opened(let feature): ["feature": feature.rawValue]
        case .completed(let action, let result): ["action": action.rawValue, "result": result.rawValue]
        case .failed(let failure): ["failure_code": failure.rawValue, "failure_subsystem": failure.subsystem]
        case .exposure(let flag, let variant): ["$feature_flag": flag.rawValue, "$feature_flag_response": variant.rawValue]
        case .surveyShown(let id), .surveyDismissed(let id): ["$survey_id": id.uuidString.lowercased()]
        case .surveyAnswered(let survey, let question, let rating, let submission): [
            "$survey_id": survey.uuidString.lowercased(),
            "$survey_response_" + question.uuidString.lowercased(): rating.rawValue,
            "$survey_submission_id": submission.uuidString.lowercased()
        ]
        }
    }
}

/// A random local identifier. It has no relationship to an account or OS identifier.
/// It still links events, so it must not be described as unlinkable data.
public struct UsageIdentity: Sendable, Equatable {
    public let value: UUID

    public init(value: UUID = UUID()) {
        self.value = value
    }
}

public enum PostHogRegion: Sendable {
    case us, eu

    public var host: URL {
        switch self {
        case .us: URL(string: "https://us.i.posthog.com")!
        case .eu: URL(string: "https://eu.i.posthog.com")!
        }
    }
}

/// Flux's own bundle version and build number, strictly validated as ASCII
/// build metadata. Never contains OS version, bundle ID, or user/device data.
public struct UsageAppRelease: Sendable, Equatable {
    public let version: String
    public let build: String

    public init?(version: String, build: String) {
        guard Self.isValidVersion(version), Self.isValidBuild(build) else { return nil }
        self.version = version
        self.build = build
    }

    private static func isValidVersion(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 32
            && value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == "+") }
    }

    private static func isValidBuild(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 16
            && value.allSatisfy { $0.isASCII && $0.isNumber }
    }
}

public struct UsageRecord: Sendable, Equatable {
    public let id: UUID
    public let event: UsageEvent
    public let time: Date
    public let assignments: [UsageFlag: UsageVariant]
    public let isVerification: Bool
    public let release: UsageAppRelease?

    public init(id: UUID = UUID(), event: UsageEvent, time: Date = Date(),
                assignments: [UsageFlag: UsageVariant] = [:], isVerification: Bool = false,
                release: UsageAppRelease? = nil) {
        self.id = id
        self.event = event
        self.time = time
        self.assignments = assignments
        self.isVerification = isVerification
        self.release = release
    }
}

public enum UsageEncodingError: Error {
    case invalidProjectToken, tooManyRecords, invalidTime
}

/// This is an explicit PostHog wire format. Encoding cannot inspect ambient app or device state.
public enum UsageBatchEncoder {
    public static let maximumRecords = 64

    public static func encode(
        _ records: [UsageRecord], identity: UsageIdentity, projectToken: String
    ) throws -> Data {
        guard !projectToken.isEmpty, projectToken.utf8.count <= 256,
              projectToken.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") })
        else { throw UsageEncodingError.invalidProjectToken }
        guard records.count <= maximumRecords else { throw UsageEncodingError.tooManyRecords }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let events: [[String: Any]] = try records.map { record in
            guard record.time.timeIntervalSince1970.isFinite else { throw UsageEncodingError.invalidTime }
            var properties: [String: Any] = record.event.properties
            properties["$process_person_profile"] = false
            properties["$geoip_disable"] = true
            if record.isVerification { properties["flux_validation"] = true }
            if let release = record.release {
                properties["app_version"] = release.version
                properties["app_build"] = release.build
            }
            for (flag, variant) in record.assignments {
                properties["$feature/" + flag.rawValue] = variant.wireValue
            }
            if case .exposure(_, let variant) = record.event {
                properties["$feature_flag_response"] = variant.wireValue
            }
            if case .failed(let code) = record.event {
                properties["$exception_list"] = [[
                    "type": code.exceptionType,
                    "value": "\(code.rawValue): \(code.summary)",
                    "mechanism": ["type": "generic", "handled": true]
                ]]
                properties["$exception_fingerprint"] = "flux." + code.rawValue
            }
            if case .surveyAnswered = record.event { properties["$survey_completed"] = true }
            return [
                "event": record.event.name,
                "distinct_id": identity.value.uuidString.lowercased(),
                "uuid": record.id.uuidString.lowercased(),
                "timestamp": formatter.string(from: record.time),
                "properties": properties
            ]
        }
        return try JSONSerialization.data(withJSONObject: ["api_key": projectToken, "batch": events], options: [.sortedKeys])
    }
}

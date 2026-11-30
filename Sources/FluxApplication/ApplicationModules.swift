import AppKit
import FluxCore
import FluxPlatform
import FluxUI

/// The Flux chevron's right-click menu. A left click shows and hides icons.
public enum MenuBarAction: Sendable {
    case settings, quit
}

/// The native menu-bar owner supplies real state and all of its actions.
/// It must revoke previews on editor exit and finish restoration before stop
/// returns. No default implementation can silently omit an action.
@MainActor public protocol MenuBarService: AnyObject {
    var onAction: (@MainActor (MenuBarAction) -> Void)? { get set }
    var onChange: (@MainActor () -> Void)? { get set }
    var onOverflow: (@MainActor (Int) -> Void)? { get set }
    var state: MenuBarPageState { get }
    func start()
    func stop() async throws
    func refresh()
    func configure()
    func setEditorVisible(_ visible: Bool)
    func setEditorInteraction(_ active: Bool)
    func toggle()
    func showAll()
    func assign(_ application: ApplicationID, to group: MenuBarGroup)
    func beginArrange()
    func endArrange()
    func showRealIcons()
    func checkAccessibility()
    func reviewIdentity(_ application: ApplicationID)
    func setCompactSpacing(_ enabled: Bool)
    /// Move one real item, as the layout editor asked. Progress is in `state.moveStatus`.
    func moveItem(_ move: MenuBarItemMove)
    /// The app menu, shown by a right-click on the notch as in 0.21.35.
    func contextMenu() -> NSMenu?
}

public extension MenuBarService {
    func contextMenu() -> NSMenu? { nil }
}

/// Construction reads no media and creates no window or private space.
/// The demand-owned handle opens and closes the optional lock-screen bridge.
@MainActor public protocol LockScreenService: AnyObject {
    var onChange: (@MainActor () -> Void)? { get set }
    var onTransport: (@MainActor (LockScreenTransportAction) -> Void)? { get set }
    var onFailure: (@MainActor (LockScreenServiceError) -> Void)? { get set }
    var capability: LockScreenCapability { get }
    var failureCode: String? { get }
    func makeHandle() throws -> any FeatureServiceHandle
    func configure()
    func checkAgain()
    func setPhase(_ phase: SessionPhase)
    func receive(_ event: WidgetEvent)
    func updateActivity(_ item: ActivityItem?)
    func stop()
}

public enum UpdateFailure: Sendable, Equatable {
    case invalidVersion, download, install
}

public enum ApplicationFailure: Sendable {
    case settings(SettingsFailure), runtime(NotchRuntimeFailure), update(UpdateFailure)
    case menuBarRecovery, timer, link

    public var usageCode: UsageEvent.Failure {
        switch self {
        case .settings(.saveFailed): .preferenceSaveFailed
        case .settings(.loginItemFailed): .loginItemFailed
        case .settings(.clipboardFailed): .clipboardFailed
        case .runtime(.lockScreen(.unavailable)): .lockScreenUnavailable
        case .runtime(.lockScreen(.busy)): .lockScreenBusy
        case .runtime(.lockScreen(.presentation)): .lockScreenPresentationFailed
        case .runtime(.lockScreen(.cleanup)): .lockScreenCleanupFailed
        case .runtime(.service(.lockScreen)): .lockScreenUnavailable
        case .runtime(.service(.volume)): .volumeControlFailed
        case .runtime(.service(.camera)): .cameraServiceFailed
        case .runtime(.service(.clipboard)): .clipboardServiceFailed
        case .runtime(.service(.media)): .mediaServiceFailed
        case .runtime(.service(.calendar)): .calendarServiceFailed
        case .runtime(.service(.battery)): .batteryServiceFailed
        case .runtime(.service(.devices)): .devicesServiceFailed
        case .runtime(.widget(.mediaCommand)): .mediaCommandFailed
        case .runtime(.widget(.mediaOpenSource)): .mediaOpenSourceFailed
        case .runtime(.widget(.calendarOpen)): .calendarOpenFailed
        case .runtime(.widget(.clipboardCapture)): .clipboardCaptureFailed
        case .runtime(.widget(.clipboardRestore)): .clipboardRestoreFailed
        case .runtime(.widget(.clipboardCaptureDropped)): .clipboardCaptureDropped
        case .runtime(.widget(.clipboardCopy)): .clipboardCopyFailed
        case .runtime(.widget(.clipboardRemove)): .clipboardRemoveFailed
        case .runtime(.widget(.clipboardClear)): .clipboardClearFailed
        case .runtime(.widget(.clipboardOpenLink)): .clipboardOpenLinkFailed
        case .runtime(.widget(.shelfLoad)): .shelfLoadFailed
        case .runtime(.widget(.shelfCopy)): .shelfCopyFailed
        case .runtime(.widget(.shelfBusy)): .shelfBusy
        case .runtime(.widget(.shelfDropLimited)): .shelfDropLimited
        case .runtime(.widget(.shelfOpen)): .shelfOpenFailed
        case .runtime(.widget(.shelfShare)): .shelfShareFailed
        case .runtime(.widget(.shelfPasteboard)): .shelfPasteboardFailed
        case .runtime(.widget(.shelfRemove)): .shelfRemoveFailed
        case .update(.invalidVersion): .updateVersionInvalid
        case .update(.download): .updateDownloadFailed
        case .update(.install): .updateInstallFailed
        case .menuBarRecovery: .visibilityUnavailable
        case .timer: .timerFailed
        case .link: .linkFailed
        }
    }
}

import CoreServices
import Foundation

/// Why the app was started, from the Apple event that launched it.
public enum LaunchReason {
    /// The window opens when the user starts the app themselves; not when a
    /// link or file started it, and not at login.
    public static func showsWindow(for event: NSAppleEventDescriptor?, linkArrived: Bool = false) -> Bool {
        guard !linkArrived else { return false }
        guard let event else { return true }
        guard event.eventClass == AEEventClass(kCoreEventClass),
              event.eventID == AEEventID(kAEOpenApplication) else { return false }
        let launchedAs = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
        return launchedAs != OSType(keyAELaunchedAsLogInItem)
    }
}

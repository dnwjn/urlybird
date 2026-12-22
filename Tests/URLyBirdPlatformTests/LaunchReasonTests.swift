import Carbon
import Foundation
import Testing
@testable import URLyBirdPlatform

@Suite struct LaunchReasonTests {
    private func event(_ id: AEEventID, loginItem: Bool = false) -> NSAppleEventDescriptor {
        let e = NSAppleEventDescriptor(
            eventClass: id == kAEGetURL ? AEEventClass(kInternetEventClass) : AEEventClass(kCoreEventClass),
            eventID: id, targetDescriptor: nil,
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)
        )
        if loginItem {
            e.setParam(NSAppleEventDescriptor(enumCode: OSType(keyAELaunchedAsLogInItem)), forKeyword: AEKeyword(keyAEPropData))
        }
        return e
    }

    @Test func opensWindowWhenTheUserLaunchesTheApp() {
        #expect(LaunchReason.showsWindow(for: event(AEEventID(kAEOpenApplication))))
        #expect(LaunchReason.showsWindow(for: nil)) // started from a terminal
    }

    @Test func staysQuietForLinksFilesAndLogin() {
        #expect(!LaunchReason.showsWindow(for: event(AEEventID(kAEGetURL))))
        #expect(!LaunchReason.showsWindow(for: event(AEEventID(kAEOpenDocuments))))
        #expect(!LaunchReason.showsWindow(for: event(AEEventID(kAEOpenApplication), loginItem: true)))
    }

    /// A link that started the app is handled before launch finishes, and
    /// then there's no launch event left to look at.
    @Test func staysQuietWhenALinkStartedTheApp() {
        #expect(!LaunchReason.showsWindow(for: nil, linkArrived: true))
        #expect(!LaunchReason.showsWindow(for: event(AEEventID(kAEOpenApplication)), linkArrived: true))
        #expect(LaunchReason.showsWindow(for: nil, linkArrived: false))
    }
}

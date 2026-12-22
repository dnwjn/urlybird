import AppKit
import URLyBirdCore

/// Receives links macOS sends to the default browser (Apple event `GetURL`).
/// Install it in `applicationWillFinishLaunching`, so cold launches by URL work.
@MainActor
public final class URLIntake: NSObject {
    private let handler: (LinkRequest) -> Void

    public init(handler: @escaping (LinkRequest) -> Void) {
        self.handler = handler
    }

    public func install() {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(_:withReply:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let string = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URLInput.incoming(string), URLInput.isRoutable(url) else { return }
        let pid = event.attributeDescriptor(forKeyword: keySenderPIDAttr)?.int32Value ?? 0
        let sender = pid > 0 ? NSRunningApplication(processIdentifier: pid)?.bundleIdentifier : nil
        handler(LinkRequest(
            url: url,
            sourceApp: sender,
            date: Date(),
            mode: .click,
            forcePicker: NSEvent.modifierFlags.contains(.option)
        ))
    }
}

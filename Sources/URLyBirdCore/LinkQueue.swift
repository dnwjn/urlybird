import Foundation

/// A link waiting for the picker.
public enum QueuedLink: Equatable, Sendable {
    /// Just arrived; still needs routing.
    case new(LinkRequest)
    /// Was on screen or failed to open: show the picker again for it.
    case retry(LinkRequest, refined: URL, error: String?)

    public var request: LinkRequest {
        switch self {
        case .new(let r), .retry(let r, _, _): r
        }
    }
}

/// Links waiting for the picker, first in first out. This is the only way a
/// link reaches the picker, so none is lost when several arrive at once.
/// Some apps deliver the same link twice; an identical link from the same app
/// within a second is dropped.
public struct LinkQueue: Sendable {
    public static let duplicateWindow: TimeInterval = 1

    private var items: [QueuedLink] = []
    private var lastPushed: LinkRequest?
    /// While held, links are kept but not handed out (the app is starting).
    public private(set) var isHeld: Bool

    public init(held: Bool = false) {
        isHeld = held
    }

    public var isEmpty: Bool { items.isEmpty }

    public mutating func release() {
        isHeld = false
    }

    @discardableResult
    public mutating func push(_ request: LinkRequest) -> Bool {
        if let last = lastPushed,
           last.url == request.url,
           last.sourceApp == request.sourceApp,
           abs(request.date.timeIntervalSince(last.date)) < Self.duplicateWindow {
            return false
        }
        lastPushed = request
        items.append(.new(request))
        return true
    }

    /// Put a link back at the front (it was pre-empted or failed to open).
    public mutating func requeue(_ request: LinkRequest, refined: URL, error: String?) {
        items.insert(.retry(request, refined: refined, error: error), at: 0)
    }

    public mutating func pop() -> QueuedLink? {
        isHeld || items.isEmpty ? nil : items.removeFirst()
    }
}

import Foundation

/// A Firefox/Zen container ("contextual identity").
public struct Container: Equatable, Sendable {
    public var id: Int
    public var name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

/// Reads public containers from a profile's `containers.json`.
public enum Containers {
    /// Built-in containers carry no `name`, only a localization id.
    static let defaultNames: [Int: String] = [1: "Personal", 2: "Work", 3: "Banking", 4: "Shopping"]

    public static func parse(_ data: Data) -> [Container] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let identities = root["identities"] as? [[String: Any]] else { return [] }
        return identities.compactMap { identity in
            guard identity["public"] as? Bool == true,
                  let id = identity["userContextId"] as? Int,
                  let name = (identity["name"] as? String) ?? defaultNames[id] else { return nil }
            return Container(id: id, name: name)
        }
    }
}

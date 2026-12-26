import Foundation

public enum PickerKey: Equatable, Sendable {
    /// The key's base character (without Shift applied).
    case character(String)
    case up, down, enter, escape
}

public enum PickerMode: Sendable {
    /// A clicked link: plain keys pick.
    case picker
    /// The command palette: the text field has focus, so ⌘ + key picks.
    case palette
}

public enum PickerAction: Equatable, Sendable {
    case open(index: Int)
    /// Open and add an "always open <host> here" rule.
    case alwaysOpen(index: Int)
    case moveUp, moveDown, confirm, cancel, copy
}

public enum PickerShortcuts {
    public struct Claim: Equatable, Sendable {
        public var keys: [String?]
        /// The index that lost the letter, if another target had it.
        public var takenFrom: Int?

        public init(keys: [String?], takenFrom: Int?) {
            self.keys = keys
            self.takenFrom = takenFrom
        }
    }

    /// Gives `letter` (or nil, to remove it) to the target at `index`. A target
    /// that already had the letter loses it: the newest choice wins.
    public static func claim(_ letter: String?, at index: Int, in keys: [String?]) -> Claim {
        let letter = letter?.lowercased()
        var keys = keys
        var takenFrom: Int?
        if let letter {
            for i in keys.indices where i != index && keys[i]?.lowercased() == letter {
                keys[i] = nil
                takenFrom = takenFrom ?? i
            }
        }
        keys[index] = letter
        return Claim(keys: keys, takenFrom: takenFrom)
    }

    /// The letter to use from what was typed in a target's shortcut field, or
    /// nil if it's not a-z. Digits are left to the automatic 1-9.
    public static func letter(from text: String) -> String? {
        guard let c = text.lowercased().last, ("a"..."z").contains(c), c.isASCII else { return nil }
        return String(c)
    }

    /// Custom letters are kept (first wins, digits ignored); the rest get 1–9 in order.
    public static func assign(_ customKeys: [String?]) -> [String?] {
        var used = Set<String>()
        var result: [String?] = customKeys.map { key in
            guard let k = key?.lowercased(), k.count == 1, !k.first!.isNumber, used.insert(k).inserted else { return nil }
            return k
        }
        var next = 1
        for i in result.indices where result[i] == nil {
            guard next <= 9 else { break }
            result[i] = String(next)
            next += 1
        }
        return result
    }
}

public enum PickerInput {
    /// Keys the palette's text field needs for editing.
    static let paletteEditingKeys: Set<String> = ["a", "c", "v", "x", "z"]

    public static func action(
        for key: PickerKey,
        modifiers: Set<Modifier>,
        mode: PickerMode,
        shortcuts: [String?]
    ) -> PickerAction? {
        switch key {
        case .escape: return .cancel
        case .enter: return .confirm
        case .up: return .moveUp
        case .down: return .moveDown
        case .character(let raw):
            let c = raw.lowercased()
            let command = modifiers.contains(.command)
            switch mode {
            case .picker:
                if command { return c == "c" ? .copy : nil }
            case .palette:
                guard command, !paletteEditingKeys.contains(c) else { return nil }
            }
            guard let index = shortcuts.firstIndex(of: c) else { return nil }
            return modifiers.contains(.shift) ? .alwaysOpen(index: index) : .open(index: index)
        }
    }
}

import Foundation

/// Link refinement options.
public struct RefineSettings: Codable, Equatable, Sendable {
    public var unwrap: Bool
    public var clean: Bool
    /// Extra query parameters to strip (a trailing `*` matches by prefix).
    public var extraParams: [String]
    /// Domains (and their subdomains) whose links are never cleaned.
    public var exceptDomains: [String]

    public init(unwrap: Bool = true, clean: Bool = true, extraParams: [String] = [], exceptDomains: [String] = []) {
        self.unwrap = unwrap
        self.clean = clean
        self.extraParams = extraParams
        self.exceptDomains = exceptDomains
    }

    enum CodingKeys: String, CodingKey { case unwrap, clean, extraParams, exceptDomains }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        unwrap = try c.decodeIfPresent(Bool.self, forKey: .unwrap) ?? true
        clean = try c.decodeIfPresent(Bool.self, forKey: .clean) ?? true
        extraParams = try c.decodeIfPresent([String].self, forKey: .extraParams) ?? []
        exceptDomains = try c.decodeIfPresent([String].self, forKey: .exceptDomains) ?? []
    }
}

public enum Modifier: String, Codable, Hashable, Sendable, CaseIterable {
    case command, option, control, shift

    /// The order macOS shows modifiers in: ⌃⌥⇧⌘.
    public static let displayOrder: [Modifier] = [.control, .option, .shift, .command]

    public var symbol: String {
        switch self {
        case .command: "⌘"
        case .option: "⌥"
        case .control: "⌃"
        case .shift: "⇧"
        }
    }
}

/// A keyboard shortcut: one key (a–z, 0–9) plus modifiers.
public struct Hotkey: Codable, Equatable, Sendable {
    public var key: String
    public var modifiers: [Modifier]

    public init(key: String, modifiers: [Modifier]) {
        self.key = key
        self.modifiers = modifiers
    }

    public static let `default` = Hotkey(key: "l", modifiers: [.option, .command])

    /// Keys a global shortcut can use: they have a fixed key code on every layout.
    public static let allowedKeys: Set<String> = Set("abcdefghijklmnopqrstuvwxyz0123456789".map(String.init))

    /// "⌥⌘L"
    public var display: String {
        Modifier.displayOrder.filter(modifiers.contains).map(\.symbol).joined() + key.uppercased()
    }

    /// A shortcut typed into the recorder: `key` is the event's base character.
    /// Comes with the reason it can't be used, if any.
    public static func recorded(key: String, modifiers: Set<Modifier>) -> (hotkey: Hotkey, problem: String?) {
        let hotkey = Hotkey(key: key.lowercased(), modifiers: Modifier.displayOrder.filter(modifiers.contains))
        return (hotkey, hotkey.problem)
    }

    /// Why this can't be the palette shortcut, or nil if it can.
    public var problem: String? {
        if !Self.allowedKeys.contains(key.lowercased()) { return "Use a letter a-z or a digit 0-9." }
        if modifiers.isEmpty { return "Add ⌘, ⌥ or ⌃." }
        if !modifiers.contains(where: { $0 != .shift }) { return "⇧ alone isn't enough: add ⌘, ⌥ or ⌃, or the shortcut would catch normal typing." }
        if modifiers == [.command] { return "⌘ alone isn't enough: apps use almost every ⌘ shortcut (⌘L, ⌘1, ...). Add ⌥, ⌃ or ⇧." }
        return nil
    }
}

/// The whole user configuration, stored in `~/.config/urlybird/config.json`.
public struct Config: Codable, Equatable, Sendable {
    public var version: Int
    /// Picker order, labels, visibility and shortcuts.
    public var targets: [TargetEntry]
    public var rules: [Rule]
    public var refine: RefineSettings
    /// Number of recent links to keep; 0 turns history off.
    public var historyLimit: Int
    public var paletteHotkey: Hotkey
    /// Show the bird in the menu bar. When off, open the app to get its window.
    public var showMenuBarItem: Bool

    public init(
        version: Int = 1,
        targets: [TargetEntry] = [],
        rules: [Rule] = [],
        refine: RefineSettings = RefineSettings(),
        historyLimit: Int = 200,
        paletteHotkey: Hotkey = .default,
        showMenuBarItem: Bool = true
    ) {
        self.version = version
        self.targets = targets
        self.rules = rules
        self.refine = refine
        self.historyLimit = historyLimit
        self.paletteHotkey = paletteHotkey
        self.showMenuBarItem = showMenuBarItem
    }

    enum CodingKeys: String, CodingKey { case version, targets, rules, refine, historyLimit, paletteHotkey, showMenuBarItem }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        targets = try c.decodeIfPresent([TargetEntry].self, forKey: .targets) ?? []
        rules = try c.decodeIfPresent([Rule].self, forKey: .rules) ?? []
        refine = try c.decodeIfPresent(RefineSettings.self, forKey: .refine) ?? RefineSettings()
        historyLimit = try c.decodeIfPresent(Int.self, forKey: .historyLimit) ?? 200
        paletteHotkey = try c.decodeIfPresent(Hotkey.self, forKey: .paletteHotkey) ?? .default
        showMenuBarItem = try c.decodeIfPresent(Bool.self, forKey: .showMenuBarItem) ?? true
    }
}

/// Reads and writes the config as stable, diff-friendly JSON.
public enum ConfigCodec {
    public static func encode(_ config: Config) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(config)
        data.append(0x0A) // trailing newline
        return data
    }

    public static func decode(_ data: Data) throws -> Config {
        try JSONDecoder().decode(Config.self, from: data)
    }
}

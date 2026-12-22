import Foundation

/// Minimal INI parser for Firefox-style `profiles.ini`.
public enum INI {
    public static func parse(_ text: String) -> [(section: String, values: [String: String])] {
        var result: [(section: String, values: [String: String])] = []
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix(";") || line.hasPrefix("#") { continue }
            if line.hasPrefix("["), line.hasSuffix("]") {
                result.append((String(line.dropFirst().dropLast()), [:]))
                continue
            }
            guard !result.isEmpty, let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            result[result.count - 1].values[key] = value
        }
        return result
    }
}

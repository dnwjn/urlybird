import Foundation

/// Typed or pasted text turned into list values (the pill fields in Settings).
public enum ListInput {
    /// Adds the values in `text` (split on commas, spaces and new lines) to
    /// `values`. Each is normalised first; empty ones and ones already in the
    /// list are skipped. `duplicate` is the first value that was already there.
    public static func add(
        _ text: String, to values: [String], normalize: (String) -> String = { $0 }
    ) -> (values: [String], duplicate: String?) {
        var result = values
        var duplicate: String?
        let parts = text.split(whereSeparator: { $0 == "," || $0.isWhitespace })
        for part in parts {
            let value = normalize(String(part))
            guard !value.isEmpty else { continue }
            if result.contains(value) {
                duplicate = duplicate ?? value
            } else {
                result.append(value)
            }
        }
        return (result, duplicate)
    }
}

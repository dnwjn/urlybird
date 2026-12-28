import SwiftUI
import URLyBirdCore

/// The days of a time condition: one connected row of seven toggles (ISO,
/// Monday first) plus quick choices.
struct DayPicker: View {
    @Binding var days: Set<Int>

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(1...7, id: \.self) { day in
                    let on = days.contains(day)
                    Button {
                        if on { days.remove(day) } else { days.insert(day) }
                    } label: {
                        Text(String(RuleDescription.dayNames[day - 1].prefix(1)))
                            .font(ControlStyle.keycapFont)
                            .foregroundStyle(on ? Color.white : Color.primary)
                            .frame(width: 26, height: 24)
                            .background(on ? Color.accentColor : Color.clear)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(RuleDescription.dayNames[day - 1])
                    .accessibilityLabel(RuleDescription.dayNames[day - 1])
                    .accessibilityAddTraits(on ? .isSelected : [])
                    if day < 7 { Divider().frame(height: 24) }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: ControlStyle.radius))
            .fieldWell(active: false)

            ForEach([("Weekdays", RuleDescription.weekdays), ("Weekend", RuleDescription.weekend), ("Every day", RuleDescription.everyDay)], id: \.0) { name, set in
                Button(name) { days = set }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundStyle(days == set ? Color.accentColor : Color.secondary)
            }
        }
    }
}

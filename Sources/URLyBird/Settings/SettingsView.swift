import SwiftUI

struct SettingsView: View {
    let model: AppModel

    var body: some View {
        TabView {
            TargetsTab(model: model)
                .tabItem { Label("Targets", systemImage: "square.stack") }
            RulesTab(model: model)
                .tabItem { Label("Rules", systemImage: "arrow.triangle.branch") }
            LinksTab(model: model)
                .tabItem { Label("Links", systemImage: "link") }
            GeneralTab(model: model)
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 620, height: 520)
    }
}

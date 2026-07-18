import SwiftUI

struct RootView: View {
    @AppStorage("rota.theme") private var themeRaw = AppTheme.system.rawValue

    var body: some View {
        HomeView()
            .preferredColorScheme(AppTheme(rawValue: themeRaw)?.colorScheme)
            .tint(RotaColor.chalkCoral)
    }
}

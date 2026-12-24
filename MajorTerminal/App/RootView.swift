import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        ZStack {
            if store.showSplash {
                SplashView()
            } else {
                TabView(selection: $store.selectedTab) {
                    HomeView()
                        .tabItem { Label("الرئيسية", systemImage: "house") }
                        .tag(0)
                    ProjectsExplorerView()
                        .tabItem { Label("المشاريع", systemImage: "folder") }
                        .tag(1)
                    MajorChatView()
                        .tabItem { Label("MAJOR", systemImage: "terminal.fill") }
                        .tag(2)
                    TerminalView()
                        .tabItem { Label("الطرفية", systemImage: "chevron.left.forwardslash.chevron.right") }
                        .tag(3)
                    SettingsView()
                        .tabItem { Label("الإعدادات", systemImage: "gearshape") }
                        .tag(4)
                }
                .tint(MT.primary)
                .preferredColorScheme(.dark)
            }
        }
    }
}

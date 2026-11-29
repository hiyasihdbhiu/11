import SwiftUI

@main
struct V2PanelApp: App {
    @StateObject private var vm = PanelViewModel()

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("面板", systemImage: "chart.xyaxis.line") }
                GateView()
                    .tabItem { Label("闸门", systemImage: "lock.shield") }
                ManualView()
                    .tabItem { Label("手册V3", systemImage: "book.closed") }
            }
            .environmentObject(vm)
            .preferredColorScheme(.dark)
        }
    }
}

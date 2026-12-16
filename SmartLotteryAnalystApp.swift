import SwiftUI

@main
struct SmartLotteryAnalystApp: App {
    @StateObject private var store = LotteryStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

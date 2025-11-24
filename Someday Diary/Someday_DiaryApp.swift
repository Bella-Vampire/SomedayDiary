import SwiftUI

@main
struct SomedayDiaryApp: App {
    @State private var showSplash = true        // 스플래시 표시 여부

    var body: some Scene {
        WindowGroup {
            if showSplash {
                SplashView(isActive: $showSplash)   // ✅ 바인딩 넘김
            } else {
                ContentView()                      // 네가 쓰고 있는 메인 뷰
            }
        }
    }
}

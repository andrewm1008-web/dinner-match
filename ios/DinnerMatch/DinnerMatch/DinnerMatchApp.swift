import SwiftUI

@main
struct DinnerMatchApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Brand.tomato)
        }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store

    var body: some View {
        TabView {
            DiscoverView()
                .background(Color(.systemGroupedBackground))
                .tabItem { Label("Discover", systemImage: "rectangle.stack.fill") }
            ShortlistView()
                .tabItem { Label("Shortlist", systemImage: "heart.fill") }
                .badge(store.shortlistCount)
        }
        .fullScreenCover(isPresented: .init(get: { !store.onboarded }, set: { _ in })) {
            OnboardingView().environment(store)
        }
    }
}

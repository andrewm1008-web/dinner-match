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

    init() {
        // Pairing was removed; forget anything it saved.
        UserDefaults.standard.removeObject(forKey: "dinnerMatch.partner.v2")
        UserDefaults.standard.removeObject(forKey: "backendURL")
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            DiscoverView()
                .background(Color(.systemGroupedBackground))
                .tabItem { Label("Discover", systemImage: "rectangle.stack.fill") }
                .tag(0)
            ShortlistView()
                .tabItem { Label("Shortlist", systemImage: "heart.fill") }
                .badge(store.shortlistCount)
                .tag(1)
            ShoppingView()
                .tabItem { Label("Shop", systemImage: "cart.fill") }
                .badge(store.shoppingLeft)
                .tag(2)
        }
        .fullScreenCover(isPresented: .init(get: { !store.onboarded }, set: { _ in })) {
            OnboardingView().environment(store)
        }
    }
}

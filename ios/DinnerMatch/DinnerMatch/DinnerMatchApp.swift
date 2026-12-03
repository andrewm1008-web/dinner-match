import SwiftUI

@main
struct DinnerMatchApp: App {
    @State private var store = Store()
    @State private var partner = Partner()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(partner)
                .tint(Brand.tomato)
                .onAppear { connect() }
        }
    }

    /// Sends every swipe to the partner.
    private func connect() {
        store.onSwipe = { id, verdict in Task { await partner.record(id, verdict) } }
        store.onReset = { old in Task { await partner.clearMine(old) } }
        store.onListChange = { partner.listChanged() }
        partner.readList = { store.shoppingSnapshot }
        partner.writeList = { store.applyShared($0) }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(Partner.self) private var partner
    @Environment(\.scenePhase) private var phase
    @State private var tab = 0
    @State private var detail: Recipe?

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
                .tag(3)
            TogetherView()
                .tabItem { Label("Together", systemImage: "person.2.fill") }
                .badge(partner.paired ? partner.matches(with: store.history).count : 0)
                .tag(2)
        }
        .overlay {
            if let id = partner.celebrate, let recipe = store.recipe(id) {
                MatchOverlay(recipe: recipe, partnerName: partner.partnerName ?? "your partner",
                             open: { partner.celebrate = nil; detail = recipe },
                             close: { withAnimation { partner.celebrate = nil } })
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: partner.celebrate)
        .sheet(item: $detail) { RecipeDetail(recipe: $0) }
        .fullScreenCover(isPresented: .init(get: { !store.onboarded }, set: { _ in })) {
            OnboardingView().environment(store)
        }
        .onChange(of: phase) { _, now in
            if now == .active { Task { await partner.sync(history: store.history, force: true) } }
        }
        // While the app is open, check for the partner's new swipes every 20 seconds.
        .task(id: partner.paired) {
            while partner.paired && !Task.isCancelled {
                await partner.sync(history: store.history, force: true)
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }
}

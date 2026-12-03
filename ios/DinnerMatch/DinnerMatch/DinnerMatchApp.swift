import SwiftUI
import CloudKit

@main
struct DinnerMatchApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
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

    /// Sends every swipe to the partner, and hands invite links to the partner model.
    private func connect() {
        store.onSwipe = { id, verdict in Task { await partner.record(id, verdict) } }
        store.onReset = { old in Task { await partner.clearMine(old) } }
        ShareInbox.shared.handler = { metadata in
            Task { await partner.accept(metadata, history: store.history) }
        }
        partner.checkCredential()
    }
}

/// Invite links (CloudKit shares) arrive through the scene delegate.
final class ShareInbox {
    static let shared = ShareInbox()
    var handler: ((CKShare.Metadata) -> Void)? {
        didSet { if let pending, let handler { handler(pending); self.pending = nil } }
    }
    private var pending: CKShare.Metadata?

    func receive(_ metadata: CKShare.Metadata) {
        if let handler { handler(metadata) } else { pending = metadata }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = SceneDelegate.self
        if let metadata = options.cloudKitShareMetadata { ShareInbox.shared.receive(metadata) }
        return config
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        ShareInbox.shared.receive(metadata)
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

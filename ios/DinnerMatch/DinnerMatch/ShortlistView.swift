import SwiftUI

struct ShortlistView: View {
    @Environment(Store.self) private var store
    @State private var detail: Recipe?
    @State private var confirmReset = false
    @State private var deciding = false

    var body: some View {
        NavigationStack {
            List {
                if store.shortlistCount == 0 {
                    ContentUnavailableView("Nothing saved yet",
                                           systemImage: "heart",
                                           description: Text("Swipe right on a dish to save it here. Swipe up for tonight."))
                        .listRowBackground(Color.clear)
                }
                if store.shortlistCount > 1 {
                    Section {
                        DeciderBanner(title: "Can’t decide?", subtitle: "Let the app pick from your \(store.shortlistCount) saves") { deciding = true }
                    }
                }
                if !store.tonight.isEmpty {
                    Section("Tonight") { ForEach(store.tonight) { row($0, tonight: true) } }
                }
                if !store.saved.isEmpty {
                    Section("Saved") { ForEach(store.saved) { row($0, tonight: false) } }
                }
            }
            .navigationTitle("Shortlist")
            .toolbar {
                if store.shortlistCount > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        ShareLink(item: shareText, subject: Text("Dinner ideas")) { Image(systemName: "square.and.arrow.up") }
                            .accessibilityLabel("Share shortlist")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Start over", systemImage: "arrow.counterclockwise", role: .destructive) { confirmReset = true }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .confirmationDialog("Start over?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Clear swipes and shortlist", role: .destructive) { store.startOver() }
            } message: {
                Text("Every recipe goes back in the deck. TikToks you added stay.")
            }
            .sheet(item: $detail) { RecipeDetail(recipe: $0) }
            .sheet(isPresented: $deciding) { DeciderView(start: .shortlist) }
        }
    }

    private var shareText: String {
        (store.tonight + store.saved).map { "\($0.name) (@\($0.user))\n\($0.tiktokURL.absoluteString)" }.joined(separator: "\n\n")
    }

    private func row(_ r: Recipe, tonight: Bool) -> some View {
        Button { detail = r } label: {
            HStack(spacing: 12) {
                Image(systemName: r.symbol)
                    .font(.headline).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(tonight ? Brand.saffron : Brand.tomato, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                    Text("@\(r.user) · \(r.plays.compact) plays").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .swipeActions(edge: .trailing) {
            Button("Remove", systemImage: "trash", role: .destructive) { withAnimation { store.set(r.id, .no) } }
        }
        .swipeActions(edge: .leading) {
            Button(tonight ? "Not tonight" : "Tonight", systemImage: tonight ? "star.slash" : "star.fill") {
                withAnimation { store.set(r.id, tonight ? .yes : .up) }
            }
            .tint(Brand.saffron)
        }
    }
}

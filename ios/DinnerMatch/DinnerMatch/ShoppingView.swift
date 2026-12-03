import SwiftUI

struct ShoppingView: View {
    @Environment(Store.self) private var store
    @Environment(Partner.self) private var partner
    @State private var detail: Recipe?
    @State private var newItem = ""
    @State private var confirmClear = false
    @State private var choosing = false
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            List {
                if store.shoppingRecipes.isEmpty && store.extras.isEmpty {
                    emptyState
                } else {
                    cookingSection
                    ForEach(store.shoppingAisles, id: \.aisle) { group in
                        Section(group.aisle) {
                            ForEach(group.lines) { line in row(line) }
                        }
                    }
                }
                Section {
                    HStack {
                        Image(systemName: "plus.circle.fill").foregroundStyle(Brand.tomato).font(.title3)
                        TextField("Add an item", text: $newItem)
                            .focused($typing)
                            .submitLabel(.done)
                            .onSubmit { store.addExtra(newItem); newItem = "" }
                    }
                }
            }
            .navigationTitle("Shopping")
            .refreshable { await partner.sync(history: store.history, force: true) }
            .task { await partner.sync(history: store.history) }
            .toolbar {
                if store.shoppingLeft > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        ShareLink(item: store.shoppingText, subject: Text("Shopping list")) { Image(systemName: "square.and.arrow.up") }
                            .accessibilityLabel("Share shopping list")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Add dishes", systemImage: "plus") { choosing = true }
                        Button("Clear ticked items", systemImage: "checkmark.circle") { withAnimation { store.clearTicked() } }
                            .disabled(store.ticked.isEmpty)
                        Button("Clear the list", systemImage: "trash", role: .destructive) { confirmClear = true }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
            .confirmationDialog("Clear the shopping list?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear everything", role: .destructive) { withAnimation { store.clearList() } }
            }
            .sheet(item: $detail) { RecipeDetail(recipe: $0) }
            .sheet(isPresented: $choosing) { DishPicker() }
        }
    }

    private var emptyState: some View {
        Section {
            VStack(spacing: 14) {
                Image(systemName: "cart.fill").font(.system(size: 40)).foregroundStyle(.white)
                    .frame(width: 84, height: 84).background(Brand.basil, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                Text("Your shopping list").font(Brand.display(28))
                Text(partner.paired && partner.partnerName != nil
                     ? "Pick the dinners you’re cooking and every ingredient lands here, sorted by aisle. \(partner.partnerName!) sees the same list."
                     : "Pick the dinners you’re cooking and every ingredient lands here, sorted by aisle.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                Button { choosing = true } label: { PillLabel(text: "Choose dinners", symbol: "plus") }
                    .buttonStyle(.plain)
                    .disabled(store.shortlistCount == 0)
                if store.shortlistCount == 0 {
                    Text("Save a few dinners in Discover first.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
        }
    }

    @ViewBuilder private var cookingSection: some View {
        let missingTonight = store.tonight.filter { !store.onList($0.id) && $0.ingredients?.isEmpty == false }
        Section {
            ForEach(store.shoppingRecipes) { r in
                Button { detail = r } label: {
                    HStack(spacing: 12) {
                        Image(systemName: r.symbol).font(.subheadline).foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(store.verdict(for: r.id) == .up ? Brand.saffron : Brand.tomato, in: RoundedRectangle(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r.name).font(.subheadline.weight(.semibold))
                            Text("\(r.ingredients?.count ?? 0) ingredients\(r.ingredientsFrom == "typical" ? " · typical, not from the video" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button("Remove", systemImage: "minus.circle", role: .destructive) { withAnimation { store.removeFromList(r.id) } }
                }
            }
            if !missingTonight.isEmpty {
                Button {
                    withAnimation { missingTonight.forEach { store.addToList($0.id) } }
                } label: {
                    Label("Add tonight’s \(missingTonight.count == 1 ? "dinner" : "\(missingTonight.count) dinners")", systemImage: "star.fill")
                        .foregroundStyle(Brand.saffron)
                }
            }
            Button { choosing = true } label: { Label("Add dishes", systemImage: "plus") }
        } header: {
            HStack {
                Text("Cooking")
                if partner.paired, let name = partner.partnerName {
                    Label("Shared with \(name)", systemImage: "person.2.fill")
                        .labelStyle(.titleAndIcon).textCase(nil).foregroundStyle(Brand.basil)
                }
                Spacer()
                Text("\(store.shoppingLeft) to buy").textCase(nil)
            }
        }
    }

    private func row(_ line: ShopLine) -> some View {
        let done = store.ticked.contains(line.key)
        return Button {
            withAnimation(.snappy) { store.toggleTick(line.key) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(done ? Brand.basil : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(line.item.prefix(1).uppercased() + line.item.dropFirst())
                            .strikethrough(done).foregroundStyle(done ? .secondary : .primary)
                        Spacer()
                        if !line.amounts.isEmpty {
                            Text(line.amounts.joined(separator: " + "))
                                .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    if line.recipes.count > 1 {
                        Text(line.recipes.joined(separator: " · ")).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: done)
        .swipeActions {
            if line.key.hasPrefix("extra:") {
                Button("Delete", systemImage: "trash", role: .destructive) { withAnimation { store.removeExtra(line.item) } }
            }
        }
    }
}

/// Choose which saved dinners go on the shopping list.
struct DishPicker: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if store.shortlistCount == 0 {
                    ContentUnavailableView("Nothing saved yet", systemImage: "heart",
                                           description: Text("Swipe right on dinners in Discover, then add them here."))
                }
                if !store.tonight.isEmpty { Section("Tonight") { ForEach(store.tonight) { pick($0) } } }
                if !store.saved.isEmpty { Section("Saved") { ForEach(store.saved) { pick($0) } } }
            }
            .navigationTitle("Add dishes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func pick(_ r: Recipe) -> some View {
        let on = store.onList(r.id)
        let has = r.ingredients?.isEmpty == false
        return Button {
            withAnimation { on ? store.removeFromList(r.id) : store.addToList(r.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(on ? Brand.basil : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name).font(.body.weight(.semibold))
                    Text(has ? "\(r.ingredients!.count) ingredients" : "No ingredient list for this one")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!has)
    }
}

/// The ingredients block on a recipe page.
struct IngredientsCard: View {
    @Environment(Store.self) private var store
    let recipe: Recipe

    var body: some View {
        if let list = recipe.ingredients, !list.isEmpty {
            let on = store.onList(recipe.id)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Ingredients").font(.headline)
                    Spacer()
                    Text("\(list.count)").font(.subheadline).foregroundStyle(.secondary)
                }
                if recipe.ingredientsFrom == "typical" {
                    Label("The video doesn’t list them, so these are the usual ingredients for this dish.", systemImage: "info.circle")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(list, id: \.self) { ing in
                        HStack(alignment: .firstTextBaseline) {
                            Text("•").foregroundStyle(Brand.tomato)
                            Text(ing.item.prefix(1).uppercased() + ing.item.dropFirst())
                            Spacer()
                            Text(ing.qty).foregroundStyle(.secondary).font(.subheadline)
                        }
                    }
                }
                Button {
                    withAnimation { on ? store.removeFromList(recipe.id) : store.addToList(recipe.id) }
                } label: {
                    Label(on ? "On your shopping list" : "Add to shopping list", systemImage: on ? "checkmark.circle.fill" : "cart.badge.plus")
                        .font(.headline).frame(maxWidth: .infinity).frame(height: 46)
                }
                .buttonStyle(.bordered).tint(Brand.basil)
                .sensoryFeedback(.success, trigger: on)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

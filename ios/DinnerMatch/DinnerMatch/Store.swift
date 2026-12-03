import SwiftUI
import Observation

struct Recipe: Codable, Identifiable, Hashable {
    let id: String
    let user: String
    var name: String
    var category: String
    var creator: String
    var caption: String
    var plays: Int
    var likes: Int
    var seconds: Int
    var mine: Bool?
    var ingredients: [Ingredient]?
    /// "caption" when the list came from the creator; "typical" when it's the usual ingredients for the dish.
    var ingredientsFrom: String?

    var tiktokURL: URL { URL(string: "https://www.tiktok.com/@\(user)/video/\(id)")! }
    var isMine: Bool { mine ?? false }

    var symbol: String {
        switch category {
        case "Chicken": "bird.fill"
        case "Beef": "flame.fill"
        case "Pasta": "fork.knife"
        case "Seafood": "fish.fill"
        case "Wraps & tacos": "takeoutbag.and.cup.and.straw.fill"
        case "Bakes": "oven.fill"
        case "Noodles": "frying.pan.fill"
        case "Veggie": "leaf.fill"
        default: "star.fill"
        }
    }
}

struct Ingredient: Codable, Hashable {
    let qty: String
    let item: String
    let aisle: String
}

enum Verdict: String, Codable { case yes, no, up }

struct Decision: Codable, Hashable {
    let id: String
    var verdict: Verdict
}

/// Everything the person has done, kept between launches.
private struct Saved: Codable {
    var history: [Decision] = []
    var mine: [Recipe] = []
    var onboarded = false
    var category = "All"
    // Added later, so optional for older saves.
    var shopping: [String]?
    var ticked: [String]?
    var extras: [String]?
}

@Observable
final class Store {
    static let categoryOrder = ["Chicken", "Beef", "Pasta", "Seafood", "Wraps & tacos", "Noodles", "Bakes", "Veggie"]
    static let addedByYou = "Added by you"

    let bundled: [Recipe]
    private(set) var history: [Decision] = [] { didSet { persist() } }
    private(set) var mine: [Recipe] = [] { didSet { persist() } }
    var onboarded = false { didSet { persist() } }
    var category = "All" { didSet { persist() } }
    /// Recipes whose ingredients are on the shopping list, in the order they were added.
    private(set) var shopping: [String] = [] { didSet { persist() } }
    /// Shopping list lines that have been ticked off (by `ShopLine.key`).
    private(set) var ticked: Set<String> = [] { didSet { persist() } }
    /// Things typed in by hand.
    private(set) var extras: [String] = [] { didSet { persist() } }

    /// Which way the top card should fly when it leaves. Set just before a decision.
    var exit: Verdict = .no

    /// Recipes downloaded from the website that weren't in the app when it was built.
    private(set) var fetched: [Recipe] = []
    /// Videos the last refresh brought in; they go to the top of the deck.
    private(set) var newlyAdded: Set<String> = []
    /// A shuffled order for the deck after a refresh; empty means most-played first.
    private var rank: [String: Int] = [:]
    static let feedURL = URL(string: "https://andrewm1008-web.github.io/dinner-match/recipes.json")!
    private let feedKey = "dinnerMatch.feed"

    private let key = "dinnerMatch.v2"
    private var loading = true

    init() {
        if let url = Bundle.main.url(forResource: "recipes", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([Recipe].self, from: data) {
            bundled = list
        } else {
            bundled = []
        }
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            history = saved.history
            mine = saved.mine
            onboarded = saved.onboarded
            category = saved.category
            shopping = saved.shopping ?? []
            ticked = Set(saved.ticked ?? [])
            extras = saved.extras ?? []
        }
        if let data = UserDefaults.standard.data(forKey: feedKey),
           let list = try? JSONDecoder().decode([Recipe].self, from: data) {
            fetched = list
        }
        loading = false
    }

    private func persist() {
        guard !loading else { return }
        let saved = Saved(history: history, mine: mine, onboarded: onboarded, category: category,
                          shopping: shopping, ticked: Array(ticked), extras: extras)
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: key) }
    }

    var all: [Recipe] { mine + fetched + bundled }

    /// Downloads the latest recipe list, adds any new videos and shuffles the deck.
    /// Returns how many new videos it found.
    @MainActor
    func refresh() async throws -> Int {
        var request = URLRequest(url: Self.feedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let list = try JSONDecoder().decode([Recipe].self, from: data)
        let known = Set(bundled.map(\.id)).union(mine.map(\.id))
        let before = Set(all.map(\.id))
        let extra = list.filter { !known.contains($0.id) }
        let added = extra.filter { !before.contains($0.id) }
        fetched = extra
        if let encoded = try? JSONEncoder().encode(extra) { UserDefaults.standard.set(encoded, forKey: feedKey) }
        newlyAdded = Set(added.map(\.id))
        rank = Dictionary(uniqueKeysWithValues: all.map(\.id).shuffled().enumerated().map { ($1, $0) })
        return added.count
    }

    func recipe(_ id: String) -> Recipe? { all.first { $0.id == id } }

    var categories: [String] {
        let present = Set(all.map(\.category))
        var list = ["All"] + Self.categoryOrder.filter(present.contains)
        if !mine.isEmpty { list.append(Self.addedByYou) }
        return list
    }

    /// Recipes still to swipe under the current filter, most-played first,
    /// with the person's own additions on top.
    var deck: [Recipe] {
        let decided = Set(history.map(\.id))
        let fresh = all.filter { !decided.contains($0.id) }
        let filtered: [Recipe]
        switch category {
        case "All": filtered = fresh
        case Self.addedByYou: filtered = fresh.filter(\.isMine)
        default: filtered = fresh.filter { $0.category == category }
        }
        if rank.isEmpty {
            return filtered.sorted { ($0.isMine ? 1 : 0, $0.plays) > ($1.isMine ? 1 : 0, $1.plays) }
        }
        // After a refresh: your own first, then the new videos, then a fresh shuffle.
        func key(_ r: Recipe) -> (Int, Int, Int) {
            (r.isMine ? 0 : 1, newlyAdded.contains(r.id) ? 0 : 1, rank[r.id] ?? Int.max)
        }
        return filtered.sorted { key($0) < key($1) }
    }

    var tonight: [Recipe] { history.filter { $0.verdict == .up }.compactMap { recipe($0.id) } }
    var saved: [Recipe] { history.filter { $0.verdict == .yes }.reversed().compactMap { recipe($0.id) } }
    var shortlistCount: Int { tonight.count + saved.count }

    func verdict(for id: String) -> Verdict? { history.last { $0.id == id }?.verdict }

    func decide(_ id: String, _ verdict: Verdict) {
        history.removeAll { $0.id == id }
        history.append(Decision(id: id, verdict: verdict))
    }

    func set(_ id: String, _ verdict: Verdict) {
        if let i = history.firstIndex(where: { $0.id == id }) { history[i].verdict = verdict }
        else { history.append(Decision(id: id, verdict: verdict)) }
    }

    @discardableResult
    func undo() -> Recipe? {
        guard let last = history.popLast() else { return nil }
        return recipe(last.id)
    }

    func startOver() {
        history.removeAll()
    }

    func add(_ recipe: Recipe) {
        mine.removeAll { $0.id == recipe.id }
        history.removeAll { $0.id == recipe.id }
        mine.insert(recipe, at: 0)
    }

    func removeAdded(_ id: String) {
        mine.removeAll { $0.id == id }
        history.removeAll { $0.id == id }
    }
}

// MARK: Shopping list

struct ShopLine: Identifiable, Hashable {
    let key: String
    let item: String
    let amounts: [String]
    let recipes: [String]
    var id: String { key }
}

extension Store {
    static let aisleOrder = ["Fruit & veg", "Meat & fish", "Fridge", "Bakery", "Pasta, rice & noodles",
                             "Tins, jars & sauces", "Frozen", "Herbs, spices & baking", "Other", "Extras"]

    var shoppingRecipes: [Recipe] { shopping.compactMap { recipe($0) } }

    func onList(_ id: String) -> Bool { shopping.contains(id) }

    func addToList(_ id: String) {
        guard !shopping.contains(id), recipe(id)?.ingredients?.isEmpty == false else { return }
        shopping.append(id)
    }

    func removeFromList(_ id: String) { shopping.removeAll { $0 == id } }

    func toggleTick(_ key: String) {
        if ticked.contains(key) { ticked.remove(key) } else { ticked.insert(key) }
    }

    func addExtra(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !extras.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) else { return }
        extras.append(t)
    }

    func removeExtra(_ text: String) { extras.removeAll { $0 == text }; ticked.remove("extra:" + text.lowercased()) }

    func clearTicked() {
        let done = ticked
        extras.removeAll { done.contains("extra:" + $0.lowercased()) }
        ticked = []
    }

    func clearList() { shopping = []; extras = []; ticked = [] }

    /// Every ingredient for the chosen recipes, merged by name and grouped by aisle.
    var shoppingAisles: [(aisle: String, lines: [ShopLine])] {
        var lines: [String: (item: String, aisle: String, amounts: [String], recipes: [String])] = [:]
        var order: [String] = []
        for r in shoppingRecipes {
            for ing in r.ingredients ?? [] {
                let key = ing.item.lowercased()
                if lines[key] == nil { lines[key] = (ing.item, ing.aisle, [], []); order.append(key) }
                if !ing.qty.isEmpty { lines[key]!.amounts.append(ing.qty) }
                if !lines[key]!.recipes.contains(r.name) { lines[key]!.recipes.append(r.name) }
            }
        }
        var grouped: [String: [ShopLine]] = [:]
        for key in order {
            let l = lines[key]!
            grouped[l.aisle, default: []].append(ShopLine(key: key, item: l.item, amounts: l.amounts, recipes: l.recipes))
        }
        if !extras.isEmpty {
            grouped["Extras"] = extras.map { ShopLine(key: "extra:" + $0.lowercased(), item: $0, amounts: [], recipes: []) }
        }
        let known = Set(Self.aisleOrder)
        let names = Self.aisleOrder + grouped.keys.filter { !known.contains($0) }.sorted()
        return names.compactMap { a in grouped[a].map { (a, $0.sorted { $0.item.localizedCaseInsensitiveCompare($1.item) == .orderedAscending }) } }
    }

    var shoppingLeft: Int {
        shoppingAisles.reduce(0) { $0 + $1.lines.filter { !ticked.contains($0.key) }.count }
    }

    var shoppingText: String {
        var out = "Shopping list"
        if !shoppingRecipes.isEmpty { out += " for " + shoppingRecipes.map(\.name).joined(separator: ", ") }
        for group in shoppingAisles {
            let open = group.lines.filter { !ticked.contains($0.key) }
            guard !open.isEmpty else { continue }
            out += "\n\n" + group.aisle.uppercased()
            for l in open { out += "\n• " + l.item + (l.amounts.isEmpty ? "" : " (" + l.amounts.joined(separator: " + ") + ")") }
        }
        return out
    }
}

extension Int {
    /// 7_800_000 → "7.8M", 325_800 → "326K"
    var compact: String {
        switch self {
        case 1_000_000...: String(format: "%.1fM", Double(self) / 1_000_000).replacingOccurrences(of: ".0M", with: "M")
        case 1_000...: "\(Int((Double(self) / 1_000).rounded()))K"
        default: "\(self)"
        }
    }

    /// 78 → "1:18"
    var clock: String { String(format: "%d:%02d", self / 60, self % 60) }
}

enum Brand {
    static let tomato = Color(red: 0.898, green: 0.224, blue: 0.122)
    static let basil = Color(red: 0.184, green: 0.62, blue: 0.267)
    static let saffron = Color(red: 0.949, green: 0.663, blue: 0.0)

    /// The one display face: heavy, condensed, upright.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.condensed)
    }
}

extension View {
    /// One light from above: a tight contact shadow plus a soft falloff, no glow.
    func groundedShadow() -> some View {
        self.shadow(color: .black.opacity(0.22), radius: 1.5, y: 1)
            .shadow(color: .black.opacity(0.14), radius: 18, y: 14)
    }

    /// A frosted dock: Liquid Glass where the system has it, thick material before.
    @ViewBuilder func glassDock() -> some View {
        if #available(iOS 26, *) {
            self.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            self.background(.thickMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
        }
    }
}

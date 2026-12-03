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

    /// Which way the top card should fly when it leaves. Set just before a decision.
    var exit: Verdict = .no

    /// Told about every swipe change (nil verdict = undone), so a partner can see it.
    @ObservationIgnored var onSwipe: ((String, Verdict?) -> Void)?
    /// Told when every swipe is cleared, with what was cleared.
    @ObservationIgnored var onReset: (([Decision]) -> Void)?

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
        }
        loading = false
    }

    private func persist() {
        guard !loading else { return }
        let saved = Saved(history: history, mine: mine, onboarded: onboarded, category: category)
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: key) }
    }

    var all: [Recipe] { mine + bundled }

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
        return filtered.sorted { ($0.isMine ? 1 : 0, $0.plays) > ($1.isMine ? 1 : 0, $1.plays) }
    }

    var tonight: [Recipe] { history.filter { $0.verdict == .up }.compactMap { recipe($0.id) } }
    var saved: [Recipe] { history.filter { $0.verdict == .yes }.reversed().compactMap { recipe($0.id) } }
    var shortlistCount: Int { tonight.count + saved.count }

    func verdict(for id: String) -> Verdict? { history.last { $0.id == id }?.verdict }

    func decide(_ id: String, _ verdict: Verdict) {
        history.removeAll { $0.id == id }
        history.append(Decision(id: id, verdict: verdict))
        onSwipe?(id, verdict)
    }

    func set(_ id: String, _ verdict: Verdict) {
        if let i = history.firstIndex(where: { $0.id == id }) { history[i].verdict = verdict }
        else { history.append(Decision(id: id, verdict: verdict)) }
        onSwipe?(id, verdict)
    }

    @discardableResult
    func undo() -> Recipe? {
        guard let last = history.popLast() else { return nil }
        onSwipe?(last.id, nil)
        return recipe(last.id)
    }

    func startOver() {
        let old = history
        history.removeAll()
        onReset?(old)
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

    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .serif).italic()
    }
}

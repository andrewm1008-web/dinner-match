import SwiftUI

/// "Can't decide?" Shuffles through saved dinners and lands on one.
struct DeciderView: View {
    @Environment(Store.self) private var store
    @Environment(Partner.self) private var partner
    @Environment(\.dismiss) private var dismiss

    enum Source: String, CaseIterable, Identifiable {
        case matches = "Matches", shortlist = "Shortlist", tonight = "Tonight"
        var id: String { rawValue }
    }

    @State private var source: Source
    @State private var shown: Recipe?
    @State private var picked: Recipe?
    @State private var spinning = false
    @State private var tick = 0
    @State private var detail: Recipe?

    init(start: Source = .shortlist) { _source = State(initialValue: start) }

    private var sources: [Source] {
        var list: [Source] = []
        if partner.paired { list.append(.matches) }
        list.append(.shortlist)
        if !store.tonight.isEmpty { list.append(.tonight) }
        return list
    }

    private var pool: [Recipe] {
        switch source {
        case .matches: partner.matches(with: store.history).compactMap { store.recipe($0) }
        case .shortlist: store.tonight + store.saved
        case .tonight: store.tonight
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                if sources.count > 1 {
                    Picker("Pick from", selection: $source) {
                        ForEach(sources) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(spinning)
                }

                Spacer(minLength: 0)

                if pool.isEmpty {
                    ContentUnavailableView(source == .matches ? "No matches yet" : "Nothing saved yet",
                                           systemImage: "dice",
                                           description: Text(source == .matches
                                                             ? "Once you and your partner save the same dinner, it can be picked here."
                                                             : "Swipe right on a few dinners first."))
                } else {
                    card
                    Text(caption).font(.subheadline).foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                if !pool.isEmpty { actions }
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dinner decider")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .sheet(item: $detail) { RecipeDetail(recipe: $0) }
            .sensoryFeedback(.selection, trigger: tick)
            .sensoryFeedback(.success, trigger: picked)
            .onChange(of: source) { picked = nil; shown = nil }
            .onAppear { if !sources.contains(source) { source = sources.first ?? .shortlist } }
        }
    }

    private var caption: String {
        if spinning { return "Choosing…" }
        if picked != nil { return "Tonight’s pick, from \(pool.count) \(pool.count == 1 ? "option" : "options")" }
        return "\(pool.count) \(pool.count == 1 ? "dinner" : "dinners") in the hat"
    }

    private var card: some View {
        let r = shown ?? picked
        return VStack(spacing: 16) {
            Image(systemName: r?.symbol ?? "dice.fill")
                .font(.system(size: 44, weight: .bold)).foregroundStyle(.white)
                .frame(width: 96, height: 96)
                .background(picked != nil && !spinning ? Brand.basil : Brand.tomato, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .contentTransition(.symbolEffect(.replace))
            Text(r?.name ?? "Can’t decide?")
                .font(Brand.display(32)).multilineTextAlignment(.center)
                .lineLimit(3).minimumScaleFactor(0.7)
                .frame(minHeight: 90)
                .contentTransition(.opacity)
            Text(r.map { "@\($0.user) · \($0.category)" } ?? "Let the app pick dinner for you.")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28).padding(.horizontal, 18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .scaleEffect(picked != nil && !spinning ? 1.0 : 0.97)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: picked)
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: 12) {
            if let picked, !spinning {
                Button { store.set(picked.id, .up); store.addToList(picked.id); dismiss() } label: {
                    PillLabel(text: store.verdict(for: picked.id) == .up ? "It’s tonight’s dinner" : "Cook this tonight", symbol: "star.fill")
                }
                .buttonStyle(.plain)
                HStack(spacing: 12) {
                    Button { detail = picked } label: {
                        Label("See the recipe", systemImage: "play.rectangle.fill").frame(maxWidth: .infinity).frame(height: 46)
                    }
                    Button(action: spin) {
                        Label("Pick again", systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity).frame(height: 46)
                    }
                    .disabled(pool.count < 2)
                }
                .buttonStyle(.bordered).font(.headline)
            } else {
                Button(action: spin) { PillLabel(text: "Pick for me", symbol: "dice.fill") }
                    .buttonStyle(.plain)
                    .disabled(spinning)
            }
        }
    }

    private func spin() {
        let options = pool
        guard !options.isEmpty, !spinning else { return }
        // Don't land on the same dinner twice in a row when there's a choice.
        let choices = options.count > 1 ? options.filter { $0.id != picked?.id } : options
        let winner = choices.randomElement()!
        spinning = true
        picked = nil
        Task {
            let steps = min(18, max(8, options.count * 3))
            for i in 0..<steps {
                let delay = 0.05 + 0.25 * pow(Double(i) / Double(steps), 2.2)
                withAnimation(.easeOut(duration: 0.1)) { shown = options[(i + Int.random(in: 0..<options.count)) % options.count] }
                tick += 1
                try? await Task.sleep(for: .seconds(delay))
            }
            withAnimation { shown = nil; picked = winner; spinning = false }
        }
    }
}

struct DeciderBanner: View {
    let title: String, subtitle: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "dice.fill")
                    .font(.title2.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.subheadline).opacity(0.85)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(14)
            .background(Brand.tomato, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
    }
}

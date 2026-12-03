import SwiftUI

struct DiscoverView: View {
    @Environment(Store.self) private var store
    @State private var detail: Recipe?
    @State private var adding = false
    @State private var toast: String?
    @State private var busy = false
    @State private var refreshing = false

    var body: some View {
        @Bindable var store = store
        let deck = store.deck
        VStack(spacing: 0) {
            header
            filters(count: deck.count)
            ZStack {
                if deck.isEmpty {
                    EmptyDeck(saved: store.shortlistCount) { store.startOver() }
                } else {
                    ForEach(Array(deck.prefix(2).enumerated()).reversed(), id: \.element.id) { index, recipe in
                        SwipeCard(recipe: recipe, isTop: index == 0,
                                  onDecide: { decide(recipe, $0) },
                                  onOpen: { detail = recipe })
                            .scaleEffect(index == 0 ? 1 : 0.95)
                            .offset(y: index == 0 ? 0 : 14)
                            .zIndex(index == 0 ? 1 : 0)
                            .transition(.asymmetric(insertion: .identity,
                                                    removal: .modifier(active: FlyOut(verdict: store.exit), identity: FlyOut(verdict: nil))))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .frame(maxHeight: .infinity)
            buttons(enabled: !deck.isEmpty)
                .padding(.vertical, 12)
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.thickMaterial, in: Capsule())
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $detail) { RecipeDetail(recipe: $0) }
        .sheet(isPresented: $adding) { AddTikTokView() }
        .sensoryFeedback(trigger: store.history.count) { old, new in
            guard new > old, let last = store.history.last else { return nil }
            switch last.verdict {
            case .up: return .success
            case .yes: return .impact(weight: .medium)
            case .no: return .impact(weight: .light)
            }
        }
    }

    private var header: some View {
        ZStack {
            Text("Dinner Match").font(Brand.display(32)).foregroundStyle(.white)
            HStack {
                Button(action: refresh) {
                    Image(systemName: "arrow.clockwise").font(.headline).foregroundStyle(Brand.tomato)
                        .rotationEffect(.degrees(refreshing ? 360 : 0))
                        .animation(refreshing ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: refreshing)
                        .frame(width: 36, height: 36).background(.white, in: Circle())
                }
                .disabled(refreshing)
                .accessibilityLabel("Get new videos")
                Spacer()
                Button { adding = true } label: {
                    Image(systemName: "plus").font(.headline).foregroundStyle(Brand.tomato)
                        .frame(width: 36, height: 36).background(.white, in: Circle())
                }
                .accessibilityLabel("Add a TikTok")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Brand.tomato.ignoresSafeArea(edges: .top))
    }

    /// Recipes not yet swiped in a category, for the menu's counts.
    private func remaining(in category: String) -> Int {
        let decided = Set(store.history.map(\.id))
        return store.all.filter { r in
            guard !decided.contains(r.id) else { return false }
            switch category {
            case "All": return true
            case Store.addedByYou: return r.isMine
            default: return r.category == category
            }
        }.count
    }

    private func symbol(for category: String) -> String {
        switch category {
        case "All": "square.grid.2x2.fill"
        case Store.addedByYou: "person.crop.circle.badge.plus"
        default: Recipe(id: "", user: "", name: "", category: category, creator: "", caption: "", plays: 0, likes: 0, seconds: 0).symbol
        }
    }

    private func filters(count: Int) -> some View {
        @Bindable var store = store
        return HStack {
            Menu {
                Picker("Category", selection: $store.category.animation(.snappy)) {
                    ForEach(store.categories, id: \.self) { cat in
                        Label("\(cat == "All" ? "All dinners" : cat) (\(remaining(in: cat)))", systemImage: symbol(for: cat))
                            .tag(cat)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: symbol(for: store.category)).font(.subheadline)
                    Text(store.category == "All" ? "All dinners" : store.category)
                        .font(.subheadline.weight(.bold))
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }
                .foregroundStyle(Brand.tomato)
                .padding(.horizontal, 14).frame(height: 36)
                .background(.white, in: Capsule())
                .contentShape(Capsule())
            }
            .accessibilityLabel("Category: \(store.category == "All" ? "All dinners" : store.category)")
            Spacer()
            Text(count == 1 ? "1 left" : "\(count) left")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .background(Brand.tomato)
    }

    private func buttons(enabled: Bool) -> some View {
        HStack(spacing: 0) {
            RoundButton(symbol: "arrow.uturn.backward", color: Brand.saffron, size: 48, label: "Undo") {
                withAnimation(.snappy) {
                    if let r = store.undo() { show("Back: \(r.name)") }
                }
            }
            .frame(maxWidth: .infinity)
            .disabled(store.history.isEmpty)
            RoundButton(symbol: "xmark", color: Brand.tomato, size: 60, label: "Skip") { decideTop(.no) }
                .frame(maxWidth: .infinity)
                .disabled(!enabled)
            RoundButton(symbol: "star.fill", color: Brand.saffron, size: 48, label: "Cook tonight") { decideTop(.up) }
                .frame(maxWidth: .infinity)
                .disabled(!enabled)
            RoundButton(symbol: "heart.fill", color: Brand.basil, size: 60, label: "Save") { decideTop(.yes) }
                .frame(maxWidth: .infinity)
                .disabled(!enabled)
        }
        .padding(8)
        .glassDock()
        .padding(.horizontal, 16)
    }

    private func refresh() {
        refreshing = true
        Task {
            do {
                let added = try await store.refresh()
                withAnimation(.snappy) { refreshing = false }
                switch added {
                case 0: show("No new videos yet. Deck shuffled.")
                case 1: show("1 new video added")
                default: show("\(added) new videos added")
                }
            } catch {
                refreshing = false
                show("Couldn’t get new videos. Check your connection.")
            }
        }
    }

    private func decideTop(_ v: Verdict) {
        guard let top = store.deck.first else { return }
        decide(top, v)
    }

    private func decide(_ recipe: Recipe, _ v: Verdict) {
        guard !busy else { return }
        busy = true
        store.exit = v
        // Let the card pick up its exit direction before it is removed.
        DispatchQueue.main.async {
            withAnimation(.easeIn(duration: 0.28)) { store.decide(recipe.id, v) }
            busy = false
            switch v {
            case .yes: show("Saved \(recipe.name)")
            case .up: DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { detail = recipe }
            case .no: break
            }
        }
    }

    private func show(_ message: String) {
        withAnimation(.snappy) { toast = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.snappy) { if toast == message { toast = nil } }
        }
    }
}

/// Sends a removed card off-screen in the direction of the decision.
private struct FlyOut: ViewModifier {
    let verdict: Verdict?
    func body(content: Content) -> some View {
        let w = 600.0
        let offset: CGSize = switch verdict {
        case .yes: CGSize(width: w, height: 60)
        case .no: CGSize(width: -w, height: 60)
        case .up: CGSize(width: 0, height: -1000)
        case nil: .zero
        }
        content
            .offset(offset)
            .rotationEffect(.degrees(verdict == .yes ? 22 : verdict == .no ? -22 : 0))
            .opacity(verdict == nil ? 1 : 0.6)
    }
}

struct SwipeCard: View {
    let recipe: Recipe
    let isTop: Bool
    let onDecide: (Verdict) -> Void
    let onOpen: () -> Void

    @State private var drag: CGSize = .zero
    @State private var muted = true
    @State private var progress = 0.0

    private var pending: Verdict? {
        if drag.width > 100 { return .yes }
        if drag.width < -100 { return .no }
        if drag.height < -120 && abs(drag.width) < 80 { return .up }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                TikTokPlayer(videoID: recipe.id, isActive: isTop, muted: muted || !isTop,
                             onProgress: { p in progress = p })
                    .background(Color.black)
                Button { muted.toggle() } label: {
                    Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.footnote.weight(.bold)).foregroundStyle(.white)
                        .frame(width: 38, height: 38).background(.black.opacity(0.55), in: Circle())
                }
                .padding(.leading, 10).padding(.bottom, 14)
                .accessibilityLabel(muted ? "Turn sound on" : "Turn sound off")
            }
            .overlay(alignment: .bottomLeading) {
                GeometryReader { g in
                    Rectangle().fill(Brand.saffron).frame(width: g.size.width * progress, height: 4)
                        .animation(.linear(duration: 0.25), value: progress)
                }
                .frame(height: 4)
            }
            info
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .groundedShadow()
        .overlay(alignment: .top) { stamps }
        .contentShape(Rectangle())
        .offset(drag)
        .rotationEffect(.degrees(drag.width / 20), anchor: .bottom)
        .gesture(isTop ? dragGesture : nil)
        .onTapGesture { if isTop { muted.toggle() } }
        .allowsHitTesting(isTop)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Save") { onDecide(.yes) }
        .accessibilityAction(named: "Skip") { onDecide(.no) }
        .accessibilityAction(named: "Cook tonight") { onDecide(.up) }
    }

    private var info: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(recipe.name).font(Brand.display(26)).tracking(-0.3).lineLimit(2).minimumScaleFactor(0.8)
                Text("@\(recipe.user)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 12) {
                    Label(recipe.plays.compact, systemImage: "play.fill")
                    Label(recipe.likes.compact, systemImage: "heart.fill")
                    if recipe.seconds > 0 { Label(recipe.seconds.clock, systemImage: "clock") }
                }
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .labelStyle(TightLabel())
            }
            Spacer(minLength: 0)
            Button(action: onOpen) {
                Text("Recipe").font(.subheadline.weight(.heavy))
                    .padding(.horizontal, 16).frame(height: 40)
                    .overlay(Capsule().strokeBorder(Color(.separator), lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    @ViewBuilder private var stamps: some View {
        let p = pending
        ZStack {
            Stamp(text: "SAVE", color: Brand.basil, angle: -14)
                .opacity(p == .yes ? 1 : Double(max(0, drag.width) / 100))
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 20)
            Stamp(text: "SKIP", color: Brand.tomato, angle: 14)
                .opacity(p == .no ? 1 : Double(max(0, -drag.width) / 100))
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 20)
            Stamp(text: "TONIGHT", color: Brand.saffron, angle: 0)
                .opacity(abs(drag.width) < 60 ? Double(max(0, -drag.height) / 120) : 0)
                .padding(.top, 160)
        }
        .padding(.top, 30)
        .allowsHitTesting(false)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { drag = $0.translation }
            .onEnded { value in
                let predicted = value.predictedEndTranslation
                if let v = pending ?? (predicted.width > 260 ? .yes : predicted.width < -260 ? .no : nil) {
                    onDecide(v)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { drag = .zero }
                }
            }
    }
}

private struct Stamp: View {
    let text: String, color: Color, angle: Double
    var body: some View {
        Text(text)
            .font(.system(size: 30, weight: .black))
            .foregroundStyle(color)
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(color, lineWidth: 4))
            .rotationEffect(.degrees(angle))
    }
}

struct TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.icon.imageScale(.small); configuration.title }
    }
}

struct RoundButton: View {
    let symbol: String, color: Color, size: CGFloat, label: String
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .background(color.opacity(0.14), in: Circle())
                .opacity(enabled ? 1 : 0.35)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

private struct EmptyDeck: View {
    let saved: Int
    let restart: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "fork.knife.circle.fill").font(.system(size: 56)).foregroundStyle(Brand.tomato)
            Text("That’s every clip").font(Brand.display(28))
            Text(saved > 0 ? "You saved \(saved). Pick one from your shortlist, or go round again."
                           : "Nothing caught your eye. Try another filter or start over.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("Start over", action: restart)
                .buttonStyle(.borderedProminent).tint(Brand.tomato)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(.separator), style: StrokeStyle(lineWidth: 2, dash: [6])))
    }
}

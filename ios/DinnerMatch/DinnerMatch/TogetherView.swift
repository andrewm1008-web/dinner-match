import SwiftUI

struct TogetherView: View {
    @Environment(Store.self) private var store
    @Environment(Partner.self) private var partner
    @State private var detail: Recipe?
    @State private var confirmLeave = false
    @State private var editingName = false
    @State private var nameDraft = ""
    @State private var codeDraft = ""
    @State private var deciding = false
    @FocusState private var focused: Field?

    private enum Field { case name, code }

    var body: some View {
        NavigationStack {
            List {
                if !partner.configured {
                    notReadySection
                } else if !partner.hasName {
                    nameSection
                } else if !partner.paired {
                    pairSection
                } else {
                    pairedSection
                }
                if let problem = partner.problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Brand.tomato) }
                }
            }
            .navigationTitle("Together")
            .refreshable { await partner.sync(history: store.history, force: true) }
            .toolbar {
                if partner.hasName {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Change my name", systemImage: "pencil") { nameDraft = partner.myName; editingName = true }
                            if partner.paired {
                                Button("End pairing", systemImage: "person.2.slash", role: .destructive) { confirmLeave = true }
                            }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
            }
            .alert("Your name", isPresented: $editingName) {
                TextField("Name", text: $nameDraft)
                Button("Save") { Task { await partner.rename(nameDraft) } }
                Button("Cancel", role: .cancel) {}
            } message: { Text("This is what your partner sees.") }
            .confirmationDialog("End pairing?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("End pairing", role: .destructive) { Task { await partner.leave() } }
            } message: {
                Text("You both keep your own shortlists. Shared matches disappear.")
            }
            .sheet(item: $detail) { RecipeDetail(recipe: $0) }
            .sheet(isPresented: $deciding) { DeciderView(start: .matches) }
            .task { await partner.sync(history: store.history) }
        }
    }

    private var hero: some View {
        VStack(spacing: 10) {
            HStack(spacing: -14) {
                Avatar(letter: partner.hasName ? initial(partner.myName) : "Y", color: Brand.tomato)
                Avatar(letter: "?", color: Brand.basil)
            }
            Text(partner.hasName ? "Hi \(partner.myName)" : "Swipe together").font(Brand.display(30))
            Text("Pair up with your partner or housemate. When you both save the same dinner, it’s a match.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var notReadySection: some View {
        Section {
            VStack(spacing: 16) {
                hero
                Text("Pairing isn’t switched on in this build yet.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(.vertical, 12)
        }
    }

    private var nameSection: some View {
        Section {
            VStack(spacing: 16) {
                hero
                TextField("Your first name", text: $nameDraft)
                    .textContentType(.givenName)
                    .submitLabel(.continue)
                    .focused($focused, equals: .name)
                    .onSubmit(saveName)
                    .padding(.horizontal, 16).frame(height: 50)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                Button(action: saveName) { PillLabel(text: "Continue", symbol: "arrow.right") }
                    .buttonStyle(.plain)
                    .disabled(nameDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                Text("No account needed. Your partner sees this name.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.vertical, 12)
        }
    }

    private func saveName() {
        Task { await partner.rename(nameDraft) }
        focused = nil
    }

    @ViewBuilder private var pairSection: some View {
        Section {
            VStack(spacing: 16) {
                hero
                if partner.working {
                    ProgressView().frame(height: 50)
                } else {
                    Button { Task { await partner.create(history: store.history) } } label: {
                        PillLabel(text: "Get a pairing code", symbol: "person.2.fill")
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 12)
        }
        Section {
            HStack(spacing: 10) {
                TextField("ABC234", text: $codeDraft)
                    .font(.title3.monospaced().weight(.bold))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .code)
                    .submitLabel(.join)
                    .onSubmit(joinCode)
                    .onChange(of: codeDraft) { _, new in
                        let clean = Partner.clean(new)
                        if clean != new { codeDraft = clean }
                    }
                Button("Join", action: joinCode)
                    .font(.headline)
                    .disabled(codeDraft.count != 6 || partner.working)
            }
        } header: {
            Text("Got a code from your partner?")
        }
    }

    private func joinCode() {
        guard codeDraft.count == 6 else { return }
        focused = nil
        Task {
            await partner.join(code: codeDraft, history: store.history)
            if partner.paired { codeDraft = "" }
        }
    }

    @ViewBuilder private var pairedSection: some View {
        let matches = partner.matches(with: store.history).compactMap { store.recipe($0) }
        Section {
            HStack(spacing: 14) {
                HStack(spacing: -12) {
                    Avatar(letter: initial(partner.myName), color: Brand.tomato, size: 44)
                    Avatar(letter: initial(partner.partnerName ?? "?"), color: Brand.basil, size: 44)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(partner.partnerName.map { "You & \($0)" } ?? "Waiting for your partner").font(.headline)
                    Text(partner.hasPartner
                         ? "\(matches.count) match\(matches.count == 1 ? "" : "es") · they’ve swiped \(partner.partnerSwipes.count)"
                         : "They haven’t joined yet. Pull down to check.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        if !partner.hasPartner, let code = partner.code {
            Section {
                VStack(spacing: 12) {
                    Text("Your pairing code").font(.subheadline).foregroundStyle(.secondary)
                    Text(code)
                        .font(.system(size: 44, weight: .black, design: .monospaced))
                        .tracking(6)
                        .textSelection(.enabled)
                    ShareLink(item: "Swipe on dinner with me in Dinner Match. Open the Together tab and enter the code \(code)") {
                        PillLabel(text: "Send the code", symbol: "paperplane.fill")
                    }
                    .buttonStyle(.plain)
                    Text("Your partner enters it in their Together tab.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
        }
        if matches.count > 1 {
            Section {
                DeciderBanner(title: "Pick tonight’s dinner", subtitle: "Choose one of your \(matches.count) matches") { deciding = true }
            }
        }
        Section(matches.isEmpty ? "Matches" : "Matches · \(matches.count)") {
            if matches.isEmpty {
                Text(partner.hasPartner ? "No matches yet. Keep swiping!" : "Matches show up here once your partner starts swiping.")
                    .foregroundStyle(.secondary)
            }
            ForEach(matches) { r in
                Button { detail = r } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "heart.circle.fill").font(.title).foregroundStyle(Brand.basil)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.name).font(.body.weight(.semibold))
                            Text("@\(r.user) · \(r.category)").font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.verdict(for: r.id) == .up || partner.partnerSwipes[r.id] == .up {
                            Image(systemName: "star.fill").foregroundStyle(Brand.saffron)
                                .accessibilityLabel("Someone wants it tonight")
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func initial(_ name: String) -> String { name.first.map { String($0).uppercased() } ?? "?" }
}

struct PillLabel: View {
    let text: String, symbol: String
    var body: some View {
        Label(text, systemImage: symbol)
            .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
            .background(Brand.tomato, in: Capsule()).foregroundStyle(.white)
    }
}

struct Avatar: View {
    let letter: String, color: Color
    var size: CGFloat = 64
    var body: some View {
        Text(letter)
            .font(.system(size: size * 0.42, weight: .black, design: .serif))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: Circle())
            .overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 3))
    }
}

/// Full-screen "It's a match!" moment.
struct MatchOverlay: View {
    let recipe: Recipe
    let partnerName: String
    let open: () -> Void
    let close: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            Brand.basil.opacity(0.96).ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer()
                Image(systemName: "heart.fill")
                    .font(.system(size: 72)).foregroundStyle(.white)
                    .scaleEffect(shown ? 1 : 0.3)
                Text("It’s a match!").font(Brand.display(46)).foregroundStyle(.white)
                Text("You and \(partnerName) both want")
                    .font(.title3).foregroundStyle(.white.opacity(0.9))
                Text(recipe.name).font(Brand.display(28)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).padding(.horizontal, 24)
                Spacer()
                Button(action: open) {
                    Text("See the recipe").font(.headline).frame(maxWidth: .infinity).frame(height: 54)
                        .background(.white, in: Capsule()).foregroundStyle(Brand.basil)
                }
                Button("Keep swiping", action: close)
                    .font(.headline).foregroundStyle(.white).frame(height: 44)
            }
            .padding(.horizontal, 28).padding(.bottom, 20)
        }
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { shown = true } }
        .sensoryFeedback(.success, trigger: shown)
    }
}

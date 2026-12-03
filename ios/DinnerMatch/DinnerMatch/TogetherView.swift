import SwiftUI
import AuthenticationServices

struct TogetherView: View {
    @Environment(Store.self) private var store
    @Environment(Partner.self) private var partner
    @Environment(\.colorScheme) private var scheme
    @State private var detail: Recipe?
    @State private var confirmLeave = false
    @State private var editingName = false
    @State private var nameDraft = ""

    var body: some View {
        NavigationStack {
            List {
                if !partner.signedIn {
                    signInSection
                } else if !partner.paired {
                    inviteSection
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
                if partner.signedIn {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Change my name", systemImage: "pencil") { nameDraft = partner.myName; editingName = true }
                            if partner.paired {
                                Button("End pairing", systemImage: "person.2.slash", role: .destructive) { confirmLeave = true }
                            }
                            Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                                Task { await partner.leave(); partner.signOut() }
                            }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
            }
            .alert("Your name", isPresented: $editingName) {
                TextField("Name", text: $nameDraft)
                Button("Save") { partner.rename(nameDraft) }
                Button("Cancel", role: .cancel) {}
            } message: { Text("This is what your partner sees.") }
            .confirmationDialog("End pairing?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("End pairing", role: .destructive) { Task { await partner.leave() } }
            } message: {
                Text("You both keep your own shortlists. Shared matches disappear.")
            }
            .sheet(item: $detail) { RecipeDetail(recipe: $0) }
            .task { await partner.sync(history: store.history) }
        }
    }

    private var signInSection: some View {
        Section {
            VStack(spacing: 16) {
                HStack(spacing: -14) {
                    Avatar(letter: "Y", color: Brand.tomato)
                    Avatar(letter: "?", color: Brand.basil)
                }
                Text("Swipe together").font(Brand.display(30))
                Text("Pair up with your partner or housemate. When you both save the same dinner, it’s a match.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName]
                } onCompletion: { result in
                    partner.handleSignIn(result)
                }
                .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
                .frame(height: 50)
                Text("Your swipes are shared through iCloud, only with the person you invite.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
    }

    private var inviteSection: some View {
        Section {
            VStack(spacing: 16) {
                HStack(spacing: -14) {
                    Avatar(letter: initial(partner.myName), color: Brand.tomato)
                    Avatar(letter: "+", color: Brand.basil)
                }
                Text("Hi \(partner.myName)").font(Brand.display(30))
                Text("Send your partner an invite. Once they open it in Dinner Match, you’ll see each other’s saves.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                if partner.working {
                    ProgressView().frame(height: 50)
                } else {
                    Button {
                        Task { await partner.invite(history: store.history) }
                    } label: {
                        Label("Create invite link", systemImage: "link")
                            .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                            .background(Brand.tomato, in: Capsule()).foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                Text("Got an invite? Just open the link on this phone.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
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
                         : "They haven’t joined yet.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if partner.role == .owner, let url = partner.shareURL, !partner.hasPartner {
                ShareLink(item: url, subject: Text("Dinner Match"),
                          message: Text("Swipe on dinner with me: open this in Dinner Match")) {
                    Label("Send the invite", systemImage: "paperplane.fill")
                }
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

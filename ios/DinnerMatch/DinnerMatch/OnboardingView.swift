import SwiftUI

struct OnboardingView: View {
    @Environment(Store.self) private var store
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                gestures.tag(1)
                videoCheck.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                if page < 2 { withAnimation { page += 1 } } else { store.onboarded = true }
            } label: {
                Text(page < 2 ? "Next" : "Start swiping")
                    .font(.headline).frame(maxWidth: .infinity).frame(height: 54)
                    .background(.white, in: Capsule()).foregroundStyle(Brand.tomato)
            }
            .padding(.horizontal, 24).padding(.bottom, 16)
        }
        .background(Brand.tomato.ignoresSafeArea())
        .foregroundStyle(.white)
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            WelcomeHero()
            Text("The dinners TikTok can’t stop making. Keep the ones you’d cook.")
                .font(.title3.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24).padding(.top, 28)
            Spacer(minLength: 24); Spacer(minLength: 24)
        }
    }

    private var gestures: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            Text("How it works").font(Brand.display(52)).tracking(-0.5)
                .padding(.bottom, 28)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 20, verticalSpacing: 0) {
                rule
                step("Right", "Save it", "It goes on your shortlist.")
                rule
                step("Left", "Skip it", "Changed your mind? Tap undo.")
                rule
                step("Up", "Cook it tonight", "Opens the full video and recipe.")
                rule
                step("Tap", "Turn the sound on", "Each card plays a 12-second taste.")
            }
            Spacer(); Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func step(_ move: String, _ title: String, _ detail: String) -> some View {
        GridRow {
            Text(move).font(Brand.display(30)).frame(width: 78, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).opacity(0.8)
            }
        }
        .padding(.vertical, 14)
    }

    /// A full-width hairline; outside a GridRow it spans every column.
    private var rule: some View { Rectangle().fill(.white.opacity(0.3)).frame(height: 0.5) }

    private var videoCheck: some View {
        VStack(spacing: 16) {
            Text("Quick video check").font(Brand.display(32)).padding(.top, 24)
            Text("Videos come from TikTok. If TikTok asks about cookies below, answer it here once.")
                .multilineTextAlignment(.center).padding(.horizontal, 32)
            TikTokPlayer(videoID: "7184619853385370926", isActive: page == 2, muted: true, interactive: true)
                .aspectRatio(9 / 16, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, 48)
                .padding(.bottom, 44)
        }
    }
}

/// Edge-to-edge type with a plate floating in front of it: the app's one piece of decorative motion.
private struct WelcomeHero: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lifted = false

    var body: some View {
        VStack(spacing: -14) {
            word("DINNER")
            word("MATCH")
        }
        .padding(.horizontal, 14)
        .overlay {
            Plate()
                .frame(width: 168, height: 168)
                .offset(y: lifted ? -8 : 4)
                .rotationEffect(.degrees(lifted ? -4 : 3))
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { lifted = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dinner Match")
    }

    private func word(_ text: String) -> some View {
        Text(text)
            .font(Brand.display(240)).tracking(-4)
            .lineLimit(1).minimumScaleFactor(0.1)
            .frame(maxWidth: .infinity)
    }
}

private struct Plate: View {
    var body: some View {
        ZStack {
            Circle().fill(.white)
            Circle().strokeBorder(Color.black.opacity(0.06), lineWidth: 1).padding(22)
            Image(systemName: "heart.fill").font(.system(size: 54)).foregroundStyle(Brand.basil)
        }
        .groundedShadow()
    }
}

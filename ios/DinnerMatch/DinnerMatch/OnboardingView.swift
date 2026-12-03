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
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Circle().fill(.white.opacity(0.95)).frame(width: 190, height: 190)
                Circle().fill(.white).frame(width: 150, height: 150).shadow(color: .black.opacity(0.12), radius: 6, y: 4)
                Image(systemName: "heart.fill").font(.system(size: 64)).foregroundStyle(Brand.basil)
            }
            Text("Dinner Match").font(Brand.display(44))
            Text("Swipe through the dinners TikTok can’t stop making, and keep the ones you’d actually cook.")
                .font(.title3).multilineTextAlignment(.center).padding(.horizontal, 32)
            Spacer(); Spacer()
        }
    }

    private var gestures: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()
            Text("How it works").font(Brand.display(36))
            Gesture(symbol: "arrow.right", title: "Swipe right to save", detail: "It goes on your shortlist.")
            Gesture(symbol: "arrow.left", title: "Swipe left to skip", detail: "Changed your mind? Tap undo.")
            Gesture(symbol: "arrow.up", title: "Swipe up for tonight", detail: "Opens the full video and recipe.")
            Gesture(symbol: "speaker.wave.2.fill", title: "Tap the clip for sound", detail: "Each card plays a 12-second taste.")
            Spacer(); Spacer()
        }
        .padding(.horizontal, 32)
    }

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

private struct Gesture: View {
    let symbol: String, title: String, detail: String
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol).font(.title2.weight(.bold)).foregroundStyle(Brand.tomato)
                .frame(width: 52, height: 52).background(.white, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).opacity(0.85)
            }
        }
    }
}

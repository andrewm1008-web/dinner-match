import SwiftUI

struct RecipeDetail: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe

    var body: some View {
        let verdict = store.verdict(for: recipe.id)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    TikTokPlayer(videoID: recipe.id, mode: .full, interactive: true)
                        .aspectRatio(9 / 16, contentMode: .fit)
                        .frame(maxHeight: 560)
                        .frame(maxWidth: .infinity)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(recipe.name).font(Brand.display(44)).tracking(-0.5)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("By \(recipe.creator), @\(recipe.user)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .padding(.top, 8)

                    HStack(alignment: .lastTextBaseline, spacing: 0) {
                        Stat(value: recipe.plays.compact, label: "Plays")
                        Stat(value: recipe.likes.compact, label: "Likes")
                        if recipe.seconds > 0 { Stat(value: recipe.seconds.clock, label: "Video") }
                        Stat(value: recipe.category, label: "Type")
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) { Divider() }
                    .overlay(alignment: .bottom) { Divider() }

                    HStack(spacing: 10) {
                        Button {
                            withAnimation { store.set(recipe.id, verdict == .up ? .yes : .up) }
                        } label: {
                            Label(verdict == .up ? "Tonight" : "Cook tonight", systemImage: verdict == .up ? "star.fill" : "star")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(Brand.saffron)
                        Button {
                            withAnimation { store.set(recipe.id, verdict == .yes || verdict == .up ? .no : .yes) }
                        } label: {
                            Label(verdict == .yes || verdict == .up ? "Saved" : "Save",
                                  systemImage: verdict == .yes || verdict == .up ? "heart.fill" : "heart")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(Brand.basil)
                    }
                    .controlSize(.large)

                    IngredientsCard(recipe: recipe)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("From the caption").font(Brand.display(24))
                        if recipe.caption.isEmpty {
                            Text("The creator didn’t write the recipe in the caption. Open the video on TikTok for their bio link or comments.")
                                .foregroundStyle(.secondary)
                        } else {
                            Text(recipe.caption).textSelection(.enabled).lineSpacing(3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 20)
                    .overlay(alignment: .top) { Divider() }

                    Link(destination: recipe.tiktokURL) {
                        Text("Open on TikTok")
                            .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                            .background(Brand.tomato, in: Capsule()).foregroundStyle(.white)
                    }

                    Text("Video and recipe by @\(recipe.user), shown with TikTok’s embed player.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20).padding(.vertical, 16)
            }
            .background(Color(.systemBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: recipe.tiktokURL, subject: Text(recipe.name), message: Text(recipe.name))
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct Stat: View {
    let value: String, label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Brand.display(22)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

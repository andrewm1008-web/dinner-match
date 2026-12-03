import SwiftUI

struct RecipeDetail: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe

    var body: some View {
        let verdict = store.verdict(for: recipe.id)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TikTokPlayer(videoID: recipe.id, mode: .full, interactive: true)
                        .aspectRatio(9 / 16, contentMode: .fit)
                        .frame(maxHeight: 560)
                        .frame(maxWidth: .infinity)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    if verdict == .up {
                        Label("Tonight’s dinner", systemImage: "star.fill")
                            .font(.footnote.weight(.heavy)).foregroundStyle(.black)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Brand.saffron, in: Capsule())
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(recipe.name).font(Brand.display(30))
                        Text("\(recipe.creator) · @\(recipe.user)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    }

                    HStack(spacing: 10) {
                        Stat(value: recipe.plays.compact, label: "plays")
                        Stat(value: recipe.likes.compact, label: "likes")
                        if recipe.seconds > 0 { Stat(value: recipe.seconds.clock, label: "video") }
                        Stat(value: recipe.category, label: "type")
                    }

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

                    VStack(alignment: .leading, spacing: 8) {
                        Text("From the caption").font(.headline)
                        if recipe.caption.isEmpty {
                            Text("The creator didn’t write the recipe in the caption. Open the video on TikTok for their bio link or comments.")
                                .foregroundStyle(.secondary)
                        } else {
                            Text(recipe.caption).textSelection(.enabled)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                    Link(destination: recipe.tiktokURL) {
                        Label("Open on TikTok", systemImage: "arrow.up.right.square")
                            .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                            .background(Brand.tomato, in: Capsule()).foregroundStyle(.white)
                    }

                    Text("Video and recipe by @\(recipe.user), shown with TikTok’s embed player.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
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
        VStack(spacing: 2) {
            Text(value).font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

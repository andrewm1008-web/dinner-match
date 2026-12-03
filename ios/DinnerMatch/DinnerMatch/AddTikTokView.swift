import SwiftUI

struct AddTikTokView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var name = ""
    @State private var category = "Chicken"
    @State private var error: String?
    @State private var checking = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://www.tiktok.com/@cook/video/…", text: $link)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    PasteButton(payloadType: URL.self) { urls in
                        if let u = urls.first { link = u.absoluteString }
                    }
                } header: { Text("TikTok link") } footer: {
                    Text("In TikTok, tap Share → Copy link, then paste it here.")
                }
                Section("Dish") {
                    TextField("Crispy gnocchi traybake", text: $name)
                    Picker("Type", selection: $category) {
                        ForEach(Store.categoryOrder, id: \.self) { Text($0) }
                    }
                }
                if let error {
                    Section { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Brand.tomato) }
                }
            }
            .navigationTitle("Add a TikTok")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if checking { ProgressView() } else {
                        Button("Add") { Task { await add() } }
                            .disabled(link.isEmpty || name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
    }

    private func add() async {
        error = nil
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let host = url.host?.lowercased(),
              host == "tiktok.com" || host.hasSuffix(".tiktok.com") else {
            error = "That doesn’t look like a TikTok link."
            return
        }
        checking = true
        defer { checking = false }
        do {
            var comps = URLComponents(string: "https://www.tiktok.com/oembed")!
            comps.queryItems = [URLQueryItem(name: "url", value: trimmed)]
            let (data, _) = try await URLSession.shared.data(from: comps.url!)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let id = json?["embed_product_id"] as? String, id.allSatisfy(\.isNumber) else {
                error = "TikTok couldn’t find that video. Check it’s public."
                return
            }
            if store.bundled.contains(where: { $0.id == id }) {
                error = "That clip is already in the deck."
                return
            }
            let user = trimmed.range(of: #"@[\w.]+"#, options: .regularExpression).map { String(trimmed[$0].dropFirst()) }
                ?? (json?["author_unique_id"] as? String) ?? "tiktok"
            store.add(Recipe(id: id, user: user, name: name.trimmingCharacters(in: .whitespaces), category: category,
                             creator: user, caption: "", plays: 0, likes: 0, seconds: 0, mine: true))
            store.category = "All"
            dismiss()
        } catch {
            self.error = "Couldn’t reach TikTok. Check your connection."
        }
    }
}

import SwiftUI
import Observation

/// Where the pairing database lives. Fill these in from your Supabase project:
/// Project Settings → API → Project URL, and the "anon" / publishable key.
enum Backend {
    static let projectURL = ""
    static let anonKey = ""

    static var baseURL: URL? {
        #if DEBUG
        // For testing against a server on this Mac:
        // xcrun simctl spawn booted defaults write com.andrewm1008.DinnerMatch backendURL http://localhost:8787
        if let override = UserDefaults.standard.string(forKey: "backendURL"), !override.isEmpty {
            return URL(string: override)
        }
        #endif
        return projectURL.isEmpty ? nil : URL(string: projectURL)
    }
}

/// Pairs two people with a six-character code so their swipes meet.
/// A recipe both people saved (or picked for tonight) is a match.
@Observable
@MainActor
final class Partner {
    // Saved between launches.
    private(set) var memberID = UUID()
    private(set) var myName = ""
    private(set) var code: String?
    private(set) var partnerName: String?
    private(set) var partnerSwipes: [String: Verdict] = [:]
    /// Some swipes didn't reach the server yet; send everything on the next sync.
    private var dirty = false
    /// The version of the shared shopping list this phone last saw.
    private var listVersion: Int64 = 0
    /// The shopping list changed here and hasn't been saved to the pair yet.
    private var listDirty = false

    /// Hooked up to the Store: read the local shopping list, and replace it.
    @ObservationIgnored var readList: (() -> ShoppingSnapshot)?
    @ObservationIgnored var writeList: ((ShoppingSnapshot) -> Void)?
    @ObservationIgnored private var pushTask: Task<Void, Never>?

    // Live state.
    private(set) var working = false
    var problem: String?
    /// A recipe that just became a match, for the celebration overlay.
    var celebrate: String?

    var configured: Bool { Backend.baseURL != nil }
    var hasName: Bool { !myName.isEmpty }
    var paired: Bool { code != nil }
    var hasPartner: Bool { partnerName != nil }

    private let key = "dinnerMatch.partner.v2"
    private var lastSync = Date.distantPast

    private struct Saved: Codable {
        var memberID: UUID, myName: String, code: String?, partnerName: String?
        var partnerSwipes: [String: Verdict], dirty: Bool
        var listVersion: Int64?, listDirty: Bool?
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let s = try? JSONDecoder().decode(Saved.self, from: data) {
            memberID = s.memberID; myName = s.myName; code = s.code
            partnerName = s.partnerName; partnerSwipes = s.partnerSwipes; dirty = s.dirty
            listVersion = s.listVersion ?? 0; listDirty = s.listDirty ?? false
        } else {
            persist()
        }
    }

    private func persist() {
        let s = Saved(memberID: memberID, myName: myName, code: code, partnerName: partnerName,
                      partnerSwipes: partnerSwipes, dirty: dirty, listVersion: listVersion, listDirty: listDirty)
        if let data = try? JSONEncoder().encode(s) { UserDefaults.standard.set(data, forKey: key) }
    }

    func rename(_ name: String) async {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !n.isEmpty else { return }
        myName = n
        persist()
        if let code { _ = try? await call("dm_join", ["p_code": code, "p_member": memberID.uuidString, "p_name": n, "p_create": false]) }
    }

    // MARK: Pairing

    /// Letters and digits that can't be mixed up (no 0/O, 1/I/L).
    private static let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    static func clean(_ text: String) -> String {
        String(text.uppercased().filter { alphabet.contains($0) }.prefix(6))
    }

    /// Starts a new pair and returns its code to send to the partner.
    func create(history: [Decision]) async {
        working = true; defer { working = false }
        do {
            for _ in 0..<5 {
                let candidate = String((0..<6).map { _ in Self.alphabet.randomElement()! })
                let answer = try await join(candidate, create: true)
                if answer == "taken" { continue }
                guard answer == "ok" else { problem = message(for: answer); return }
                code = candidate; partnerName = nil; partnerSwipes = [:]; problem = nil
                listVersion = 0; listDirty = true
                persist()
                await upload(history)
                await pushList()
                return
            }
            problem = "Couldn’t make a code. Try again."
        } catch {
            problem = describe(error)
        }
    }

    /// Joins the pair someone else started.
    func join(code typed: String, history: [Decision]) async {
        let candidate = Self.clean(typed)
        guard candidate.count == 6 else { problem = "Codes are 6 letters and numbers."; return }
        working = true; defer { working = false }
        do {
            let answer = try await join(candidate, create: false)
            guard answer == "ok" else { problem = message(for: answer); return }
            code = candidate; partnerSwipes = [:]; problem = nil
            // Combine whatever list this phone has with the pair's list.
            listVersion = 0; listDirty = true
            persist()
            await upload(history)
            await sync(history: history, force: true, quiet: true)
        } catch {
            problem = describe(error)
        }
    }

    private func join(_ code: String, create: Bool) async throws -> String {
        let data = try await call("dm_join", ["p_code": code, "p_member": memberID.uuidString,
                                              "p_name": myName, "p_create": create])
        return (try? JSONDecoder().decode(String.self, from: data)) ?? "error"
    }

    private func message(for answer: String) -> String {
        switch answer {
        case "not_found": "No pair with that code. Check it with your partner."
        case "full": "That code already has two people."
        case "bad_code": "Codes are 6 letters and numbers."
        default: "Something went wrong. Try again."
        }
    }

    /// Ends the pairing and deletes your swipes from the server.
    func leave() async {
        if let code {
            working = true; defer { working = false }
            _ = try? await call("dm_leave", ["p_code": code, "p_member": memberID.uuidString])
        }
        code = nil; partnerName = nil; partnerSwipes = [:]; celebrate = nil; dirty = false; problem = nil
        listVersion = 0; listDirty = false
        persist()
    }

    // MARK: Shared shopping list

    private func encode(_ s: ShoppingSnapshot) -> Any {
        (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(s))) ?? [String: Any]()
    }

    private func decode(_ any: Any?) -> ShoppingSnapshot {
        guard let any, let data = try? JSONSerialization.data(withJSONObject: any),
              let s = try? JSONDecoder().decode(ShoppingSnapshot.self, from: data) else { return ShoppingSnapshot() }
        return s
    }

    /// Called on every local change; saves shortly after the last one.
    func listChanged() {
        guard paired else { return }
        listDirty = true
        persist()
        pushTask?.cancel()
        pushTask = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            await pushList()
        }
    }

    /// Saves this phone's list. If the partner saved first, combines the two and tries again.
    private func pushList(attempt: Int = 0) async {
        guard let code, let mine = readList?() else { return }
        do {
            let data = try await call("dm_list_put", ["p_code": code, "p_member": memberID.uuidString,
                                                      "p_data": encode(mine), "p_base": listVersion])
            guard let answer = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? [String: Any] else { return }
            let version = (answer["version"] as? NSNumber)?.int64Value ?? listVersion
            if answer["ok"] as? Bool == true {
                listVersion = version
                listDirty = false
            } else if answer["data"] != nil, attempt < 3 {
                let combined = mine.merged(with: decode(answer["data"]))
                writeList?(combined)
                listVersion = version
                await pushList(attempt: attempt + 1)
            }
            persist()
        } catch {
            // Stays dirty; the next sync tries again.
        }
    }

    /// Picks up the partner's changes to the list.
    private func pullList() async {
        guard let code else { return }
        if listDirty { await pushList(); return }
        guard let data = try? await call("dm_list_get", ["p_code": code, "p_member": memberID.uuidString]),
              let answer = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? [String: Any],
              let version = (answer["version"] as? NSNumber)?.int64Value else { return }
        if version == 0, listVersion == 0 {
            // Nobody has saved a list for this pair yet: share ours if there is one.
            if let mine = readList?(), mine != ShoppingSnapshot() { listDirty = true; await pushList() }
            return
        }
        guard version != listVersion else { return }
        writeList?(decode(answer["data"]))
        listVersion = version
        persist()
    }

    // MARK: Swipes

    private func send(_ swipes: [[String: Any]]) async throws {
        guard let code, !swipes.isEmpty else { return }
        for start in stride(from: 0, to: swipes.count, by: 500) {
            let batch = Array(swipes[start..<min(start + 500, swipes.count)])
            _ = try await call("dm_swipe", ["p_code": code, "p_member": memberID.uuidString, "p_swipes": batch])
        }
    }

    private func upload(_ history: [Decision]) async {
        do {
            try await send(history.map { ["recipe": $0.id, "verdict": $0.verdict.rawValue] })
            dirty = false
        } catch {
            dirty = true
        }
        persist()
    }

    /// Records one swipe (nil means it was undone) and checks for a new match.
    func record(_ recipe: String, _ verdict: Verdict?) async {
        guard paired else { return }
        if let verdict, verdict != .no, let theirs = partnerSwipes[recipe], theirs != .no {
            celebrate = recipe
        }
        do {
            try await send([["recipe": recipe, "verdict": verdict?.rawValue ?? NSNull()]])
        } catch {
            dirty = true
            persist()
        }
    }

    /// Clears every swipe after "Start over".
    func clearMine(_ history: [Decision]) async {
        guard paired else { return }
        do { try await send(history.map { ["recipe": $0.id, "verdict": NSNull()] }) }
        catch { dirty = true; persist() }
    }

    /// Fetches the partner's name and swipes. Celebrates the first new match found.
    func sync(history: [Decision], force: Bool = false, quiet: Bool = false) async {
        guard let code else { return }
        if !force, Date().timeIntervalSince(lastSync) < 8 { return }
        lastSync = Date()
        if dirty { await upload(history) }
        do {
            let data = try await call("dm_state", ["p_code": code, "p_member": memberID.uuidString])
            guard let state = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? [String: Any] else {
                // We're no longer in this pair.
                self.code = nil; partnerName = nil; partnerSwipes = [:]
                problem = "That pairing has ended."
                persist()
                return
            }
            var theirs: [String: Verdict] = [:]
            for (recipe, raw) in state["swipes"] as? [String: String] ?? [:] {
                if let v = Verdict(rawValue: raw) { theirs[recipe] = v }
            }
            let mine = Set(history.filter { $0.verdict != .no }.map(\.id))
            let before = Set(partnerSwipes.filter { $0.value != .no }.keys)
            let after = Set(theirs.filter { $0.value != .no }.keys)
            if !quiet, let fresh = after.subtracting(before).intersection(mine).first {
                celebrate = fresh
            }
            partnerSwipes = theirs
            partnerName = (state["partner"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            problem = nil
            persist()
            await pullList()
        } catch {
            problem = describe(error)
        }
    }

    func matches(with history: [Decision]) -> [String] {
        history.filter { $0.verdict != .no && (partnerSwipes[$0.id].map { $0 != .no } ?? false) }.map(\.id)
    }

    // MARK: Network

    private struct ServerError: LocalizedError {
        let status: Int
        var errorDescription: String? { "The server answered \(status)." }
    }

    private func call(_ function: String, _ body: [String: Any]) async throws -> Data {
        guard let base = Backend.baseURL else { throw URLError(.badURL) }
        var request = URLRequest(url: base.appending(path: "rest/v1/rpc/\(function)"))
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Backend.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(Backend.anonKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ServerError(status: status) }
        return data.isEmpty ? Data("null".utf8) : data
    }

    private func describe(_ error: Error) -> String {
        if let url = error as? URLError {
            switch url.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost, .cannotFindHost:
                return "No connection. Your swipes will sync when you’re back online."
            default: break
            }
        }
        return error.localizedDescription
    }
}

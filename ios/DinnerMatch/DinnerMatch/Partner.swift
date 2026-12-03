import SwiftUI
import Observation
import CloudKit
import AuthenticationServices

/// Pairs two people so their swipes meet.
///
/// Identity comes from Sign in with Apple. Swipes travel through iCloud:
/// whoever invites creates a "Couple" zone in their private CloudKit database
/// and shares it; the partner accepts the link and reads and writes the same
/// zone through their shared database. A recipe both people saved is a match.
@Observable
@MainActor
final class Partner {
    static let containerID = "iCloud.com.andrewm1008.DinnerMatch"
    private static let zoneName = "Couple"
    private static let recordType = "Swipe"

    enum Role: String, Codable { case owner, participant }

    // Saved between launches.
    private(set) var appleUserID: String?
    private(set) var myName = ""
    private(set) var role: Role?
    private(set) var zoneOwner: String?
    private(set) var partnerName: String?
    private(set) var partnerSwipes: [String: Verdict] = [:]

    // Live state.
    private(set) var shareURL: URL?
    private(set) var working = false
    var problem: String?
    /// A recipe that just became a match, for the celebration overlay.
    var celebrate: String?

    var signedIn: Bool { appleUserID != nil }
    var paired: Bool { role != nil }
    var hasPartner: Bool { partnerName != nil || !partnerSwipes.isEmpty }

    private let key = "dinnerMatch.partner.v1"
    private var lastSync = Date.distantPast
    private var container: CKContainer { CKContainer(identifier: Self.containerID) }

    private struct Saved: Codable {
        var appleUserID: String?, myName: String, role: Role?, zoneOwner: String?
        var partnerName: String?, partnerSwipes: [String: Verdict]
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let s = try? JSONDecoder().decode(Saved.self, from: data) {
            appleUserID = s.appleUserID; myName = s.myName; role = s.role; zoneOwner = s.zoneOwner
            partnerName = s.partnerName; partnerSwipes = s.partnerSwipes
        }
    }

    private func persist() {
        let s = Saved(appleUserID: appleUserID, myName: myName, role: role, zoneOwner: zoneOwner,
                      partnerName: partnerName, partnerSwipes: partnerSwipes)
        if let data = try? JSONEncoder().encode(s) { UserDefaults.standard.set(data, forKey: key) }
    }

    // MARK: Sign in with Apple

    func handleSignIn(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential else { return }
            appleUserID = cred.user
            // Apple shares the name only the first time someone signs in.
            if let given = cred.fullName?.givenName, !given.isEmpty { myName = given }
            if myName.isEmpty { myName = "Me" }
            problem = nil
            persist()
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            problem = "Sign in with Apple didn’t finish. \(error.localizedDescription)"
        }
    }

    /// Signs out if the person stopped using Sign in with Apple for this app in Settings.
    func checkCredential() {
        guard let id = appleUserID else { return }
        ASAuthorizationAppleIDProvider().getCredentialState(forUserID: id) { state, _ in
            Task { @MainActor in
                if state == .revoked || state == .notFound { self.signOut() }
            }
        }
    }

    func rename(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        myName = n
        persist()
    }

    func signOut() {
        appleUserID = nil
        myName = ""
        forgetPairing()
    }

    // MARK: Pairing

    private var zoneID: CKRecordZone.ID? {
        guard let zoneOwner else { return nil }
        return CKRecordZone.ID(zoneName: Self.zoneName, ownerName: zoneOwner)
    }

    private var database: CKDatabase {
        role == .participant ? container.sharedCloudDatabase : container.privateCloudDatabase
    }

    /// Creates the shared zone and an invite link to send to a partner.
    func invite(history: [Decision]) async {
        guard signedIn else { return }
        working = true; defer { working = false }
        do {
            let zone = CKRecordZone(zoneName: Self.zoneName)
            let db = container.privateCloudDatabase
            _ = try await db.modifyRecordZones(saving: [zone], deleting: [])
            let share = CKShare(recordZoneID: zone.zoneID)
            share[CKShare.SystemFieldKey.title] = "Dinner Match with \(myName)" as CKRecordValue
            // Anyone holding the link can join, so the invite works from any chat app.
            share.publicPermission = .readWrite
            let result = try await db.modifyRecords(saving: [share], deleting: [])
            if case .success(let saved as CKShare)? = result.saveResults[share.recordID] { shareURL = saved.url }
            else { shareURL = share.url }
            role = .owner
            zoneOwner = CKCurrentUserDefaultName
            problem = nil
            persist()
            await upload(history)
        } catch {
            problem = describe(error)
        }
    }

    /// Called when the partner opens an invite link.
    func accept(_ metadata: CKShare.Metadata, history: [Decision]) async {
        working = true; defer { working = false }
        do {
            _ = try await container.accept(metadata)
            role = .participant
            zoneOwner = metadata.share.recordID.zoneID.ownerName
            if let name = metadata.ownerIdentity.nameComponents?.givenName { partnerName = name }
            problem = nil
            persist()
            await upload(history)
            await sync(history: history, force: true)
        } catch {
            problem = describe(error)
        }
    }

    /// Ends the pairing. The inviter deletes the zone; the partner leaves it.
    func leave() async {
        if let zoneID {
            working = true; defer { working = false }
            _ = try? await database.modifyRecordZones(saving: [], deleting: [zoneID])
        }
        forgetPairing()
    }

    private func forgetPairing() {
        role = nil; zoneOwner = nil; partnerName = nil; partnerSwipes = [:]; shareURL = nil; celebrate = nil
        persist()
    }

    // MARK: Swipes

    private func recordID(for recipe: String) -> CKRecord.ID? {
        guard let zoneID, let me = appleUserID else { return nil }
        let safe = me.replacingOccurrences(of: ".", with: "_")
        return CKRecord.ID(recordName: "\(safe)-\(recipe)", zoneID: zoneID)
    }

    private func makeRecord(_ recipe: String, _ verdict: Verdict) -> CKRecord? {
        guard let id = recordID(for: recipe), let me = appleUserID else { return nil }
        let r = CKRecord(recordType: Self.recordType, recordID: id)
        r["recipe"] = recipe as CKRecordValue
        r["verdict"] = verdict.rawValue as CKRecordValue
        r["user"] = me as CKRecordValue
        r["name"] = myName as CKRecordValue
        return r
    }

    private func upload(_ history: [Decision]) async {
        let records = history.compactMap { makeRecord($0.id, $0.verdict) }
        for start in stride(from: 0, to: records.count, by: 300) {
            let batch = Array(records[start..<min(start + 300, records.count)])
            _ = try? await database.modifyRecords(saving: batch, deleting: [], savePolicy: .allKeys)
        }
    }

    /// Records one swipe (nil means it was undone) and checks for a new match.
    func record(_ recipe: String, _ verdict: Verdict?) async {
        guard paired else { return }
        if let verdict, verdict != .no, let theirs = partnerSwipes[recipe], theirs != .no {
            celebrate = recipe
        }
        do {
            if let verdict, let r = makeRecord(recipe, verdict) {
                _ = try await database.modifyRecords(saving: [r], deleting: [], savePolicy: .allKeys)
            } else if let id = recordID(for: recipe) {
                _ = try await database.modifyRecords(saving: [], deleting: [id])
            }
        } catch {
            problem = describe(error)
        }
    }

    func clearMine(_ history: [Decision]) async {
        let ids = history.compactMap { recordID(for: $0.id) }
        for start in stride(from: 0, to: ids.count, by: 300) {
            _ = try? await database.modifyRecords(saving: [], deleting: Array(ids[start..<min(start + 300, ids.count)]))
        }
    }

    /// Fetches the partner's swipes. Celebrates the first new match found.
    func sync(history: [Decision], force: Bool = false) async {
        guard paired, let zoneID, let me = appleUserID else { return }
        if !force, Date().timeIntervalSince(lastSync) < 8 { return }
        lastSync = Date()
        do {
            var theirs: [String: Verdict] = [:]
            var name: String?
            var token: CKServerChangeToken?
            var more = true
            while more {
                let changes = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
                for (_, result) in changes.modificationResultsByID {
                    guard case .success(let mod) = result else { continue }
                    let r = mod.record
                    guard r.recordType == Self.recordType, let user = r["user"] as? String, user != me,
                          let recipe = r["recipe"] as? String, let raw = r["verdict"] as? String,
                          let v = Verdict(rawValue: raw) else { continue }
                    theirs[recipe] = v
                    if let n = r["name"] as? String, !n.isEmpty { name = n }
                }
                token = changes.changeToken
                more = changes.moreComing
            }
            let mine = Set(history.filter { $0.verdict != .no }.map(\.id))
            let before = Set(partnerSwipes.filter { $0.value != .no }.keys)
            let after = Set(theirs.filter { $0.value != .no }.keys)
            if let fresh = after.subtracting(before).intersection(mine).first, !before.isEmpty || !mine.isEmpty {
                celebrate = fresh
            }
            partnerSwipes = theirs
            if let name { partnerName = name }
            problem = nil
            persist()
        } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone {
            problem = "Your partner ended the pairing."
            forgetPairing()
        } catch {
            problem = describe(error)
        }
    }

    func matches(with history: [Decision]) -> [String] {
        history.filter { $0.verdict != .no && (partnerSwipes[$0.id].map { $0 != .no } ?? false) }.map(\.id)
    }

    private func describe(_ error: Error) -> String {
        if let ck = error as? CKError {
            switch ck.code {
            case .notAuthenticated: return "Sign in to iCloud in Settings to pair up."
            case .networkUnavailable, .networkFailure: return "No connection. Your swipes will sync when you’re back online."
            case .quotaExceeded: return "Your iCloud storage is full."
            case .permissionFailure: return "iCloud isn’t set up for this app yet."
            default: break
            }
        }
        return error.localizedDescription
    }
}

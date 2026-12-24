import Foundation
import Security

/// Native copies of the grant ledger (see client-godot/autoload/grant_ledger.gd).
///
/// The ledger JSON is kept in two places:
///   - the Keychain (generic password, kSecAttrAccessibleAfterFirstUnlock, not
///     synchronizable), which survives deleting and reinstalling the app;
///   - iCloud key-value storage (NSUbiquitousKeyValueStore), which follows the
///     Apple ID to other devices. Without the iCloud entitlement, or with iCloud
///     off, the store simply never syncs and the Keychain copy carries on alone.
///
/// Every operation reads both copies, merges them with the incoming ledger
/// using the same rules as GrantLedger.merge (union of bonus entries; on a
/// conflict the earliest claimed_at wins, then the smaller pack_id), writes the
/// merged result back to whichever copy differs, and reports it to Godot in
/// `.grant_ledger_update`. Nothing is ever overwritten without merging first.
/// Pack ids are validated on the Godot side; here only the shape is checked.
private enum ChalkinGrantLedger {
    static let queue = DispatchQueue(label: "com.omergruia.chalkin.grants")
    static let kvsKey = "chalkin.grant_ledger.v1"
    static let keychainService = "com.omergruia.chalkin.grants"
    static let keychainAccount = "grant_ledger_v1"

    // Only touched on `queue`.
    nonisolated(unsafe) static var exportsDir: String = ""
    nonisolated(unsafe) static var observer: NSObjectProtocol?
    /// An external iCloud change (initial sync, server change, account change)
    /// has arrived since launch.
    nonisolated(unsafe) static var initialSyncSeen: Bool = false
    nonisolated(unsafe) static var retryScheduled: Bool = false
    /// Retries used this launch. Only a Keychain failure schedules one: if
    /// iCloud writes never stick (no entitlement, iCloud off) the next write
    /// or external change tries again anyway.
    nonisolated(unsafe) static var retryCount: Int = 0
    static let retryDelaySec: Double = 30
    static let maxRetriesPerLaunch: Int = 3

    // MARK: - Merge (mirrors GrantLedger.merge)

    static func normEntry(_ raw: Any?) -> [String: Any]? {
        guard let d = raw as? [String: Any],
              let pid = (d["pack_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !pid.isEmpty,
              let num = d["claimed_at"] as? NSNumber,
              CFGetTypeID(num) != CFBooleanGetTypeID() else {
            return nil
        }
        let value = num.doubleValue
        guard value.isFinite, value >= 0, value < 1.0e12 else { return nil }
        return ["pack_id": pid, "claimed_at": Int64(value.rounded(.down))]
    }

    static func normalize(_ raw: Any?) -> [String: Any] {
        var out: [String: Any] = ["v": 1]
        var bonusOut: [String: Any] = [:]
        if let d = raw as? [String: Any] {
            if let gift = normEntry(d["gift"]) {
                out["gift"] = gift
            }
            if let bonus = d["bonus"] as? [String: Any] {
                for (key, value) in bonus {
                    let sku = key.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !sku.isEmpty, let e = normEntry(value) {
                        bonusOut[sku] = e
                    }
                }
            }
        }
        out["bonus"] = bonusOut
        return out
    }

    static func wins(_ a: [String: Any], _ b: [String: Any]) -> Bool {
        let atA = (a["claimed_at"] as? Int64) ?? 0
        let atB = (b["claimed_at"] as? Int64) ?? 0
        if atA != atB {
            return atA < atB
        }
        let pa = (a["pack_id"] as? String) ?? ""
        let pb = (b["pack_id"] as? String) ?? ""
        return Array(pa.utf8).lexicographicallyPrecedes(Array(pb.utf8)) || pa == pb
    }

    static func pick(_ a: [String: Any]?, _ b: [String: Any]?) -> [String: Any]? {
        guard let a = a else { return b }
        guard let b = b else { return a }
        return wins(a, b) ? a : b
    }

    static func merge(_ rawA: Any?, _ rawB: Any?) -> [String: Any] {
        let a = normalize(rawA)
        let b = normalize(rawB)
        var out: [String: Any] = ["v": 1]
        if let gift = pick(a["gift"] as? [String: Any], b["gift"] as? [String: Any]) {
            out["gift"] = gift
        }
        let ba = (a["bonus"] as? [String: Any]) ?? [:]
        let bb = (b["bonus"] as? [String: Any]) ?? [:]
        var bonus: [String: Any] = [:]
        for key in Set(ba.keys).union(bb.keys) {
            if let e = pick(ba[key] as? [String: Any], bb[key] as? [String: Any]) {
                bonus[key] = e
            }
        }
        out["bonus"] = bonus
        return out
    }

    static func canonicalJSON(_ ledger: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(ledger),
              let data = try? JSONSerialization.data(withJSONObject: ledger, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    static func parse(_ text: String?) -> Any? {
        guard let text = text, let data = text.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }

    // MARK: - Keychain

    static func keychainBaseQuery() -> [String: Any] {
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
    }

    enum KeychainRead {
        case found(String)
        case missing
        case failed(OSStatus)
    }

    static func keychainRead() -> KeychainRead {
        var query = keychainBaseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data, let text = String(data: data, encoding: .utf8) else {
                // Unreadable bytes: treat as corrupt (empty) so the merged ledger replaces it.
                return .found("")
            }
            return .found(text)
        case errSecItemNotFound:
            return .missing
        default:
            NSLog("[Chalkin] grant ledger: Keychain read failed (OSStatus %d)", Int(status))
            return .failed(status)
        }
    }

    /// Returns true only if the item was really stored.
    static func keychainWrite(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8) else { return false }
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        var status = SecItemUpdate(keychainBaseQuery() as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound {
            var add = keychainBaseQuery()
            for (k, v) in attrs {
                add[k] = v
            }
            add[kSecAttrSynchronizable as String] = kCFBooleanFalse
            status = SecItemAdd(add as CFDictionary, nil)
        }
        if status != errSecSuccess {
            NSLog("[Chalkin] grant ledger: Keychain write failed (OSStatus %d)", Int(status))
            return false
        }
        return true
    }

    // MARK: - iCloud key-value storage

    static func kvsRead() -> String? {
        return NSUbiquitousKeyValueStore.default.string(forKey: kvsKey)
    }

    /// `synchronize()` only reports whether the value reached the local
    /// store's disk cache; iCloud upload happens later.
    static func kvsWrite(_ json: String) -> Bool {
        let store = NSUbiquitousKeyValueStore.default
        store.set(json, forKey: kvsKey)
        let ok = store.synchronize()
        if !ok {
            NSLog("[Chalkin] grant ledger: iCloud key-value synchronize() returned false")
        }
        return ok
    }

    // MARK: - Reconcile

    static func ensureObserver() {
        if observer != nil {
            return
        }
        let store = NSUbiquitousKeyValueStore.default
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store,
            queue: nil
        ) { _ in
            queue.async {
                initialSyncSeen = true
                reconcile(incoming: nil, reason: "external")
            }
        }
        store.synchronize()
    }

    /// Must run on `queue`.
    static func reconcile(incoming: Any?, reason: String) {
        guard !exportsDir.isEmpty else { return }
        let kcResult = keychainRead()
        var kcText: String? = nil
        var keychainReadable = true
        switch kcResult {
        case .found(let text):
            kcText = text
        case .missing:
            kcText = nil
        case .failed:
            keychainReadable = false
        }
        let kvText = kvsRead()
        let kc = normalize(parse(kcText))
        let kv = normalize(parse(kvText))
        let merged = merge(merge(kc, kv), incoming)
        let mergedJSON = canonicalJSON(merged)
        // Never write the Keychain item when it could not be read: that would
        // overwrite entries we have not merged. Retry later instead.
        var keychainStored = keychainReadable && canonicalJSON(kc) == mergedJSON
        if keychainReadable && !keychainStored {
            keychainStored = keychainWrite(mergedJSON)
        }
        var kvsStored = canonicalJSON(kv) == mergedJSON
        if !kvsStored {
            kvsStored = kvsWrite(mergedJSON)
        }
        if !keychainStored && !retryScheduled && retryCount < maxRetriesPerLaunch {
            retryScheduled = true
            retryCount += 1
            queue.asyncAfter(deadline: .now() + retryDelaySec) {
                retryScheduled = false
                reconcile(incoming: nil, reason: "retry")
            }
        }
        let icloudSignedIn = FileManager.default.ubiquityIdentityToken != nil
        let updatePath = (exportsDir as NSString).appendingPathComponent(".grant_ledger_update")
        let payload: [String: Any] = [
            "ledger": merged,
            "reason": reason,
            "icloud": icloudSignedIn,
            // Signed in to iCloud, but nothing has arrived from it yet on this
            // device: Godot holds the welcome gift offer for a short while.
            "kvs_pending": icloudSignedIn && kvText == nil && !initialSyncSeen,
            "stored": ["keychain": keychainStored, "icloud": kvsStored],
        ]
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        let tmpPath = updatePath + ".tmp"
        do {
            try json.write(toFile: tmpPath, atomically: true, encoding: .utf8)
            if rename(tmpPath, updatePath) != 0 {
                try? FileManager.default.removeItem(atPath: tmpPath)
            }
        } catch {
            try? FileManager.default.removeItem(atPath: tmpPath)
        }
    }

    static func read(exportsDir dir: String) {
        queue.async {
            exportsDir = dir
            ensureObserver()
            reconcile(incoming: nil, reason: "launch")
        }
    }

    static func write(ledgerJSON: String, exportsDir dir: String) {
        queue.async {
            exportsDir = dir
            ensureObserver()
            reconcile(incoming: parse(ledgerJSON), reason: "write")
        }
    }

    static func stop() {
        queue.async {
            if let obs = observer {
                NotificationCenter.default.removeObserver(obs)
                observer = nil
            }
        }
    }
}

@_cdecl("chalkin_grants_read")
public func chalkin_grants_read(_ exportsDirCStr: UnsafePointer<CChar>?) {
    guard let exportsDirCStr = exportsDirCStr else { return }
    ChalkinGrantLedger.read(exportsDir: String(cString: exportsDirCStr))
}

@_cdecl("chalkin_grants_write")
public func chalkin_grants_write(
    _ ledgerJsonCStr: UnsafePointer<CChar>?,
    _ exportsDirCStr: UnsafePointer<CChar>?
) {
    guard let ledgerJsonCStr = ledgerJsonCStr, let exportsDirCStr = exportsDirCStr else { return }
    ChalkinGrantLedger.write(ledgerJSON: String(cString: ledgerJsonCStr), exportsDir: String(cString: exportsDirCStr))
}

@_cdecl("chalkin_grants_stop")
public func chalkin_grants_stop() {
    ChalkinGrantLedger.stop()
}

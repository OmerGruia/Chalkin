import Foundation
import StoreKit

@available(iOS 15.0, *)
private enum ChalkinStoreKitBridge {
    private static let lock = NSLock()
    private static var updatesTask: Task<Void, Never>?
    private static var purchaseInFlight: Bool = false
    private static var restoreInFlight: Bool = false

    static func atomicWrite(path: String, content: String) {
        let tmpPath = path + ".tmp"
        do {
            try content.write(toFile: tmpPath, atomically: true, encoding: .utf8)
            if rename(tmpPath, path) != 0 {
                try? FileManager.default.removeItem(atPath: tmpPath)
            }
        } catch {
            try? FileManager.default.removeItem(atPath: tmpPath)
        }
    }

    static func writeJSON(path: String, object: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object, options: []),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        atomicWrite(path: path, content: json)
    }

    /// Owned SKUs plus, for the launch promotion, each SKU's
    /// `originalPurchaseDate` (whole Unix seconds). Family-shared transactions
    /// still count as owned but get no date: they never earn a bonus pick.
    static func collectCurrentEntitlements() async -> (skus: [String], dates: [String: Int64]) {
        var owned: [String] = []
        var dates: [String: Int64] = [:]
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil {
                if !owned.contains(transaction.productID) {
                    owned.append(transaction.productID)
                }
                if let secs = purchaseDateSeconds(transaction) {
                    dates[transaction.productID] = secs
                }
            }
        }
        return (owned, dates)
    }

    static func purchaseDateSeconds(_ transaction: Transaction) -> Int64? {
        guard transaction.ownershipType == .purchased else { return nil }
        let secs = transaction.originalPurchaseDate.timeIntervalSince1970
        guard secs.isFinite, secs > 0 else { return nil }
        return Int64(secs.rounded(.down))
    }

    static func startListening(exportsDir: String) {
        lock.lock()
        let alreadyRunning = updatesTask != nil
        if !alreadyRunning {
            updatesTask = Task.detached(priority: .background) {
                let updatePath = (exportsDir as NSString).appendingPathComponent(".iap_entitlements_update")
                // Emit initial entitlements on launch so refunded/synced items reconcile.
                // "initial" tells Godot not to celebrate anything in it.
                let initial = await collectCurrentEntitlements()
                writeJSON(path: updatePath, object: ["skus": initial.skus, "purchases": initial.dates, "initial": true])

                for await result in Transaction.updates {
                    if case .verified(let transaction) = result {
                        await transaction.finish()
                        let owned = await collectCurrentEntitlements()
                        if transaction.revocationDate != nil {
                            writeJSON(path: updatePath, object: ["skus": owned.skus, "purchases": owned.dates, "revoked": [transaction.productID]])
                        } else {
                            writeJSON(path: updatePath, object: ["skus": owned.skus, "purchases": owned.dates])
                        }
                    }
                }
            }
        }
        lock.unlock()
    }

    static func fetchProducts(skusJSON: String, exportsDir: String) {
        let readyPath = (exportsDir as NSString).appendingPathComponent(".iap_products_ready")
        Task.detached(priority: .userInitiated) {
            guard let data = skusJSON.data(using: .utf8),
                  let skus = try? JSONSerialization.jsonObject(with: data) as? [String],
                  !skus.isEmpty else {
                writeJSON(path: readyPath, object: ["prices": [:], "error": "Invalid SKU list"])
                return
            }
            do {
                let products = try await Product.products(for: skus)
                var prices: [String: String] = [:]
                for product in products {
                    prices[product.id] = product.displayPrice
                }
                writeJSON(path: readyPath, object: ["prices": prices])
            } catch {
                writeJSON(path: readyPath, object: ["prices": [:], "error": error.localizedDescription])
            }
        }
    }

    private static func setPurchaseInFlight(_ value: Bool) {
        lock.lock()
        purchaseInFlight = value
        lock.unlock()
    }

    static func purchase(sku: String, exportsDir: String) {
        let readyPath = (exportsDir as NSString).appendingPathComponent(".iap_purchase_ready")
        lock.lock()
        if purchaseInFlight {
            lock.unlock()
            // An older purchase is still running (Godot timed out waiting for
            // it). Answer instead of staying silent; its own result follows.
            atomicWrite(path: readyPath, content: "BUSY\n")
            return
        }
        purchaseInFlight = true
        lock.unlock()
        Task.detached(priority: .userInitiated) {
            defer {
                setPurchaseInFlight(false)
            }
            let trimmed = sku.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                atomicWrite(path: readyPath, content: "ERR\nMissing product identifier.\n")
                return
            }
            do {
                let products = try await Product.products(for: [trimmed])
                guard let product = products.first else {
                    atomicWrite(path: readyPath, content: "ERR\nProduct not available in the App Store.\n")
                    return
                }
                let result = try await product.purchase()
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let transaction):
                        await transaction.finish()
                        let date = purchaseDateSeconds(transaction).map { String($0) } ?? ""
                        atomicWrite(path: readyPath, content: "OK\n\(transaction.productID)\n\(date)\n")
                    case .unverified(_, let error):
                        atomicWrite(path: readyPath, content: "ERR\nVerification failed: \(error.localizedDescription)\n")
                    }
                case .userCancelled:
                    atomicWrite(path: readyPath, content: "CANCEL\n")
                case .pending:
                    atomicWrite(path: readyPath, content: "PENDING\n")
                @unknown default:
                    atomicWrite(path: readyPath, content: "ERR\nUnknown purchase state.\n")
                }
            } catch {
                atomicWrite(path: readyPath, content: "ERR\n\(error.localizedDescription)\n")
            }
        }
    }

    private static func setRestoreInFlight(_ value: Bool) {
        lock.lock()
        restoreInFlight = value
        lock.unlock()
    }

    static func restore(exportsDir: String) {
        let readyPath = (exportsDir as NSString).appendingPathComponent(".iap_restore_ready")
        lock.lock()
        if restoreInFlight {
            lock.unlock()
            return
        }
        restoreInFlight = true
        lock.unlock()
        Task.detached(priority: .userInitiated) {
            defer {
                setRestoreInFlight(false)
            }
            // Check already-verified local entitlements first to avoid unnecessary Apple ID password prompts.
            let localOwned = await collectCurrentEntitlements()
            if !localOwned.skus.isEmpty {
                writeJSON(path: readyPath, object: ["status": "ok", "skus": localOwned.skus, "purchases": localOwned.dates])
                return
            }
            do {
                try await AppStore.sync()
                let owned = await collectCurrentEntitlements()
                writeJSON(path: readyPath, object: ["status": "ok", "skus": owned.skus, "purchases": owned.dates])
            } catch StoreKitError.userCancelled {
                writeJSON(path: readyPath, object: ["status": "cancel", "error": "", "skus": []])
            } catch {
                writeJSON(path: readyPath, object: ["status": "error", "error": error.localizedDescription, "skus": []])
            }
        }
    }
}

@_cdecl("chalkin_sk_start")
public func chalkin_sk_start(_ exportsDirCStr: UnsafePointer<CChar>?) {
    guard let exportsDirCStr = exportsDirCStr else { return }
    let exportsDir = String(cString: exportsDirCStr)
    if #available(iOS 15.0, *) {
        ChalkinStoreKitBridge.startListening(exportsDir: exportsDir)
    }
}

@_cdecl("chalkin_sk_fetch_products")
public func chalkin_sk_fetch_products(
    _ skusJsonCStr: UnsafePointer<CChar>?,
    _ exportsDirCStr: UnsafePointer<CChar>?
) {
    guard let skusJsonCStr = skusJsonCStr, let exportsDirCStr = exportsDirCStr else { return }
    let skusJSON = String(cString: skusJsonCStr)
    let exportsDir = String(cString: exportsDirCStr)
    if #available(iOS 15.0, *) {
        ChalkinStoreKitBridge.fetchProducts(skusJSON: skusJSON, exportsDir: exportsDir)
    }
}

@_cdecl("chalkin_sk_purchase")
public func chalkin_sk_purchase(
    _ skuCStr: UnsafePointer<CChar>?,
    _ exportsDirCStr: UnsafePointer<CChar>?
) {
    guard let skuCStr = skuCStr, let exportsDirCStr = exportsDirCStr else { return }
    let sku = String(cString: skuCStr)
    let exportsDir = String(cString: exportsDirCStr)
    if #available(iOS 15.0, *) {
        ChalkinStoreKitBridge.purchase(sku: sku, exportsDir: exportsDir)
    }
}

@_cdecl("chalkin_sk_restore")
public func chalkin_sk_restore(_ exportsDirCStr: UnsafePointer<CChar>?) {
    guard let exportsDirCStr = exportsDirCStr else { return }
    let exportsDir = String(cString: exportsDirCStr)
    if #available(iOS 15.0, *) {
        ChalkinStoreKitBridge.restore(exportsDir: exportsDir)
    }
}

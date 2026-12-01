import Foundation
import StoreKit

enum PlusStore {
    enum Plan: String, CaseIterable {
        case monthly = "com.changliwen.nastart.plus.monthly"
        case yearly = "com.changliwen.nastart.plus.yearly"
    }

    struct Entitlement {
        let status: PlusStatus
        var nextCheck: Date? = nil
    }

    enum Purchase {
        case purchased(Transaction)
        case pending
        case cancelled
    }

    enum ValidationError: Error {
        case unverified
    }

    static func products() async throws -> [Plan: Product] {
        let products = try await Product.products(for: Plan.allCases.map(\.rawValue))
        var plans: [Plan: Product] = [:]
        for product in products where product.type == .autoRenewable {
            if let plan = Plan(rawValue: product.id) {
                plans[plan] = product
            }
        }
        return plans
    }

    @MainActor
    static func purchase(_ product: Product) async throws -> Purchase {
        switch try await product.purchase() {
        case .success(let result):
            guard let transaction = verifiedTransaction(result) else {
                throw ValidationError.unverified
            }
            return .purchased(transaction)
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            throw StoreKitError.unknown
        }
    }

    static func restore() async throws {
        try await AppStore.sync()
    }

    static var transactionUpdates: Transaction.Transactions { Transaction.updates }

    static func isPlusTransaction(_ transaction: Transaction) -> Bool {
        transaction.productType == .autoRenewable && Plan(rawValue: transaction.productID) != nil
    }

    static func verifiedTransaction(_ result: VerificationResult<Transaction>) -> Transaction? {
        guard case .verified(let transaction) = result, isPlusTransaction(transaction) else { return nil }
        return transaction
    }

    static func entitlement() async -> Entitlement {
        var sawUnverified = false
        var sawInactive = false
        var activeUntil: Date?
        for await result in Transaction.currentEntitlements where isPlusTransaction(result.unsafePayloadValue) {
            guard let transaction = verifiedTransaction(result) else {
                sawUnverified = true
                continue
            }
            guard transaction.revocationDate == nil, !transaction.isUpgraded,
                  let expiration = await accessExpiration(for: transaction) else {
                sawInactive = true
                continue
            }
            activeUntil = min(activeUntil ?? expiration, expiration)
        }

        if let activeUntil {
            return Entitlement(status: .active, nextCheck: activeUntil)
        }
        if sawUnverified { return Entitlement(status: .unavailable) }
        if sawInactive { return Entitlement(status: .expired) }

        // History is only used to distinguish an inactive subscription from no subscription history.
        for plan in Plan.allCases {
            guard let result = await Transaction.latest(for: plan.rawValue) else { continue }
            if verifiedTransaction(result) != nil { return Entitlement(status: .expired) }
            sawUnverified = true
        }
        return Entitlement(status: sawUnverified ? .unavailable : .free)
    }

    private static func accessExpiration(for transaction: Transaction) async -> Date? {
        if let expiration = transaction.expirationDate, expiration > Date() {
            return expiration
        }
        // A verified billing grace deadline can extend access beyond the paid period.
        let status = await transaction.subscriptionStatus
        guard status?.state == .inGracePeriod,
              case .verified(let renewal) = status?.renewalInfo,
              let expiration = renewal.gracePeriodExpirationDate, expiration > Date() else { return nil }
        return expiration
    }
}

import Core
import Foundation

struct AccountDTO: Decodable, Sendable {
    let id: String
    let name: String
    let number: String
    let balance: String
    let currency: String
}

struct AccountListDTO: Decodable, Sendable {
    let items: [AccountDTO]
}

struct TransactionDTO: Decodable, Sendable {
    let id: String
    let type: String
    let amount: String
    let currency: String
    let description: String
    let occurredAt: String
}

struct TransactionPageDTO: Decodable, Sendable {
    let items: [TransactionDTO]
    let nextCursor: String?
}

/// Reads `/accounts` and `/accounts/:id/transactions`, and reports failures as `AppError`.
///
/// Money arrives as decimal strings and becomes `Decimal`, never `Double`. A value that does not
/// parse (amount, type or date) makes the whole answer a decoding failure rather than a guess.
public struct RemoteAccountsRepository: AccountsRepository {
    private let api: AuthorizedAPIClient

    public init(api: AuthorizedAPIClient) {
        self.api = api
    }

    public func accounts() async throws -> [Account] {
        try await call {
            let list: [Account]? = try await api.send(Request<AccountListDTO>.get("accounts")) { dto in
                Self.all(dto.items.map(Self.account))
            }
            return list
        }
    }

    public func transactions(accountID: String, query: TransactionQuery, cursor: String?) async throws -> Page<
        Transaction
    > {
        let request = Request<TransactionPageDTO>.get("accounts/\(accountID)/transactions").query([
            "cursor": cursor,
            "type": query.kind?.rawValue,
            "from": query.dates.map { Self.isoFormat.format($0.lowerBound) },
            "to": query.dates.map { Self.isoFormat.format($0.upperBound) },
        ])
        return try await call {
            let page: Page<Transaction>? = try await api.send(request) { dto in
                Self.all(dto.items.map(Self.transaction)).map { Page(items: $0, nextCursor: dto.nextCursor) }
            }
            return page
        }
    }

    /// Runs a request, turning `nil` (a value that did not parse) and every failure into `AppError`.
    private func call<Value: Sendable>(_ request: () async throws -> Value?) async throws -> Value {
        do {
            guard let value = try await request() else { throw AppError.unexpected }
            return value
        } catch let error as NetworkError {
            throw AppError(error)
        }
    }

    private static let isoFormat = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// The contract's money format only ("1250.40", "-3"). `Decimal(string:)` alone would read
    /// "12,50" as 12, silently.
    static func strictDecimal(_ text: String) -> Decimal? {
        guard text.wholeMatch(of: /-?[0-9]+(\.[0-9]+)?/) != nil else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func all<T>(_ values: [T?]) -> [T]? {
        let present = values.compactMap(\.self)
        return present.count == values.count ? present : nil
    }

    private static func account(_ dto: AccountDTO) -> Account? {
        guard let balance = strictDecimal(dto.balance) else { return nil }
        return Account(id: dto.id, name: dto.name, number: dto.number, balance: balance, currency: dto.currency)
    }

    private static func transaction(_ dto: TransactionDTO) -> Transaction? {
        guard let kind = Transaction.Kind(rawValue: dto.type),
            let amount = strictDecimal(dto.amount),
            let date = try? isoFormat.parse(dto.occurredAt)
        else { return nil }
        return Transaction(
            id: dto.id, kind: kind, amount: amount, currency: dto.currency,
            description: dto.description, occurredAt: date
        )
    }
}

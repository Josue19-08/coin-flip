import Core

struct UsdRateDTO: Decodable, Sendable {
    let buy: String
    let sell: String
    let changePercent: String
}

/// `GET /rates/usd`, public: no token is sent.
public struct RemoteExchangeRateProvider: ExchangeRateProviding {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func usdRate() async throws -> ExchangeRate {
        let rate: ExchangeRate?
        do {
            rate = try await client.send(Request<UsdRateDTO>.get("rates/usd"), map: Self.rate)
        } catch let error as NetworkError {
            throw AppError(error)
        }
        guard let rate else { throw AppError(NetworkError.decoding) }
        return rate
    }

    private static func rate(_ dto: UsdRateDTO) -> ExchangeRate? {
        let strict = RemoteAccountsRepository.strictDecimal
        guard let buy = strict(dto.buy), let sell = strict(dto.sell), let change = strict(dto.changePercent)
        else { return nil }
        return ExchangeRate(buy: buy, sell: sell, changePercent: change)
    }
}

import Core

struct CardDTO: Decodable, Sendable {
    let id: String
    let accountId: String
    let last4: String
    let blocked: Bool
}

struct CardListDTO: Decodable, Sendable {
    let items: [CardDTO]
}

/// `GET /cards`, `POST /cards/:id/block` and `/unblock`, reporting failures as `AppError`.
public struct RemoteCardsRepository: CardsRepository {
    private let api: AuthorizedAPIClient

    public init(api: AuthorizedAPIClient) {
        self.api = api
    }

    public func cards() async throws -> [Card] {
        do {
            return try await api.send(Request<CardListDTO>.get("cards")) { $0.items.map(Self.card) }
        } catch let error as NetworkError {
            throw AppError(error)
        }
    }

    public func setBlocked(_ blocked: Bool, cardID: String) async throws -> Card {
        let request = try Request<CardDTO>.post(
            "cards/\(cardID)/\(blocked ? "block" : "unblock")", body: [String: String]())
        do {
            return try await api.send(request, map: Self.card)
        } catch let error as NetworkError {
            throw AppError(error)
        }
    }

    private static func card(_ dto: CardDTO) -> Card {
        Card(id: dto.id, accountID: dto.accountId, last4: dto.last4, blocked: dto.blocked)
    }
}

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

private struct PublicBlockDTO: Encodable {
    let username: String
    let last4: String
}

struct PublicBlockAnswerDTO: Decodable, Sendable {
    let status: String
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

/// `POST /cards/block` without a token (RF-14).
public struct RemotePublicCardBlocker: PublicCardBlocking {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func blockCard(username: String, last4: String) async throws {
        let request = try Request<PublicBlockAnswerDTO>.post(
            "cards/block", body: PublicBlockDTO(username: username, last4: last4)
        )
        do {
            _ = try await client.send(request) { $0.status }
        } catch NetworkError.api(status: 429, _) {
            throw PublicBlockError.tooManyAttempts
        } catch let error as NetworkError {
            throw PublicBlockError.failed(AppError(error))
        }
    }
}

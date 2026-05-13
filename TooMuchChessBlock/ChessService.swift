import Foundation

// MARK: - HTTPClient

protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

private struct LiveHTTPClient: HTTPClient {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await URLSession.shared.data(for: request, delegate: nil)
    }
}

// MARK: - Models

struct ArchivesResponse: Decodable {
    let archives: [String]
}

struct GamesResponse: Decodable {
    let games: [ChessGame]
}

struct ChessGame: Decodable, Identifiable {
    struct Player: Decodable {
        let username: String
        let result: String
        let rating: Int
    }

    let url: String
    let endTime: Int
    let white: Player
    let black: Player
    let timeClass: String

    var id: String { url }

    var isPlayedToday: Bool {
        let date = Date(timeIntervalSince1970: TimeInterval(endTime))
        return Calendar.current.isDateInToday(date)
    }

    private func myPlayer(username: String) -> Player {
        white.username.lowercased() == username.lowercased() ? white : black
    }

    func opponent(username: String) -> Player {
        white.username.lowercased() == username.lowercased() ? black : white
    }

    func resultLabel(for username: String) -> String {
        switch myPlayer(username: username).result {
        case "win": return "✅"
        case "drawn", "repetition", "stalemate", "insufficient", "50move", "timevsinsufficient", "agreed": return "🤝"
        default: return "❌"
        }
    }

    func menuLabel(for username: String) -> String {
        let opp = opponent(username: username)
        return "\(resultLabel(for: username))  \(opp.username) (\(opp.rating))  \(timeClass.capitalized)"
    }
}

// MARK: - Service

@MainActor
@Observable
class ChessService {
    var games: [ChessGame] = []
    var todayCount: Int = 0
    var isLoading = false
    var error: String?

    private let client: any HTTPClient

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    init(client: any HTTPClient = LiveHTTPClient()) {
        self.client = client
    }

    func fetch(username: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            let archivesURL = URL(string: "https://api.chess.com/pub/player/\(username)/games/archives")!
            var request = URLRequest(url: archivesURL)
            request.setValue("TooMuchChessBlock/1.0", forHTTPHeaderField: "User-Agent")

            let (archivesData, _) = try await client.data(for: request)
            let archives = try Self.decoder.decode(ArchivesResponse.self, from: archivesData)

            guard let lastArchiveURL = archives.archives.last.flatMap(URL.init) else {
                error = "No archives found"
                return
            }

            var gamesRequest = URLRequest(url: lastArchiveURL)
            gamesRequest.setValue("TooMuchChessBlock/1.0", forHTTPHeaderField: "User-Agent")

            let (gamesData, _) = try await client.data(for: gamesRequest)
            let response = try Self.decoder.decode(GamesResponse.self, from: gamesData)

            todayCount = response.games.filter(\.isPlayedToday).count
            games = Array(response.games.suffix(10).reversed())
        } catch {
            self.error = error.localizedDescription
        }
    }
}

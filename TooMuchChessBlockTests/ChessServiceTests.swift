import XCTest
@testable import TooMuchChessBlock

// MARK: - Mock

final class MockHTTPClient: HTTPClient, @unchecked Sendable {
    var stubbedResponses: [String: Result<Data, Error>] = [:]
    private(set) var requestedURLs: [String] = []

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let urlString = request.url!.absoluteString
        requestedURLs.append(urlString)
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        switch stubbedResponses[urlString] ?? .failure(URLError(.badURL)) {
        case .success(let data): return (data, response)
        case .failure(let error): throw error
        }
    }
}

// MARK: - Fixtures

private let testUsername = "testuser"
private let archivesURL = "https://api.chess.com/pub/player/testuser/games/archives"
private let archiveURL  = "https://api.chess.com/pub/player/testuser/games/2026/05"

private func archivesData(_ urls: [String]) -> Data {
    let list = urls.map { "\"\($0)\"" }.joined(separator: ",")
    return Data(#"{"archives":[\#(list)]}"#.utf8)
}

private func gameJSON(
    url: String = "https://www.chess.com/game/live/1",
    endTime: Int = Int(Date().timeIntervalSince1970),
    timeClass: String = "rapid"
) -> String {
    """
    {
        "url": "\(url)",
        "end_time": \(endTime),
        "white": {"username": "alice", "result": "win", "rating": 1200},
        "black": {"username": "bob", "result": "resigned", "rating": 1150},
        "time_class": "\(timeClass)"
    }
    """
}

private func gamesData(_ games: [String]) -> Data {
    Data(#"{"games":[\#(games.joined(separator: ","))]}"#.utf8)
}

// MARK: - Tests

@MainActor
final class ChessServiceTests: XCTestCase {

    private func makeService(responses: [String: Result<Data, Error>] = [:]) -> (ChessService, MockHTTPClient) {
        let client = MockHTTPClient()
        client.stubbedResponses = responses
        return (ChessService(client: client), client)
    }

    private func successResponses(games: [String] = [gameJSON()]) -> [String: Result<Data, Error>] {
        [
            archivesURL: .success(archivesData([archiveURL])),
            archiveURL:  .success(gamesData(games))
        ]
    }

    // MARK: Happy path

    func testFetchPopulatesGames() async {
        let (service, _) = makeService(responses: successResponses())
        await service.fetch(username: testUsername)
        XCTAssertEqual(service.games.count, 1)
        XCTAssertNil(service.error)
    }

    func testFetchUsesLastArchive() async {
        let oldArchive = "https://api.chess.com/pub/player/testuser/games/2026/04"
        let (service, client) = makeService(responses: [
            archivesURL: .success(archivesData([oldArchive, archiveURL])),
            archiveURL:  .success(gamesData([gameJSON()]))
        ])
        await service.fetch(username: testUsername)
        XCTAssertFalse(client.requestedURLs.contains(oldArchive))
        XCTAssertTrue(client.requestedURLs.contains(archiveURL))
    }

    func testFetchLimitsToTenGames() async {
        let games = (1...15).map { gameJSON(url: "https://www.chess.com/game/live/\($0)") }
        let (service, _) = makeService(responses: successResponses(games: games))
        await service.fetch(username: testUsername)
        XCTAssertEqual(service.games.count, 10)
    }

    func testFetchReturnsGamesInReverseOrder() async {
        let games = (1...3).map { gameJSON(url: "https://www.chess.com/game/live/\($0)", endTime: $0 * 1000) }
        let (service, _) = makeService(responses: successResponses(games: games))
        await service.fetch(username: testUsername)
        XCTAssertEqual(service.games.first?.url, "https://www.chess.com/game/live/3")
        XCTAssertEqual(service.games.last?.url,  "https://www.chess.com/game/live/1")
    }

    func testFetchCountsTodayGames() async {
        let todayTime     = Int(Date().timeIntervalSince1970)
        let yesterdayTime = Int(Date().addingTimeInterval(-86400).timeIntervalSince1970)
        let games = [
            gameJSON(url: "https://www.chess.com/game/live/1", endTime: todayTime),
            gameJSON(url: "https://www.chess.com/game/live/2", endTime: todayTime),
            gameJSON(url: "https://www.chess.com/game/live/3", endTime: yesterdayTime)
        ]
        let (service, _) = makeService(responses: successResponses(games: games))
        await service.fetch(username: testUsername)
        XCTAssertEqual(service.todayCount, 2)
    }

    // MARK: Error handling

    func testFetchEmptyArchivesSetsError() async {
        let (service, _) = makeService(responses: [archivesURL: .success(archivesData([]))])
        await service.fetch(username: testUsername)
        XCTAssertNotNil(service.error)
        XCTAssertTrue(service.games.isEmpty)
    }

    func testFetchNetworkErrorOnArchivesSetsError() async {
        let (service, _) = makeService(responses: [archivesURL: .failure(URLError(.notConnectedToInternet))])
        await service.fetch(username: testUsername)
        XCTAssertNotNil(service.error)
    }

    func testFetchNetworkErrorOnGamesSetsError() async {
        let (service, _) = makeService(responses: [
            archivesURL: .success(archivesData([archiveURL])),
            archiveURL:  .failure(URLError(.notConnectedToInternet))
        ])
        await service.fetch(username: testUsername)
        XCTAssertNotNil(service.error)
    }

    func testFetchClearsErrorOnSuccessfulRetry() async {
        let client = MockHTTPClient()
        client.stubbedResponses = [archivesURL: .failure(URLError(.notConnectedToInternet))]
        let service = ChessService(client: client)

        await service.fetch(username: testUsername)
        XCTAssertNotNil(service.error)

        client.stubbedResponses = successResponses()
        await service.fetch(username: testUsername)
        XCTAssertNil(service.error)
        XCTAssertFalse(service.games.isEmpty)
    }

    // MARK: Loading state

    func testIsLoadingFalseAfterSuccess() async {
        let (service, _) = makeService(responses: successResponses())
        await service.fetch(username: testUsername)
        XCTAssertFalse(service.isLoading)
    }

    func testIsLoadingFalseAfterError() async {
        let (service, _) = makeService(responses: [archivesURL: .failure(URLError(.notConnectedToInternet))])
        await service.fetch(username: testUsername)
        XCTAssertFalse(service.isLoading)
    }
}

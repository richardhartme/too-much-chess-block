import XCTest
@testable import TooMuchChessBlock

@MainActor
final class ChessGameTests: XCTestCase {

    private func makeGame(
        url: String = "https://www.chess.com/game/live/123",
        endTime: Int = Int(Date().timeIntervalSince1970),
        whiteUsername: String = "player1",
        whiteResult: String = "win",
        whiteRating: Int = 1200,
        blackUsername: String = "player2",
        blackResult: String = "resigned",
        blackRating: Int = 1150,
        timeClass: String = "rapid"
    ) -> ChessGame {
        ChessGame(
            url: url,
            endTime: endTime,
            white: .init(username: whiteUsername, result: whiteResult, rating: whiteRating),
            black: .init(username: blackUsername, result: blackResult, rating: blackRating),
            timeClass: timeClass
        )
    }

    // MARK: - resultLabel

    func testWinAsWhite() {
        let game = makeGame(whiteUsername: "alice", whiteResult: "win")
        XCTAssertEqual(game.resultLabel(for: "alice"), "✅")
    }

    func testLossAsWhite() {
        let game = makeGame(whiteUsername: "alice", whiteResult: "checkmated")
        XCTAssertEqual(game.resultLabel(for: "alice"), "❌")
    }

    func testWinAsBlack() {
        let game = makeGame(blackUsername: "bob", blackResult: "win")
        XCTAssertEqual(game.resultLabel(for: "bob"), "✅")
    }

    func testLossAsBlack() {
        let game = makeGame(blackUsername: "bob", blackResult: "timeout")
        XCTAssertEqual(game.resultLabel(for: "bob"), "❌")
    }

    func testAllDrawVariants() {
        let drawResults = ["drawn", "repetition", "stalemate", "insufficient", "50move", "timevsinsufficient", "agreed"]
        for result in drawResults {
            let game = makeGame(whiteUsername: "alice", whiteResult: result)
            XCTAssertEqual(game.resultLabel(for: "alice"), "🤝", "Expected draw for result '\(result)'")
        }
    }

    func testResultLabelCaseInsensitive() {
        let game = makeGame(whiteUsername: "Alice", whiteResult: "win")
        XCTAssertEqual(game.resultLabel(for: "alice"), "✅")
        XCTAssertEqual(game.resultLabel(for: "ALICE"), "✅")
    }

    // MARK: - opponent

    func testOpponentWhenPlayingAsWhite() {
        let game = makeGame(whiteUsername: "alice", blackUsername: "bob", blackRating: 1500)
        let opp = game.opponent(username: "alice")
        XCTAssertEqual(opp.username, "bob")
        XCTAssertEqual(opp.rating, 1500)
    }

    func testOpponentWhenPlayingAsBlack() {
        let game = makeGame(whiteUsername: "alice", whiteRating: 1400, blackUsername: "bob")
        let opp = game.opponent(username: "bob")
        XCTAssertEqual(opp.username, "alice")
        XCTAssertEqual(opp.rating, 1400)
    }

    func testOpponentCaseInsensitive() {
        let game = makeGame(whiteUsername: "Alice", blackUsername: "Bob")
        XCTAssertEqual(game.opponent(username: "alice").username, "Bob")
    }

    // MARK: - menuLabel

    func testMenuLabelFormat() {
        let game = makeGame(
            whiteUsername: "alice", whiteResult: "win",
            blackUsername: "bob", blackRating: 1500,
            timeClass: "rapid"
        )
        XCTAssertEqual(game.menuLabel(for: "alice"), "✅  bob (1500)  Rapid")
    }

    func testMenuLabelTimeClassCapitalized() {
        let game = makeGame(timeClass: "bullet")
        XCTAssertEqual(game.menuLabel(for: "player1"), "✅  player2 (1150)  Bullet")
    }

    // MARK: - isPlayedToday

    func testIsPlayedTodayNow() {
        let game = makeGame(endTime: Int(Date().timeIntervalSince1970))
        XCTAssertTrue(game.isPlayedToday)
    }

    func testIsNotPlayedTodayYesterday() {
        let yesterday = Date().addingTimeInterval(-86400)
        let game = makeGame(endTime: Int(yesterday.timeIntervalSince1970))
        XCTAssertFalse(game.isPlayedToday)
    }

    func testIsNotPlayedTodayEpoch() {
        let game = makeGame(endTime: 0)
        XCTAssertFalse(game.isPlayedToday)
    }
}

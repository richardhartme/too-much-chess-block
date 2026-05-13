//
//  ContentView.swift
//  TooMuchChessBlock
//
//  Created by Richard Hart on 13/05/2026.
//

import SwiftUI
import AppKit

struct ContentView: View {
    @AppStorage("chessUsername") private var chessUsername: String = ""
    @State private var service = ChessService()
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if !chessUsername.isEmpty {
            Button("\(service.todayCount) games played today by \(chessUsername)") {}
                .disabled(true)
                .frame(minWidth: 260)
            Divider()
        }
        if chessUsername.isEmpty {
            Button("Set username in Settings (⌘,)") {}
                .disabled(true)
        } else if service.isLoading {
            Button("Loading…") {}
                .disabled(true)
                .frame(minWidth: 260)
        } else if let error = service.error {
            Button("Error: \(error)") {}
                .disabled(true)
                .frame(minWidth: 260)
        } else {
            ForEach(service.games) { game in
                Button {
                    if let url = URL(string: game.url) {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Text(game.menuLabel(for: chessUsername))
                        .foregroundStyle(resultColor(for: game))
                }
            }
        }
        Divider()
        Button("Settings…") {
            openSettings()
            NSApp.activate()
        }
        Button("Quit TooMuchChessBlock") {
            NSApp.terminate(nil)
        }
        .frame(minWidth: 260)
        .task {
            guard !chessUsername.isEmpty else { return }
            await service.fetch(username: chessUsername)
        }
    }

    private func resultColor(for game: ChessGame) -> Color {
        switch game.resultLabel(for: chessUsername) {
        case "✅": return .green
        case "❌": return .red
        default:   return .primary
        }
    }
}

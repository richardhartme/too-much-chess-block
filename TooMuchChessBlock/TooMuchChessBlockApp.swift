//
//  TooMuchChessBlockApp.swift
//  TooMuchChessBlock
//
//  Created by Richard Hart on 13/05/2026.
//

import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

@main
struct TooMuchChessBlockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @AppStorage("chessUsername") private var chessUsername: String = ""

    var body: some Scene {
        MenuBarExtra {
            ContentView()
        } label: {
            Image(nsImage: {
                let image = NSImage(named: "KingIcon")!.copy() as! NSImage
                image.size = NSSize(width: 18, height: 18)
                return image
            }())
        }
        .menuBarExtraStyle(.menu)

        Settings {
            Form {
                TextField("chess.com username", text: $chessUsername)
            }
            .padding()
            .frame(width: 300)
        }
    }
}

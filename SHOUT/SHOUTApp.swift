//
//  SHOUTApp.swift
//  SHOUT
//

internal import SwiftUI

@main
struct SHOUTApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Empty — all UI is driven by AppDelegate (menu bar + preferences window)
        Settings {
            EmptyView()
        }
    }
}

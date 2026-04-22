//
//  tallyApp.swift
//  tally
//
//  Created by Ngonidzashe  Mangudya on 2026/04/21.
//

import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

@main
struct tallyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = UsageStore(autoload: true)

    var body: some Scene {
        MenuBarExtra {
            UsageMenuBarView(store: store)
        } label: {
            HStack(spacing: 6) {
                Text(UsageMenuBarLabelFormatter.label(snapshot: store.snapshot))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)

                if store.isLoading {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 11, weight: .medium))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

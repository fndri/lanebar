//
//  todoBarApp.swift
//  todoBar
//
//  Created by Jin Yoo on 2026-10-19.
//

import SwiftUI

@main
struct todoBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}


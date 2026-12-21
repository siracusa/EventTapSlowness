//
//  EventTapSlownessApp.swift
//  EventTapSlowness
//
//  Created by John Siracusa on 12/20/26.
//

import SwiftUI

/// A single-window reproducer for delays in cross-application input delivery.
@main
struct EventTapSlownessApp : App {
    /// Keeps the listener alive while another application receives the drag.
    @State private var session = TapSession(access: .read())

    /// Returning from System Settings can complete the permission step.
    @Environment(\.scenePhase) private var scenePhase

    /// Rechecks permissions during setup without doing so during window drags.
    var body : some Scene {
        Window("Event Tap Slowness", id: "experiment") {
            ContentView(session: session)
                .onChange(of: scenePhase) {
                    if scenePhase == .active && session.step == .permissions {
                        session.refresh(.read())
                    }
                }
                .onDisappear { session.stop() }
        }
        .windowResizability(.contentSize)
    }
}

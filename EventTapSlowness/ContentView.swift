//
//  ContentView.swift
//  EventTapSlowness
//
//  Created by John Siracusa on 12/20/26.
//

import SwiftUI

/// Walks through the same left-button drag before, during, and after one registration.
struct ContentView : View {
    /// The live checks, current instruction, and single listener.
    let session : TapSession

    /// Keeps all four instructions in view while the tester drags a different window.
    var body : some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Test a left-button drag")
                    .font(.title2.bold())

                Spacer()

                Label(session.running ? "Tap on" : "Tap off", systemImage: session.running ? "waveform.circle.fill" : "pause.circle")
                    .font(.headline)
            }

            Text("The sample listens only for **right-button releases**. No part of a left-button drag matches that event mask.")

            Divider()

            instruction(.permissions, "Limit access to an unrelated app") {
                permissions
            }

            instruction(.baseline, "Drag About This Mac with the tap off") {
                Text("Choose **About This Mac** from the Apple menu. Use the left mouse button to drag that window back and forth for five seconds. Then click **Start Test**.")
            }

            instruction(.listening, "Repeat the drag with the tap on") {
                Text("Repeat the same motion. Watch for pauses or jumps, then click **Stop**. The tap turns off automatically after \(TapSession.durationSeconds) seconds.")

                if let message = session.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
                else if session.step == .listening && !session.running {
                    Text("Time’s up. Click **Continue** if you made the drag, or **Retry** if you missed it.")
                        .fontWeight(.medium)
                }
            }

            instruction(.recovery, "Check for recovery with the tap off") {
                Text("Repeat the drag and click **Finish**. Look for lag only with the tap on. The attached WindowServer spindump shows `postWindowMoveCompleted` waiting for `tccd`.")
            }

            Divider()

            controls
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
        .frame(width: 620)
    }

    /// Presents setup instructions only when the permission readings need attention.
    private var permissions : some View {
        VStack(alignment: .leading, spacing: 8) {
            if !session.access.ready {
                Text("Allow this app to control **TextEdit only**. Keep **System Information** and **Input Monitoring** off.")

                Text("In **System Settings → Privacy & Security → System & App Protection Override**, add this app if needed. Click **Choose Apps** and set TextEdit to **At Any Time**. Relaunch if prompted, then click **Refresh**.")
            }

            HStack(spacing: 14) {
                check("AX trusted", session.access.trusted, expected: true)
                check("System Information", session.access.systemInformation, expected: false)
                check("Input Monitoring", session.access.inputMonitoring, expected: false)
            }
            .font(.callout)

            if !session.access.ready {
                HStack {
                    if !session.access.trusted {
                        Button("Request TextEdit Access…", action: AccessSnapshot.requestTextEdit)
                            .buttonStyle(.borderedProminent)
                    }

                    Button("Refresh", systemImage: "arrow.clockwise") { session.refresh(.read()) }
                }
            }
        }
    }

    /// Offers only the action needed for the current step and a retry after timeout or failure.
    private var controls : some View {
        HStack {
            if let step = session.step {
                Text("Step \(step.rawValue) of \(TapSession.Step.allCases.count)")
                    .foregroundStyle(.secondary)
            }
            else {
                Label("Comparison complete", systemImage: "checkmark.circle.fill")
            }

            Spacer()

            switch session.step {
                case .permissions:
                    EmptyView()

                case .baseline:
                    Button("Start Test", action: start)
                        .keyboardShortcut(.defaultAction)

                case .listening where session.running:
                    Button("Stop", action: session.confirmDrag)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.cancelAction)

                case .listening:
                    Button("Retry", action: start)

                    if session.errorMessage == nil {
                        Button("Continue", action: session.confirmDrag)
                            .keyboardShortcut(.defaultAction)
                    }

                case .recovery:
                    Button("Finish", action: session.confirmDrag)
                        .keyboardShortcut(.defaultAction)

                case nil:
                    Button("Start Over", action: session.reset)
            }
        }
        .controlSize(.large)
        .frame(minHeight: 32)
    }

    /// Starts a trial only if the limited grant still applies.
    private func start() {
        session.refresh(.read())
        session.start()
    }

    /// Highlights the current step and marks completed instructions.
    private func instruction<Detail : View>(
        _ step: TapSession.Step,
        _ title: String,
        @ViewBuilder detail: () -> Detail
    ) -> some View {
        let active = session.step == step
        let complete = session.step.map { $0.rawValue > step.rawValue } ?? true

        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "\(step.rawValue).circle\(active ? ".fill" : "")")
                .font(.title2)
                .foregroundStyle(active ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .accessibilityLabel(active ? "Current step \(step.rawValue)" : "Step \(step.rawValue)")

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(title)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)

                    if complete {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityLabel("Complete")
                    }
                }

                detail()
                    .foregroundStyle(active ? .primary : .secondary)
            }
        }
    }

    /// Shows the actual reading and whether it matches the required configuration.
    private func check(_ name: String, _ value: Bool, expected: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: value == expected ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(value == expected ? Color.green : Color.orange)
                .accessibilityHidden(true)

            Text("\(name) \(value ? "Yes" : "No")")
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(expected ? "Expected Yes" : "Expected No")
        .help(expected ? "Expected Yes" : "Expected No")
    }
}

// MARK: Previews

#Preview("Limited access required") {
    ContentView(session: TapSession(access: AccessSnapshot(trusted: false, systemInformation: false, inputMonitoring: false)))
}

#Preview("Ready") {
    ContentView(session: TapSession(access: AccessSnapshot(trusted: true, systemInformation: false, inputMonitoring: false)))
}

#Preview("Tap on") {
    let session = TapSession(access: AccessSnapshot(trusted: true, systemInformation: false, inputMonitoring: false))
    let _ = session.start { {} }
    ContentView(session: session)
}

#Preview("Timed out") {
    let session = TapSession(access: AccessSnapshot(trusted: true, systemInformation: false, inputMonitoring: false))
    let _ = session.start { {} }
    let _ = session.stop()
    ContentView(session: session)
}

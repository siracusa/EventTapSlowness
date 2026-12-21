//
//  TapSession.swift
//  EventTapSlowness
//
//  Created by John Siracusa on 12/20/26.
//

import Foundation
import Observation
import os

/// Coordinates the instructions and bounds the lifetime of the one event tap.
@MainActor
@Observable
final class TapSession {
    //
    // MARK: Internal types
    //

    /// Ordered instructions. The tester confirms the drags, since the callback ignores events.
    enum Step : Int, CaseIterable {
        /// Verify that the target is outside the limited grant.
        case permissions = 1

        /// Perform the initial left-button drag without a listener.
        case baseline

        /// Repeat the drag while the tap is installed.
        case listening

        /// Repeat the drag immediately after removal.
        case recovery
    }

    //
    // MARK: Class properties
    //

    /// A safety limit in case input becomes too sluggish to press Stop.
    static let durationSeconds = 30

    /// Records only the test boundaries and any setup or timeout failure.
    private static let logger = Logger(subsystem: "co.hypercritical.EventTapSlowness", category: "Trial")

    //
    // MARK: Object properties
    //

    /// The last explicit preflight.
    private(set) var access : AccessSnapshot

    /// The active instruction, or nil when all four steps are complete.
    private(set) var step : Step?

    /// The setup failure, if any. A failed attempt never counts as an active tap.
    private(set) var errorMessage : String?

    /// The action that removes the active listener.
    private var removeTap : PassiveTap.Removal?

    /// The safety timeout for the current registration.
    @ObservationIgnored private(set) var timeout : Task<Void, Never>?

    /// Whether the listener was installed and has not yet been removed.
    var running : Bool { removeTap != nil }

    //
    // MARK: Object methods
    //

    /// Rechecks permissions between tests, discarding an invalid baseline.
    func refresh(_ snapshot: AccessSnapshot) {
        guard !running && access != snapshot else { return }

        access = snapshot
        reset()
    }

    /// Confirms the baseline drag and starts the test, or retries an expired test.
    func start(
        duration: Duration = .seconds(durationSeconds),
        install: @MainActor () throws -> PassiveTap.Removal = PassiveTap.install
    ) {
        guard !running && (step == .baseline || step == .listening) else { return }

        step = .listening
        errorMessage = nil

        do {
            removeTap = try install()
        }
        catch {
            errorMessage = error.localizedDescription
            Self.logger.error("Could not install the event tap: \(error, privacy: .public)")
            return
        }

        Self.logger.notice("Enabled one passive rightMouseUp tap")

        timeout = Task { [weak self] in
            do {
                try await Task.sleep(for: duration)
            }
            catch {
                guard !Task.isCancelled else { return }

                Self.logger.error("Trial timeout failed: \(error, privacy: .public)")
            }

            if !Task.isCancelled {
                self?.stop()
            }
        }
    }

    /// Stops listening without assuming that the tester performed the drag.
    func stop() {
        timeout?.cancel()
        timeout = nil

        if let removeTap {
            removeTap()
            self.removeTap = nil
            Self.logger.notice("Removed the passive tap")
        }
    }

    /// Confirms a drag during a successful trial or the final drag after removal.
    func confirmDrag() {
        if step == .listening && errorMessage == nil {
            stop()
            step = .recovery
        }
        else if step == .recovery {
            step = nil
        }
    }

    /// Returns to the first applicable instruction.
    func reset() {
        stop()
        errorMessage = nil
        step = access.ready ? .baseline : .permissions
    }

    //
    // MARK: init methods
    //

    /// Starts with the permission check and no event tap.
    init(access: AccessSnapshot) {
        self.access = access
        step = access.ready ? .baseline : .permissions
    }

    isolated deinit {
        stop()
    }
}

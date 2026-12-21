//
//  EventTapSlownessTests.swift
//  EventTapSlownessTests
//
//  Created by John Siracusa on 12/20/26.
//

import CoreGraphics
import Foundation
import Testing
@testable import EventTapSlowness

/// Checks the minimal reproduction without installing real event taps or asking for access.
@MainActor
struct EventTapSlownessTests {
    /// A grant to an unrelated app with general event listening off.
    private let limited = AccessSnapshot(trusted: true, systemInformation: false, inputMonitoring: false)

    /// No event in the test gesture can match the listener’s single bit.
    @Test("Only right-button releases are requested")
    func mask() {
        #expect(PassiveTap.mask == 1 << CGEventType.rightMouseUp.rawValue)
    }

    /// A change to any required reading sends the guide back to setup.
    @Test("Only limited access outside System Information enables the trial", arguments: [
        AccessSnapshot(trusted: false, systemInformation: false, inputMonitoring: false),
        AccessSnapshot(trusted: true, systemInformation: true, inputMonitoring: false),
        AccessSnapshot(trusted: true, systemInformation: false, inputMonitoring: true)
    ])
    func permissions(_ other: AccessSnapshot) {
        let session = TapSession(access: other)
        #expect(session.step == .permissions)

        session.start {
            Issue.record("Unexpected registration before setup")
            return {}
        }

        session.refresh(limited)
        #expect(session.step == .baseline)
        session.refresh(other)
        #expect(session.step == .permissions)
    }

    /// Confirms that the guide never stacks registrations or leaves one behind.
    @Test("Start, stop, finish and repeat an off/on/off comparison")
    func lifecycle() {
        let session = TapSession(access: limited)
        var registrations = 0
        #expect(session.step == .baseline)

        session.start {
            registrations += 1
            return { registrations -= 1 }
        }

        session.start {
            Issue.record("Duplicate tap")
            return {}
        }

        #expect(registrations == 1)
        #expect(session.running)
        #expect(session.step == .listening)
        session.confirmDrag()
        #expect(session.step == .recovery)
        #expect(!session.running)
        #expect(session.timeout == nil)
        #expect(registrations == 0)
        session.confirmDrag()
        #expect(session.step == nil)
        session.reset()
        #expect(session.step == .baseline)
        #expect(registrations == 0)
    }

    /// A rejected port cannot advance the comparison to the recovery step.
    @Test("Failed installation allows retry without claiming success")
    func failure() {
        let session = TapSession(access: limited)
        session.start { throw PassiveTap.Failure.disabled }
        session.confirmDrag()
        #expect(session.errorMessage == PassiveTap.Failure.disabled.localizedDescription)
        #expect(session.step == .listening)
        #expect(!session.running)
        #expect(session.timeout == nil)
        session.start { {} }
        #expect(session.running)
        #expect(session.errorMessage == nil)
        session.reset()
        #expect(!session.running)
    }

    /// Expiration removes the listener without claiming that the drag took place.
    @Test("Timeout waits for confirmation and permits retry")
    func timeout() async throws {
        let session = TapSession(access: limited)
        var removed = false
        session.start(duration: .zero) { { removed = true } }
        let timeout = try #require(session.timeout)
        await timeout.value
        #expect(removed)
        #expect(!session.running)
        #expect(session.step == .listening)
        #expect(session.errorMessage == nil)
        session.start { {} }
        #expect(session.running)
        session.confirmDrag()
        #expect(session.step == .recovery)
    }

    /// Cancelling one trial must not allow its timeout to stop a new listener.
    @Test("An old timeout cannot interrupt a new trial")
    func replacement() async throws {
        let session = TapSession(access: limited)
        session.start(duration: .zero) { {} }
        let old = try #require(session.timeout)
        session.reset()
        session.start { {} }
        await old.value
        #expect(session.running)
        session.stop()
    }
}

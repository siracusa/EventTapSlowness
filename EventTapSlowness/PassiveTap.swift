//
//  PassiveTap.swift
//  EventTapSlowness
//
//  Created by John Siracusa on 12/20/26.
//

import CoreFoundation
import CoreGraphics
import Foundation

/// A listen-only mouse tap at the point where events have an application target.
enum PassiveTap {
    /// The action that detaches a source and destroys its tap.
    typealias Removal = @MainActor () -> Void

    /// Failure to create a working registration makes the trial invalid.
    enum Failure : String, LocalizedError {
        /// Quartz rejected the registration.
        case port = "CGEvent.tapCreate returned nil. Check permissions and relaunch the app."

        /// The port could not be attached to the main run loop.
        case source = "Could not create the run-loop source."

        /// Quartz returned a port but did not activate the listener.
        case disabled = "Quartz left the tap disabled. Check permissions and relaunch the app."

        /// The failed setup step.
        var errorDescription : String? { rawValue }
    }

    /// Only a right-button release. Nothing in a left-button drag matches this mask.
    static let mask = CGEventMask(1) << CGEventType.rightMouseUp.rawValue

    /// Installs the single passive listener used to reproduce the delay.
    ///
    /// The callback does no work. In particular, it doesn't inspect the event,
    /// check permissions, update the UI, or even increment a counter.
    ///
    /// - Returns: An action that removes this tap from the experiment.
    /// - Throws: A ``Failure`` if the tap cannot be installed and enabled.
    static func install() throws -> Removal {
        guard let port = CGEvent.tapCreate(
            tap: .cgAnnotatedSessionEventTap,
            place: .tailAppendEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, _, event, _ in Unmanaged.passUnretained(event) },
            userInfo: nil
        ) else {
            throw Failure.port
        }

        guard let source = CFMachPortCreateRunLoopSource(nil, port, 0) else {
            CFMachPortInvalidate(port)
            throw Failure.source
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)

        let remove : Removal = {
            CGEvent.tapEnable(tap: port, enable: false)
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            CFMachPortInvalidate(port)
        }

        CGEvent.tapEnable(tap: port, enable: true)

        guard CGEvent.tapIsEnabled(tap: port) else {
            remove()
            throw Failure.disabled
        }

        return remove
    }
}

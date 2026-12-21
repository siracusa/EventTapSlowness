//
//  AccessSnapshot.swift
//  EventTapSlowness
//
//  Created by John Siracusa on 12/20/26.
//

// HIServices declares the prompt key as a mutable global
@preconcurrency import ApplicationServices

/// Checks for a limited grant that excludes the owner of About This Mac.
/// These preflights are advisory. No accessibility elements are read.
struct AccessSnapshot : Equatable {
    /// Whether this process may have Accessibility access to at least one app.
    let trusted : Bool

    /// Whether the process may control System Information, which owns About This Mac.
    let systemInformation : Bool

    /// Whether the general event-listening preflight succeeded.
    let inputMonitoring : Bool

    /// A grant to an unrelated app is sufficient. Full access would include the target.
    var ready : Bool {
        return trusted && !systemInformation && !inputMonitoring
    }

    /// Reads the three checks without requesting access.
    static func read() -> Self {
        Self(
            trusted: AXIsProcessTrusted(),
            systemInformation: check("com.apple.SystemProfiler"),
            inputMonitoring: CGPreflightListenEventAccess()
        )
    }

    /// Requests limited access to TextEdit as an example of an unrelated app.
    static func requestTextEdit() {
        _ = check("com.apple.TextEdit", prompt: true)
    }

    /// Checks or requests Accessibility access for one application.
    private static func check(_ target: String, prompt: Bool = false) -> Bool {
        let options : [String : Any] = [
            kAXTrustedCheckOptionTargetBundleIdentifier as String: target,
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt
        ]

        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
}

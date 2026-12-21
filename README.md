# Event Tap Slowness

**Drag a window with the left mouse button while one passive event tap listens only for right-button releases.** On macOS 27.3, WindowServer waits synchronously for `tccd` while processing the window move. Removing the tap eliminates that wait in the attached captures.

## Run the test

Open `EventTapSlowness.xcodeproj` in Xcode 27.3 or later. Run the **EventTapSlowness** scheme on **My Mac**. The app starts with the tap off.

1. **Limit access.** Click **Request TextEdit Access…** if shown. Allow the sample to control **TextEdit only**. Leave **System Information** (the owner of About This Mac) and **Input Monitoring** off. Relaunch if prompted and click **Refresh**. Check for **AX trusted Yes**, **System Information No**, and **Input Monitoring No**.
2. **Tap off.** Choose **Apple menu → About This Mac**. Use the left mouse button to drag its title bar back and forth for five seconds. Click **Start Test**.
3. **Tap on.** Repeat the same drag. Watch for the window falling behind the pointer. Click **Stop**.
4. **Tap off.** Repeat the drag with the sample still running. Click **Finish**.

The first checkmark reflects the permission checks. The other checkmarks record your confirmations. The tap expires after 30 seconds. Use **Retry** if you missed the drag.

If you need to change the grant, open **System Settings → Privacy & Security → System & App Protection Override**. Add the built app if necessary. Under **Choose Apps**, set only TextEdit to **At Any Time**. TextEdit is just an unrelated app and can stay closed. Remove the sample’s entry here when finished. [Apple’s guide to limiting access](https://support.apple.com/en-us/149699) describes these settings.

## What to inspect

[PassiveTap.swift](EventTapSlowness/PassiveTap.swift) contains the entire event tap. It requests only `CGEventMask(1) << CGEventType.rightMouseUp.rawValue` at `.cgAnnotatedSessionEventTap` with `.listenOnly`. The callback immediately returns the event. The sample never posts or records events.

To check for the issue even when the delay is hard to see, use Activity Monitor to sample **WindowServer** while dragging. Search for `postWindowMoveCompleted` in the sample or [the attached spindump](Diagnostics/WindowServer-on.spindump.txt). Follow `add_event_vector_to_tap` to `WSAuditTokenCanMonitorEventsForTargetToken` and the synchronous wait for `tccd`. [Feedback.md](Feedback.md) compares all three runs and links to the WindowServer samples.

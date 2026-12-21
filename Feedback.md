# WindowServer waits for tccd during left-button drags with a rightMouseUp-only tap

**macOS · Performance · WindowServer / SkyLight / TCC**

On macOS 27.3, routine interactions such as dragging windows can become extremely sluggish when an app with limited System & App Protection Override permissions installs a passive event tap. WindowServer’s main thread repeatedly blocks while waiting for `tccd` to perform per-app authorization checks. Removing the event tap immediately restores normal responsiveness.

Apple [introduced the option to limit this permission to specific apps](https://support.apple.com/en-us/149699) in macOS 27.3. This configuration was unavailable in macOS 27.2.

Tested on macOS 27.3 (26C62), Mac Studio (Mac17,14), Apple M5 Max, 64 GB, Xcode 27.3. The repository includes three spindump excerpts and two WindowServer process samples in `Diagnostics/`.

## Steps to reproduce

### Clone, build, and run the sample

On macOS 27.3 or later, use Terminal to clone [EventTapSlowness](https://github.com/siracusa/EventTapSlowness/) and open the project in Xcode.

```sh
git clone https://github.com/siracusa/EventTapSlowness.git
open EventTapSlowness/EventTapSlowness.xcodeproj
```

In Xcode 27.3 or later, select the **EventTapSlowness** scheme and **My Mac** as the run destination. Choose **Product → Run** (⌘R) to build and run the sample. Verify that the window shows **Tap off**.

### Follow the four steps in the app

1. [Limit Accessibility access](README.md) to an unrelated app, e.g., TextEdit. Verify **AX trusted Yes**, **System Information No**, **Input Monitoring No**.
2. Open **Apple menu → About This Mac**. Drag the title bar back and forth with the left mouse button for five seconds.
3. Click **Start Test**. Repeat the drag. [PassiveTap.swift](EventTapSlowness/PassiveTap.swift) installs one `.listenOnly` tap at `.cgAnnotatedSessionEventTap` for `.rightMouseUp` alone. Its callback immediately returns the event.
4. Click **Stop**. Repeat the drag without quitting the sample, then click **Finish**. Compare WindowServer’s main thread during the three passes.

## Expected

The window should follow the pointer smoothly. No event in a left-button drag matches this tap’s mask, so this tap should require no synchronous authorization during the drag.

## Actual

With the tap installed, WindowServer blocks on `tccd` while processing the window move. This wait disappears when the tap is removed. See [WindowServer-on.spindump.txt](Diagnostics/WindowServer-on.spindump.txt), lines 1267–1296. The abbreviated stack below is from `ws_main_thread`.

```text
_CGXPackagesDragWindowRelativeToMouse
  postWindowMoveCompleted
    CGXPostEventByConnection
      CGXFilterEvent
        add_event_to_tap
          add_event_vector_to_tap + 1980
            WSAuditTokenCanMonitorEventsForTargetToken
              SLAccessControlAuditTokenCheckForTarget
                tcc_authorization_check_audit_token_with_indirect_object
                  …
                  xpc_connection_send_message_with_reply_sync
                    …
                    waiting for tccd [190]
```

Can SkyLight reject events outside the tap’s mask in `add_event_vector_to_tap` before calling `WSAuditTokenCanMonitorEventsForTargetToken`?

## Local evidence

Each ten-second spindump includes 1,001 samples of WindowServer’s main thread. Counts below include only stacks under `postWindowMoveCompleted`.

| Spindump on December 20, 2026 (UTC−05:00) | In per-target authorization | Of those, waiting for tccd |
| --- | ---: | ---: |
| [Tap off, 20:07:57](Diagnostics/WindowServer-before.spindump.txt) | 0 | 0 |
| [Tap on, 20:08:34](Diagnostics/WindowServer-on.spindump.txt) | 45 | 44 |
| [Tap off again, 20:09:29](Diagnostics/WindowServer-after.spindump.txt) | 0 | 0 |

Separate Activity Monitor samples show the same window-move authorization stack [58 times with the tap on](Diagnostics/WindowServer-on.sample.txt) (lines 1746–1772) and [zero times with it off](Diagnostics/WindowServer-off.sample.txt).

The drags were automated outside the sample. The counts exclude 257 additional waits on `tccd` through `CPXPostEventToProcessOnly` in the tap-on spindump. These are sampled stacks, so they cannot establish individual request counts or stall durations. The spindumps retain only WindowServer, system `tccd`, System Information and the sample app.

# flutter_callkit_incoming 3.1.6, patched

A copy of [flutter_callkit_incoming](https://pub.dev/packages/flutter_callkit_incoming)
3.1.6 (MIT, see LICENSE) with one change. `example/`, `images/` and `test/`
are left out.

## The change

`android/.../CallkitIncomingActivity.kt`, `getIntentEnded()`: the "ended"
broadcast no longer calls `setClassName(...)`.

## Why

When a call stops ringing (answered on another phone, declined, cancelled by
the caller), the app calls `endCall`. The plugin then stops the ringtone and
sends that broadcast to close its full-screen incoming-call screen. The
broadcast was addressed to the activity's class. Android only delivers a
broadcast addressed to a class to receivers declared in the manifest, never
to the receiver the activity registers at runtime. So the ringing screen
stayed on a locked phone, silent, until its own 30-second timer ran out.

Found 8 Dec 2026 on a vivo 1904 (Android 11), locked: the screen stayed
about 20 s after the driver hung up. With the class name removed, the same
broadcast closed the screen within a second.

The upstream source still has the bug (checked 8 Dec 2026, latest 3.1.6).
When a release fixes it, go back to the pub.dev package and delete this
folder.

This is native code: it ships only with a full store release, not with a
Shorebird patch.

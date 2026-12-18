# flutter_callkit_incoming 3.1.6, patched

A copy of [flutter_callkit_incoming](https://pub.dev/packages/flutter_callkit_incoming)
3.1.6 (MIT, see LICENSE) with three changes. `example/`, `images/` and `test/`
are left out.

## Change 1: the ringing screen closes when the call ends

`android/.../CallkitIncomingActivity.kt`, `getIntentEnded()`: the "ended"
broadcast no longer calls `setClassName(...)`.

### Why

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

## Change 2: one Android call per call id

`android/.../CallkitConnectionService.kt`, `onCreateIncomingConnection()`:
a second incoming connection for a call id that already has one is refused.

### Why

The same call sometimes reaches a phone as two pushes a few milliseconds
apart. The receiver's duplicate check looks for an existing connection, but
that connection only exists once Telecom calls `onCreateIncomingConnection`,
about half a second later. Both pushes passed, so Android had two ringing
calls for one call. Accept answered only one; the other stayed "ringing" in
Telecom for the whole call, which kept the phone in ringtone mode and left
the call silent on both sides.

Found 10 Dec 2026 on the driver phone (Android 14): `dumpsys telecom` showed
two self-managed calls created 0.2 s apart for one call, one still RINGING
after the call ended.

## Change 3: the speaker button works during a call

`android/.../CallkitConnection.kt`: new `setSpeaker()` and `isSpeakerOn()`.
On Android 14 and later they use `requestCallEndpointChange()` with the
endpoints Telecom lists; on older versions, `setAudioRoute()`.
`FlutterCallkitIncomingPlugin.kt`: the `setAudioRoute` method was an empty stub;
it now switches the call's speaker through that Connection, and a new
`isSpeakerOn` method reads it back. `lib/flutter_callkit_incoming.dart`: Dart
`setAudioRoute(id, speaker:)` and `isSpeakerOn(id)`.

### Why

Every call, incoming and outgoing, is a self-managed Telecom call. Telecom
owns the audio route of such a call, so the app's own speaker switch
(Agora's `setEnableSpeakerphone`, which goes through AudioManager) is
overridden and the sound stays in the earpiece. The route has to be asked of
Telecom through the call's Connection.

Reported 14 Dec 2026: the speaker did not work once a call was answered.

## Upstream

The upstream source still has the bugs (checked 8 Dec 2026, latest 3.1.6).
When a release fixes it, go back to the pub.dev package and delete this
folder.

This is native code: it ships only with a full store release, not with a
Shorebird patch.

# Swamp API

> Swamp Connection Client to the Swamp Server

## Installation

You have two options to install the Swamp API by using the git dependency for this repository:

* Getting the latest commit hash as ref from the `api` directory
* Getting a specific tag from the `api` directory (e.g. `v1.0.0`)

## Usage

Create a room:

```dart
final connection = SwampConnection(server: Uri.parse('ws://localhost:8080'));

connection.onRoomInfo.listen((info) {
  print('Room code: ${encodeRoomCode(info.roomId)}');
});

await connection.init();
```

Join a room:

```dart
final connection = SwampConnection(
  server: Uri.parse('ws://localhost:8080'),
  roomId: decodeRoomCode('<room-code>'),
);

connection.messagePipe.read.listen((packet) {
  print(packet.data);
});

await connection.init();
```

Use `SwampConnection.build(Uri.parse('swamp+wss://host/#<room-code>'))`
to parse Swamp links. Use `SwampConnection.buildSecure` for links that
include an end-to-end encryption key in the fragment.

## Encrypted rooms

Use `SwampRole.host` with a server address and `SwampRole.join` with the full
invite returned by `getSecureAddress()`. The role check prevents an incomplete
invite from creating a room by accident.

```dart
final host = await SwampConnection.buildSecure(
  Uri.parse('wss://relay.example.org'),
  AesGcm.with256bits(),
  role: SwampRole.host,
  accessToken: hostingToken,
);
await host.initRoom();
final invite = await host.getSecureAddress();
```

`initRoom()` waits for admission. To join as a guest, omit `accessToken`.
If the relay responds with `SwampAuthenticationException`, close that
connection and retry with a new connection and the user's token. Close
connections when finished. Share the invite only with intended participants
because it contains the room key.

`SwampTokenStorage` accepts secure storage callbacks. Its `host` and `join`
stores keep separate tokens for each endpoint across rooms. Call `save` after
admission with the user's choice of whether to remember the token.

## Notes

Read more in the main [README](../README.md) file.

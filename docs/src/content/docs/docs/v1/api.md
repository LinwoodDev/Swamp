---
title: API Reference
---

Swamp uses wire protocol version `1`. See the [Dart client](https://github.com/LinwoodDev/Swamp/tree/develop/api) for an implementation.

## `GET /info`

Returns public server settings and the number of active rooms and players in rooms. The configured description appears as `name`, which defaults to `Swamp Server`.

### Response

```json
{
  "name": "Swamp",
  "rooms": 2,
  "players": 5,
  "maxPlayersPerRoom": 10,
  "maxConcurrentPlayers": 100,
  "maxRooms": 20,
  "protocols": [1]
}
```

`maxPlayersPerRoom` limits one room, `maxConcurrentPlayers` limits participating
players across all rooms, and `maxRooms` limits active rooms. A server-wide
value of `0` means unlimited. The `protocols` field lists the protocol versions
the server supports.

## Websocket: `GET`

Connect to `ws://127.0.0.1:8080/ws` for a local server. Each binary WebSocket message starts with a one-byte command or event ID. The tables below describe the payload that follows it. Two-byte integers use big-endian byte order.

### Protocol Version Negotiation

Send `Sec-WebSocket-Protocol: swamp-1` during the upgrade handshake. The server also accepts connections that omit this header.

If none of the offered versions match, the server returns HTTP `400 Bad Request` with the following JSON body.

```json
{
  "error": "unsupported_protocol",
  "supported": ["swamp-1"]
}
```

Clients should fetch `/info` first to discover supported protocol versions before connecting.

### Authentication

When the server requires authentication for connections, the client must send the
[Authenticate](#authenticate) command immediately after the WebSocket opens.
Until the server returns `Authenticated`, all other commands are blocked. An
invalid token, a per-user connection-limit violation, an early non-auth command,
or an authentication timeout closes the connection.

This protocol-level exchange is the recommended authentication mechanism. It
works identically in native applications and browsers, unlike custom WebSocket
handshake headers. Use `wss` in production.

### Available Events

#### Message (`0x00`) {#message}

|                  |                  |
| ---------------- | ---------------- |
| Sender (2 Bytes) | Message (Bytes)  |

#### Room Info Update (`0x01`) {#room-info-update}

Sent after you create or join a room and to all members when the host changes the room lock.

|                |                       |                   |                 |
| -------------- | --------------------- | ----------------- | --------------- |
| Flags (1 Byte) | Max Players (2 Bytes) | Your ID (2 Bytes) | Room ID (8 Bytes) |

See [Room Flags](#room-flags) for more information.

#### Welcome (`0x02`) {#welcome}

Sent when the connection is ready and after removal from a room by a kick or host departure.

No payload.

#### Authenticated (`0x09`) {#authenticated}

The connection is authenticated and may use the remaining Swamp commands.
No payload.

#### Authentication Failed (`0x0a`) {#authentication-failed}

Authentication failed and the server will close the connection. No payload.

#### Kicked from room (`0x03`) {#kicked-from-room}

Sent when the host removes you or leaves the room.

|               |                  |
| ------------- | ---------------- |
| Reason (Byte) | Message (String) |

##### Reasons

| Reason | Description      |
| ------ | ---------------- |
| 0x00   | Room closed      |
| 0x01   | Kicked from room |
| 0x02   | Banned from room |
| 0x03   | Host left        |
| 0xFF   | Unknown error    |

#### Room join failed (`0x04`) {#room-join-failed}

Sent when the server rejects a join request.

|               |
| ------------- |
| Reason (Byte) |

##### Reasons

| Reason | Description          |
| ------ | -------------------- |
| 0x00   | Room does not exist  |
| 0x01   | Room is full         |
| 0x02   | Banned from room     |
| 0x03   | Application mismatch |
| 0x04   | Server is full       |
| 0x05   | Room is locked       |
| 0xFF   | Unknown error        |

#### Room creation failed (`0x05`) {#room-creation-failed}

Sent when the server rejects a creation request.

|               |
| ------------- |
| Reason (Byte) |

##### Reasons

| Reason | Description          |
| ------ | -------------------- |
| 0x00   | Server limit reached |
| 0x01   | In room already      |
| 0x02   | Flags unsupported    |
| 0x03   | Not authorized       |
| 0xFF   | Unknown error        |

#### Player Joined (`0x06`) {#player-joined}

Sent to every player in the room, including the new player.

|                     |
| ------------------- |
| Player ID (2 Bytes) |

#### Player Left (`0x07`) {#player-left}

Sent to the remaining players when someone leaves or is kicked.

|                     |
| ------------------- |
| Player ID (2 Bytes) |

#### Player List (`0x08`) {#player-list}

Lists all player IDs in response to [Get Connected Players](#get-connected-players). Outside a room, the list has length zero.

|                  |                     | ... |
| ---------------- | ------------------- | --- |
| Length (2 Bytes) | Player ID (2 Bytes) | ... |

### Available Commands

#### Authenticate (`0x07`) {#authenticate}

Must be the first command when authentication is required.

|                      |
| -------------------- |
| Access token (UTF-8) |

#### Send Message (`0x00`) {#send-message}

|                     |                 |
| ------------------- | --------------- |
| Player ID (2 Bytes) | Message (Bytes) |

Use the recipient’s player ID or one of these special player IDs.

- `0` - Send to all other players
- `1` - Send to the host

#### Join Room (`0x01`) {#join-room}

|                 |
| --------------- |
| Room ID (8 Bytes) |

#### Leave Room (`0x02`) {#leave-room}

No payload.

#### Create Room (`0x03`) {#create-room}

|                |                                 |
| -------------- | ------------------------------- |
| Flags (1 Byte) | Max Players (2 Bytes, optional) |

Capacity includes the host. If you omit the limit, set it to `0`, or exceed the server limit, the server uses `maxPlayersPerRoom`.

#### Kick Player (`0x04`) {#kick-player}

*Host only*

|                     |                  |
| ------------------- | ---------------- |
| Player ID (2 Bytes) | Message (String) |

#### Get Connected Players (`0x05`) {#get-connected-players}

No payload.

#### Set Application (`0x06`) {#set-application}

Set an application ID before creating or joining a room. The room inherits the host’s application ID at creation. The server rejects a join if both sides have an ID and the IDs differ. If either ID is unset, the server skips this check.

|                        |
| ---------------------- |
| Application ID (Bytes) |

Send an empty byte array to remove the application restriction.

#### Set Room Locked (`0x08`) {#set-room-locked}

*Host only*

Send one byte, `0x01` to lock the room or `0x00` to reopen it. Existing players stay connected and the player limit stays the same. The server ignores invalid payloads and requests from guests.

In Dart, use `connection.setRoomLocked(true)` or `connection.setRoomLocked(false)`. Check `RoomFlags(info.flags).isLocked` on the next `onRoomInfo` update. Guests can handle `JoinFailedReason.roomLocked` through `onJoinFailed`.

## Room Flags

Combine flags with bitwise OR. The server returns the flags in [Room Info Update](#room-info-update).

| Flag | Meaning | Current server behavior |
| ---- | ------- | ----------------------- |
| `0x01` | Dark room | Rejects creation when `noDarkRooms` is enabled. |
| `0x02` | Player visibility | All players still receive join and leave events and can request the player list. |
| `0x04` | Switch host on leave | The room still closes when the host leaves. |
| `0x08` | Locked | Rejects new joins until the host [reopens the room](#set-room-locked). |

:::caution
The current server exposes player IDs to room members even in dark rooms. Do not rely on these flags to hide membership.
:::

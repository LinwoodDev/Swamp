---
title: Introduction
description: Connect a Dart or Flutter application to a Swamp room and exchange messages over WebSockets.
---

## What is Swamp?

Swamp is a WebSocket server and messaging protocol for applications that share data in real time. A chat, multiplayer game, or collaborative editor can use a separate room for each session. Your application decides how to encode and interpret messages.

## How rooms work

1. Connect to the server and [authenticate](/docs/v1/api/#authenticate) if required.
2. [Create a room](/docs/v1/api/#create-room) to become its host. The server assigns you player ID `1` and returns a random eight-byte room ID.
3. Share the room code with other players. The Dart client uses `encodeRoomCode` and `decodeRoomCode` to convert between the binary ID and a Base64 string.
4. Other players [join the room](/docs/v1/api/#join-room) and receive their own player IDs. Send a message to an individual ID or use `0` to reach everyone else in the room.

When the host leaves, the server closes the room and removes the remaining players.

## How to use Swamp

[Set up a server](/docs/v1/setup/) and try the [Dart host and client examples](https://github.com/LinwoodDev/Swamp/tree/develop/api/example). For clients in other languages, see the [protocol reference](/docs/v1/api/).

# Changelog

## Unreleased

* Accept 16-bit flags in Dart room info updates while continuing to send 8-bit flags.
* Let hosts lock and reopen rooms. New guests receive `roomLocked` when a room is locked.
* Share encrypted room setup, invite validation and token storage across clients.
* Keep room fragments out of browser WebSocket requests.
* Send authentication failures before closing rejected connections so guests can retry with a token.

## 0.2.0 (2026-11-26)

* Add optional authentication and room creation authorization, including client access token support.
* Add environment configuration for server player and room limits.
* Add server startup flags, clarify configuration precedence, and improve console commands.
* Improve client connection initialization, cleanup, and server shutdown handling.
* Restrict player kicks to room hosts and fix room-local player IDs and kick reason decoding.
* Fix player list framing, room and application ID comparisons, and default room player limits.
* Improve handling of malformed protocol data and secure Swamp URLs.

## 0.1.1 (2026-03-20)

* Improve protocol version handling
* Improve huge player count performance
* Better info endpoint
* Add api documentation
* Update dependencies

Read more here: https://www.linwood.dev/swamp/0.1.1/

## 0.1.0 (2025-12-31)

First release 🎉

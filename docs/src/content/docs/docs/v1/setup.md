---
title: Setup
---

## Get the server

[Download a binary](/downloads/) for your platform or follow the [Docker instructions](/downloads/docker/).

## Run the server

From the extracted folder, run `./swamp.exe --host 127.0.0.1` on Linux or macOS, or `.\swamp.exe --host 127.0.0.1` in Windows PowerShell. To run from a source checkout with Dart 3.14.3, start in the repository root and run

```bash
cd server
dart pub get
dart run bin/swamp.dart --host 127.0.0.1
```

Open [the server information endpoint](http://127.0.0.1:8080/info) to check that the server responds. Connect a WebSocket client to `ws://127.0.0.1:8080/ws` using the `swamp-1` subprotocol.

### Enable TLS

Swamp looks for `certs/server.key` and `certs/server.crt` in its working directory. Supply both files to enable HTTPS and WSS. If only one exists, startup fails. If both are absent, Swamp serves HTTP and WS. You can also terminate TLS at a reverse proxy that supports WebSocket upgrades.

## Startup options

Run the executable with `--help` to see the available options. Command-line options override
startup environment variables. For example, to run without an interactive prompt, use

```bash
./swamp.exe --host 127.0.0.1 --port 8080 --config /etc/swamp/swamp.json --no-console --log-level warning
```

| Option | Environment variable | Default |
| :--- | :--- | :--- |
| `--host` | `HOST` | `0.0.0.0` |
| `--port`, `-p` | `PORT` | `8080` |
| `--config`, `-c` | `SWAMP_CONFIG` | `swamp.json` in the working directory |
| `--log-level` | `SWAMP_LOG_LEVEL` | `info` (`verbose`, `info`, `warning`, or `error`) |
| `--console` / `--no-console` | — | Enabled when standard input is a terminal |

Containers and redirected input use plain logs without an interactive prompt.
Use `--console` to accept commands through piped standard input. `stop`, Ctrl+C,
and SIGTERM shut down the server. Invalid startup options exit with code `2`. Startup failures involving
configuration, certificates, or binding exit with code `1`.

## Configuration

Store configuration in a JSON object at the configured path. For example, a server with the default limits can use this file.

```json
{
  "description": "My Swamp server",
  "maxPlayersPerRoom": 1024,
  "maxConcurrentPlayers": 0,
  "maxRooms": 0,
  "noDarkRooms": false
}
```

Environment variables override file values, and omitted values use defaults.
A missing file uses defaults and environment values. Malformed JSON or invalid
limits prevent startup. `maxPlayersPerRoom` must be between `1` and `65535`.
`maxConcurrentPlayers` and `maxRooms` must be nonnegative. Boolean environment
values accept `true`, `false`, `1`, and `0` (case insensitive). Explicit `false`
and empty descriptions override file values too.

You can configure these values using the following environment variables.

| Variable | Description | Default |
| :--- | :--- | :--- |
| `SWAMP_DESCRIPTION` | A description of the server, visible in the info endpoint. | `""` |
| `SWAMP_MAX_PLAYERS_PER_ROOM` | The maximum number of players allowed in one room. | `1024` |
| `SWAMP_MAX_CONCURRENT_PLAYERS` | The maximum number of players participating across all rooms. Set to `0` for unlimited. | `0` |
| `SWAMP_MAX_ROOMS` | The maximum number of active rooms. Set to `0` for unlimited. | `0` |
| `SWAMP_NO_DARK_ROOMS` | Set to `true` to disable the creation of "dark rooms" (see [room flags](/docs/v1/api/#room-flags)). | `false` |

## Console commands

| Command | Description |
| :--- | :--- |
| `help` | List commands and usage. |
| `info` | Show server information. |
| `rooms [page]` | List rooms, player capacity, and page count. |
| `room <code>` | Show details for a room code from `rooms`. |
| `config` | Show the active configuration. |
| `config reload` | Reload the configured file and apply environment overrides. |
| `stop` | Shut down the server. |

A failed reload reports the error and keeps the last valid configuration. New
limits apply to subsequent room creation and joins. Existing rooms retain their
capacity. Startup options, TLS certificates, and authentication source settings
require a restart.

## Authentication

Authentication is disabled when no authentication source is configured. The
standalone server supports a static JSON file, a REST API, or both.

| Variable | Description | Default |
| :--- | :--- | :--- |
| `SWAMP_AUTH_FILE` | Comma-separated paths to static JSON token files. | unset |
| `SWAMP_AUTH_URL` | Comma-separated REST endpoints used to validate bearer tokens. | unset |
| `SWAMP_AUTH_REQUIRE_CONNECTION` | Require authentication before the connection may use Swamp commands. | `true` |
| `SWAMP_AUTH_REQUIRE_CREATE` | Require an authenticated user with create permission to create rooms. | `true` |
| `SWAMP_AUTH_MAX_CONNECTIONS_PER_USER` | Maximum simultaneous connections for one user, for example `1`. | unlimited |

Multiple sources can be configured by separating values with commas. Sources
are tried until one authenticates the token. The server checks files first, then REST endpoints in the order listed.

```bash
export SWAMP_AUTH_FILE=/run/secrets/team.json,/run/secrets/guests.json
export SWAMP_AUTH_URL=https://auth.example.com/validate,https://backup.example.com/validate
```

The static file maps secret tokens to user IDs and optional room-creation
permission. This example lets only Alice create rooms.

```json
{
  "tokens": {
    "secret-token": { "userId": "alice", "canCreateRooms": true },
    "guest-token": { "userId": "bob", "canCreateRooms": false }
  }
}
```

Protect this file with operating-system permissions. It contains credentials.
The server reloads it after it changes.

The REST source makes a JSON `POST` request and sends the bearer token in both
the `Authorization` header and the `token` property. A successful response can grant permission to create rooms.

```json
{ "userId": "alice", "canCreateRooms": true }
```

Return HTTP `401` or `403` for invalid credentials. The server can then try the next source. Other non-success responses abort authentication. When authentication fails, Swamp sends [Authentication Failed](/docs/v1/api/#authentication-failed) and closes the WebSocket.

When the server requires authentication, send the [Authenticate command](/docs/v1/api/#authenticate) as soon as the WebSocket opens. The server allows 10 seconds for authentication. The Dart client sends the command automatically when you set `accessToken`. Use `wss` in production to encrypt the token in transit.

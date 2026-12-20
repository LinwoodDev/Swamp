---
title: Frequently Asked Questions
description: Find out how to start a Swamp server, change its port, and use the console.
---

## Can I run my own Swamp server?

Yes. [Download Swamp](/downloads/) and follow the [setup guide](/docs/v1/setup/). Swamp is still in development, so use it in a test environment.

## How do I change the listening port?

Swamp listens on port `8080` by default. Start the server with `--port 9000` to use port `9000`, or set the `PORT` environment variable. The command-line flag takes precedence.

## Why is the console missing?

Swamp enables the interactive console by default when standard input is a terminal. Use `--console` to enable it explicitly or `--no-console` to disable it. Type `help` in the console to list commands.

## How do I connect a Dart client?

Use the [Dart client](https://github.com/LinwoodDev/Swamp/tree/develop/api) with your server’s hostname and port. See the [API reference](/docs/v1/api/) for the wire protocol.

import 'dart:typed_data';

import 'package:consoler/consoler.dart';
import 'package:swamp/src/server.dart';
import 'package:swamp_api/connection.dart';
import 'package:test/test.dart';

void main() {
  test('only the host can reopen or lock a room for new players', () async {
    final server = SwampServer(
      '127.0.0.1',
      0,
      minLogLevel: LogLevel.error,
      withConsole: false,
    );
    addTearDown(server.close);
    await server.init();
    final uri = Uri.parse('ws://127.0.0.1:${server.server!.port}');
    final host = SwampConnection(
      server: uri,
      flags: RoomFlags.build(locked: true, playerVisibility: true),
    );
    addTearDown(host.close);
    final room = await host.initRoom();
    expect(room.flags, 0x0a);

    SwampConnection guest() {
      final client = SwampConnection(server: uri, roomId: room.roomId);
      addTearDown(client.close);
      return client;
    }

    Future<void> expectLocked() async {
      final client = guest();
      final failure = client.onJoinFailed.first;
      await client.init();
      expect(await failure, JoinFailedReason.roomLocked);
    }

    await expectLocked();
    expect(server.roomManager.playerCount, 1);
    host.setRoomLocked(false);
    await host.onRoomInfo.firstWhere((info) => info.flags == 0x02);
    final member = guest();
    final joined = await member.initRoom();
    expect(joined.flags, 0x02);

    host.setRoomLocked(true);
    final update = await member.onRoomInfo.firstWhere(
      (info) => info.flags == 0x0a,
    );
    expect(update.currentId, joined.currentId);
    expect(update.maxPlayers, room.maxPlayers);

    // Wait for a response on the same connection before testing admission.
    final list = member.registerNamedFunction(SwampEvent.playerList).read.first;
    member.setRoomLocked(false);
    member.sendNamedFunction(SwampCommand.playerList, Uint8List(0));
    await list;
    await expectLocked();
    expect(server.roomManager.playerCount, 2);

    host.setRoomLocked(false);
    await member.onRoomInfo.firstWhere((info) => info.flags == 0x02);
    await guest().initRoom();
    expect(server.roomManager.playerCount, 3);
  });

  test('removing a peer keeps the shared relay connection open', () async {
    final server = SwampServer(
      '127.0.0.1',
      0,
      minLogLevel: LogLevel.error,
      withConsole: false,
    );
    SwampConnection? host;
    SwampConnection? guest;

    try {
      await server.init();
      final uri = Uri.parse('ws://127.0.0.1:${server.server!.port}');

      host = SwampConnection(server: uri);
      final hostRoomInfo = host.onRoomInfo.first;
      await host.init();
      final room = await hostRoomInfo;

      final peerJoined = host.clientChange.firstWhere(
        (peers) => peers.isNotEmpty,
      );
      guest = SwampConnection(server: uri, roomId: room.roomId);
      await guest.init();
      await peerJoined;

      final peerLeft = host.clientChange.firstWhere((peers) => peers.isEmpty);
      await guest.close();
      await peerLeft;

      expect(host.isOpen, isTrue);
    } finally {
      await guest?.close();
      await host?.close();
      await server.close();
    }
  });
}

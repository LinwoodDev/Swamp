import 'dart:typed_data';

import 'package:swamp_api/models.dart';
import 'package:test/test.dart';

void main() {
  test('room lock uses its own flag and join failure code', () {
    final flags = RoomFlags.build(darkRoom: true);
    expect(flags.isLocked, isFalse);
    final locked = flags.withValues(locked: true);
    expect(locked.value, 0x09);
    expect(locked.withValues(playerVisibility: true).isLocked, isTrue);
    expect(locked.withValues(locked: false).value, flags.value);
    expect(JoinFailedReason.fromValue(0x05), JoinFailedReason.roomLocked);
    expect(JoinFailedReason.roomLocked.value, 0x05);
  });

  group('RoomInfo decoding', () {
    const roomId = [1, 2, 3, 4, 5, 6, 7, 8];

    for (final (flags, expected) in const [
      ([0x88], 0x88),
      ([0x00, 0x88], 0x88),
      ([0xab, 0x88], 0xab88),
    ]) {
      test('decodes flags $flags without shifting room fields', () {
        final data = Uint8List.fromList([
          ...flags,
          0x12,
          0x34,
          0x05,
          0x67,
          ...roomId,
        ]);
        final info = RoomInfo.fromBytes(data);
        expect(info.flags, expected);
        expect(info.maxPlayers, 0x1234);
        expect(info.currentId, 0x0567);
        expect(info.roomId, roomId);
        if (flags.length == 1) expect(info.toBytes(), data);
      });
    }

    test('rejects invalid payload lengths', () {
      for (final length in [0, 12, 15]) {
        expect(
          () => RoomInfo.fromBytes(Uint8List(length)),
          throwsFormatException,
        );
      }
    });
  });

  group('Room Encoder', () {
    test("Encode and decode room code", () {
      final code = decodeRoomCode("4312");
      expect(encodeRoomCode(code), "4312");
    });
    test("Encode and decode the same length", () {
      final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final encoded = encodeRoomCode(bytes);
      final decoded = decodeRoomCode(encoded);
      expect(decoded.length, bytes.length);
      for (var i = 0; i < bytes.length; i++) {
        expect(decoded[i], bytes[i]);
      }
    });
  });
}

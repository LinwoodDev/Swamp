import 'dart:typed_data';

import 'package:cryptography_plus/cryptography_plus.dart';
import 'package:swamp_api/swamp_api.dart';
import 'package:test/test.dart';

void main() {
  test('host addresses accept WebSocket URLs and bare host:port pairs', () {
    final server = Uri.parse('wss://example.org:8443/path?space=1');
    for (final prefix in ['', '//', 'wss://', 'swamp+wss://']) {
      expect(
        parseSwampServerAddress('${prefix}example.org:8443/path?space=1'),
        server,
      );
    }
    expect(
      parseSwampServerAddress('127.0.0.1:8080'),
      Uri.parse('wss://127.0.0.1:8080'),
    );
    for (final invalid in [
      '',
      'example.org#room',
      'ws://a:b@example.org',
      'ws://',
      'https://example.org',
      'ws://host:65536',
      'swamp+://host',
    ]) {
      expect(parseSwampServerAddress(invalid), isNull, reason: invalid);
    }
  });

  test(
    'secure connections check the role, cipher key length and room',
    () async {
      final cipher = AesGcm.with128bits();
      final server = Uri.parse('swamp+wss://example.org');
      final invite = server.replace(
        fragment: 'AQID:${encodeRoomCode(Uint8List(16))}',
      );
      Future<SwampConnection> build(Uri uri, SwampRole role) =>
          SwampConnection.buildSecure(uri, cipher, role: role, accessToken: '');
      await expectLater(build(server, .join), throwsFormatException);
      await expectLater(build(invite, .host), throwsFormatException);
      await expectLater(
        build(invite.replace(fragment: 'AQID:AQID'), .join),
        throwsFormatException,
      );

      final client = await build(invite, .join);
      addTearDown(client.close);
      expect(client.server, Uri.parse('wss://example.org'));
      expect(client.accessToken, isNull);
      expect(client.roomId, [1, 2, 3]);
      expect(await client.getSecureAddress(), invite);
    },
  );

  test('tokens retain existing keys and isolate roles and endpoints', () async {
    final values = <String, String>{};
    final storage = SwampTokenStorage(
      read: ({required key}) async => values[key],
      write: ({required key, required value}) async {
        if (value == null) {
          values.remove(key);
        } else {
          values[key] = value;
        }
      },
    );
    final relay = Uri.parse('example.org');
    final link = Uri.parse('swamp+wss://example.org:443/#room:key');
    await storage.host.save(relay, (value: 'token', remember: true));
    expect(
      values.keys.single,
      'swamp/host/75323513714aa0251a924a4f380ef4d0e171a00dc3b88b0a44458dce20eebc5f',
    );
    expect(await storage.host.read(link), 'token');
    expect(await storage.join.read(link), isNull);
    for (final other in [
      link.replace(host: 'elsewhere.org'),
      link.replace(scheme: 'swamp+ws'),
      link.replace(port: 8443),
      link.replace(path: '/relay'),
      link.replace(query: 'space=1'),
    ]) {
      expect(await storage.host.read(other), isNull);
    }
    await storage.host.save(link, (value: 'token', remember: false));
    expect(values, isEmpty);
  });

  test('storage failures are reported without exposing secrets', () async {
    final warnings = <String>[];
    final relay = Uri.parse('wss://example.org');
    final storage = SwampTokenStorage(
      read: ({required key}) async => throw StateError('secret'),
      write: ({required key, required value}) async =>
          throw StateError('secret'),
      onWarning: warnings.add,
    );
    expect(await storage.join.read(relay), isNull);
    expect(
      await storage.join.save(relay, (value: 'secret', remember: true)),
      isFalse,
    );
    expect(warnings, hasLength(2));
    expect(warnings.join(), isNot(contains('secret')));
  });
}

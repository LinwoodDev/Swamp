part of '../connection.dart';

/// The intended use of a Swamp server address or invite.
enum SwampRole { host, join }

bool isSwampAddress(Uri uri) => uri.scheme.startsWith(kSwampSchemePrefix);

/// Resolves an implicit secure WebSocket scheme and strips the Swamp prefix.
Uri normalizeSwampAddress(Uri uri) {
  if (isSwampAddress(uri) &&
      (!uri.hasAuthority ||
          !RawSwampConnection.supportedSchemes.contains(uri.scheme))) {
    throw const FormatException('Invalid Swamp server address.');
  }
  if (!uri.hasAuthority) uri = Uri.parse('wss://$uri');
  if (isSwampAddress(uri)) {
    uri = uri.replace(scheme: uri.scheme.substring(kSwampSchemePrefix.length));
  }
  if (!uri.hasScheme) uri = uri.replace(scheme: 'wss');
  if ((uri.scheme != 'ws' && uri.scheme != 'wss') ||
      uri.host.isEmpty ||
      uri.host.contains('%') ||
      uri.userInfo.isNotEmpty ||
      (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
    throw const FormatException('Invalid Swamp server address.');
  }
  return uri;
}

/// Parses the server address entered by a host. Room invites are rejected.
Uri? parseSwampServerAddress(String value) {
  final raw = value.trim();
  if (raw.isEmpty) return null;
  try {
    final uri = Uri.parse(
      raw.contains('://') || raw.startsWith('//') ? raw : 'wss://$raw',
    );
    return uri.hasFragment ? null : normalizeSwampAddress(uri);
  } on FormatException {
    return null;
  }
}

/// Validates the room ID and encryption key in a secure invite.
({Uint8List room, Uint8List key}) decodeSwampInvite(
  Uri uri, {
  int keyLength = 32,
  String split = kDefaultSwampSplit,
  Uint8List Function(String) roomCodeDecoder = decodeRoomCode,
}) {
  final parts = normalizeSwampAddress(uri).fragment.split(split);
  if (parts.length == 2 && parts.first.isNotEmpty) {
    final room = roomCodeDecoder(parts.first);
    final key = roomCodeDecoder(parts.last);
    if (room.isNotEmpty && key.length == keyLength) {
      return (room: room, key: key);
    }
  }
  throw const FormatException(
    'A secure Swamp invite link is required to join.',
  );
}

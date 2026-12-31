import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'connection.dart';

typedef SwampAccessToken = ({String value, bool remember});

/// Stores tokens separately for hosting and joining at a relay endpoint.
///
/// Supply secure storage callbacks. Passing a null value to `write` deletes
/// the saved token. Storage failures never interrupt a room connection.
final class SwampTokenStorage {
  final Future<String?> Function({required String key}) _read;
  final Future<void> Function({required String key, required String? value})
  _write;
  final void Function(String message)? _onWarning;

  late final host = SwampRoleTokens._(this, SwampRole.host);
  late final join = SwampRoleTokens._(this, SwampRole.join);

  SwampTokenStorage({
    required this._read,
    required this._write,
    this._onWarning,
  });
}

/// The tokens for a single role, shared across rooms on the same endpoint.
final class SwampRoleTokens {
  final SwampTokenStorage _storage;
  final SwampRole _role;

  SwampRoleTokens._(this._storage, this._role);

  String _key(Uri address) {
    final uri = normalizeSwampAddress(address);
    final endpoint = uri.removeFragment().replace(
      port: uri.hasPort ? uri.port : (uri.scheme == 'ws' ? 80 : 443),
      path: uri.path.isEmpty ? '/' : uri.path,
    );
    final identifier = sha256.convert(utf8.encode(endpoint.toString()));
    return 'swamp/${_role.name}/$identifier';
  }

  Future<String?> read(Uri address) async {
    try {
      return await _storage._read(key: _key(address));
    } catch (_) {
      _storage._onWarning?.call('Could not load the saved Swamp access token');
      return null;
    }
  }

  /// Call after admission to remember the token or forget an earlier one.
  Future<bool> save(Uri address, SwampAccessToken token) async {
    try {
      await _storage._write(
        key: _key(address),
        value: token.remember && token.value.isNotEmpty ? token.value : null,
      );
      return true;
    } catch (_) {
      _storage._onWarning?.call(
        'Could not update the saved Swamp access token',
      );
      return false;
    }
  }
}

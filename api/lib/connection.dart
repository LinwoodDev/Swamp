library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography_plus/cryptography_plus.dart';
import 'package:networker/networker.dart';
import 'package:networker_crypto/e2ee.dart';
import 'package:rxdart/rxdart.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'models.dart';

export 'models.dart';

part 'src/address.dart';
part 'src/info.dart';

const kDefaultSwampSplit = ':';
const kSwampSchemePrefix = 'swamp+';

class RawSwampConnection extends NetworkerPipe<Uint8List, RpcNetworkerPacket>
    with
        NetworkerBase<RpcNetworkerPacket>,
        RpcNetworkerPipeMixin,
        NetworkerServerMixin<SwampClientConnectionInfo, RpcNetworkerPacket>,
        NetworkerClientMixin<RpcNetworkerPacket>,
        NamedRpcNetworkerPipe<SwampEvent, SwampCommand> {
  static final List<String> supportedSchemes = List.unmodifiable(const [
    '${kSwampSchemePrefix}ws',
    '${kSwampSchemePrefix}wss',
  ]);
  final StreamController<void> _onOpen = StreamController<void>.broadcast(),
      _onClosed = StreamController<void>.broadcast();
  final Uri server;

  @override
  RpcConfig get config => RpcConfig(channelField: false);

  @override
  Uri get address => server;

  @override
  Channel? get receiverChannel => null;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSubscription;
  Future<void>? _initFuture;
  Future<void>? _rawCloseFuture;
  bool _disposed = false;
  bool _closedNotified = false;

  /// The protocol version this client will use when connecting.
  final int protocolVersion;

  /// Bearer token sent as the first Swamp protocol command.
  ///
  /// This is the recommended authentication mechanism because it works on
  /// native and browser WebSocket clients. Use `wss` in production.
  final String? accessToken;

  @override
  bool get isServer => false;

  RawSwampConnection({
    required Uri server,
    this.protocolVersion = kSwampProtocolVersion,
    this.accessToken,
  }) : server = normalizeSwampAddress(server).removeFragment();

  /// Asks the relay to block or allow new joins. Only the host can do this.
  void setRoomLocked(bool locked) {
    sendNamedFunction(
      SwampCommand.setRoomLocked,
      Uint8List.fromList([locked ? 1 : 0]),
    );
  }

  /// Requests that the relay remove a room-local player. Only the host can
  /// remove players.
  void kickPlayer(Channel player) {
    RangeError.checkValueInInterval(player, 1, 0xffff, 'player');
    sendNamedFunction(
      SwampCommand.kickPlayer,
      Uint8List.fromList([player >> 8, player & 0xff]),
    );
  }

  @override
  Future<void> close() {
    final pending = _rawCloseFuture;
    if (pending != null) return pending;
    _disposed = true;
    final parentClose = super.close();
    return _rawCloseFuture = _closeRaw(parentClose);
  }

  Future<void> _closeRaw(Future<void> parentClose) async {
    final channel = _channel;
    _channel = null;
    try {
      await channel?.sink.close();
      await _channelSubscription?.cancel();
      _channelSubscription = null;
      await parentClose;
    } finally {
      _notifyClosed();
      await _onOpen.close();
      await _onClosed.close();
      dispose();
    }
  }

  @override
  Future<void> init() {
    if (_disposed) {
      return Future.error(StateError('Connection is closed'));
    }
    if (isOpen) return Future.value();
    return _initFuture ??= _init().whenComplete(() => _initFuture = null);
  }

  Future<void> _init() async {
    await _channelSubscription?.cancel();
    _closedNotified = false;
    // Room codes and keys are invite metadata. A browser WebSocket cannot
    // connect to a URL with a fragment, even if the fragment is empty.
    final channel = _channel = WebSocketChannel.connect(
      server,
      protocols: [swampSubprotocol(protocolVersion)],
    );
    _channelSubscription = channel.stream.listen(
      (event) {
        if (event is String) {
          event = Uint8List.fromList(event.codeUnits);
        }
        onMessage(event);
      },
      onDone: () {
        _channel = null;
        _notifyClosed();
      },
      onError: (error) {
        _channel = null;
        _notifyClosed(error);
      },
    );
    try {
      await channel.ready;
      final token = accessToken;
      if (token != null) await _authenticate(token);
      _onOpen.add(null);
    } catch (_) {
      _channel = null;
      await channel.sink.close();
      rethrow;
    }
  }

  Future<void> _authenticate(String token) async {
    final result = Completer<void>();
    final authenticated = registerNamedFunction(SwampEvent.authenticated).read
        .listen((_) {
          if (!result.isCompleted) result.complete();
        });
    final failed = registerNamedFunction(SwampEvent.authenticationFailed).read
        .listen((_) {
          if (!result.isCompleted) {
            result.completeError(const SwampAuthenticationException());
          }
        });
    final closed = onClosed.listen((_) {
      if (!result.isCompleted) {
        result.completeError(
          const SwampAuthenticationException(
            'Connection closed before authentication',
          ),
        );
      }
    });
    try {
      await sendMessage(
        RpcNetworkerPacket.named(
          name: SwampCommand.authenticate,
          data: Uint8List.fromList(utf8.encode(token)),
        ),
      );
      await result.future;
    } finally {
      await authenticated.cancel();
      await failed.cancel();
      await closed.cancel();
    }
  }

  void _notifyClosed([Object? error]) {
    if (_closedNotified || _onClosed.isClosed) return;
    _closedNotified = true;
    if (error == null) {
      _onClosed.add(null);
    } else {
      _onClosed.addError(error);
    }
  }

  @override
  Future<void> onMessage(
    Uint8List data, [
    Channel channel = kAnyChannel,
  ]) async {
    await super.onMessage(data, channel);
    runFunction(decode(data), channel: kAuthorityChannel);
  }

  @override
  bool get isClosed => _channel == null || _channel?.closeCode != null;

  @override
  Stream<void> get onClosed => _onClosed.stream;

  @override
  Stream<void> get onOpen => _onOpen.stream;

  @override
  void sendPacket(Uint8List data, Channel channel) => _channel?.sink.add(data);
}

/// Thrown when the server rejects protocol-level authentication.
final class SwampAuthenticationException implements Exception {
  final String message;

  const SwampAuthenticationException([
    this.message = 'Swamp authentication failed',
  ]);

  @override
  String toString() => 'SwampAuthenticationException: $message';
}

class SwampConnection extends RawSwampConnection {
  final StreamController<void> _onWelcome = StreamController<void>.broadcast();
  final BehaviorSubject<RoomInfo> _onRoomInfo = BehaviorSubject();
  final String Function(Uint8List) roomCodeEncoder;
  final Uint8List Function(String) roomCodeDecoder;
  final Uint8List? roomId;
  final E2EENetworkerPipe? e2eePipe;
  final RawNetworkerPipe messagePipe;
  final String split;
  final RoomFlags flags;
  KickReason? _kickReason;
  Uint8List? _kickMessage;
  Future<void>? _swampCloseFuture;

  KickReason? get kickReason => _kickReason;
  Uint8List? get kickMessage => _kickMessage;

  @override
  bool get isServer => roomInfo?.currentId == kAuthorityChannel;

  @override
  Uri get address {
    final id = roomInfo?.roomId ?? roomId;
    return server.replace(fragment: id == null ? null : roomCodeEncoder(id));
  }

  Future<Uri> getSecureAddress() async {
    if (e2eePipe == null) return address;
    final id = roomInfo?.roomId ?? roomId;
    if (id == null) return server;
    final key = await e2eePipe!.secretKey.extractBytes();
    return server.replace(
      fragment:
          '${roomCodeEncoder(id)}$split${roomCodeEncoder(Uint8List.fromList(key))}',
      scheme: '$kSwampSchemePrefix${server.scheme}',
    );
  }

  Stream<KickReason> get onKicked =>
      registerNamedFunction(SwampEvent.kicked).read
          .map((packet) => KickReason.fromValue(packet.data[0]));

  Stream<JoinFailedReason> get onJoinFailed =>
      registerNamedFunction(SwampEvent.roomJoinFailed).read
          .map((packet) => JoinFailedReason.fromValue(packet.data[0]));

  Stream<CreationFailedReason> get onCreationFailed =>
      registerNamedFunction(SwampEvent.roomCreationFailed).read
          .map((packet) => CreationFailedReason.fromValue(packet.data[0]));

  Stream<RoomInfo> get onRoomInfo => _onRoomInfo.stream;

  RoomInfo? get roomInfo => _onRoomInfo.valueOrNull;

  Stream<void> get onWelcome => _onWelcome.stream;

  SwampConnection({
    required super.server,
    super.protocolVersion,
    super.accessToken,
    this.roomId,
    this.roomCodeEncoder = encodeRoomCode,
    this.roomCodeDecoder = decodeRoomCode,
    this.e2eePipe,
    this.split = kDefaultSwampSplit,
    this.flags = const RoomFlags(),
  }) : messagePipe = SimpleNetworkerPipe() {
    final channelPipe = InternalChannelPipe(bytes: 2, channel: kAnyChannel);
    if (e2eePipe != null) {
      registerNamedFunction(SwampEvent.message)
          .connect(channelPipe..connect(e2eePipe!..connect(messagePipe)));
    } else {
      registerNamedFunction(SwampEvent.message)
          .connect(channelPipe..connect(messagePipe));
    }
    _initFunctions();
  }

  factory SwampConnection.build(
    Uri address, {
    String split = kDefaultSwampSplit,
    String Function(Uint8List)? roomCodeEncoder,
    Uint8List Function(String)? roomCodeDecoder,
    RoomFlags flags = const RoomFlags(),
    int protocolVersion = kSwampProtocolVersion,
    String? accessToken,
  }) {
    roomCodeDecoder ??= decodeRoomCode;
    final roomId = address.hasFragment
        ? roomCodeDecoder(address.fragment)
        : null;
    return SwampConnection(
      server: address,
      roomId: roomId,
      roomCodeEncoder: roomCodeEncoder ?? encodeRoomCode,
      roomCodeDecoder: roomCodeDecoder,
      split: split,
      flags: flags,
      protocolVersion: protocolVersion,
      accessToken: accessToken,
    );
  }

  @override
  Future<void> close() {
    final pending = _swampCloseFuture;
    if (pending != null) return pending;
    final parentClose = super.close();
    return _swampCloseFuture = _closeSwamp(parentClose);
  }

  Future<void> _closeSwamp(Future<void> parentClose) async {
    try {
      await parentClose;
    } finally {
      await _onWelcome.close();
      await _onRoomInfo.close();
    }
  }

  /// Creates an encrypted room connection from a server address or invite.
  ///
  /// Pass [role] to reject an invite when hosting or a bare server when
  /// joining. Without it the presence of a fragment determines the role.
  static Future<SwampConnection> buildSecure(
    Uri address,
    Cipher cipher, {
    SwampRole? role,
    String Function(Uint8List) roomCodeEncoder = encodeRoomCode,
    Uint8List Function(String) roomCodeDecoder = decodeRoomCode,
    String split = kDefaultSwampSplit,
    RoomFlags flags = const RoomFlags(),
    int protocolVersion = kSwampProtocolVersion,
    String? accessToken,
  }) async {
    if (role == SwampRole.host && address.hasFragment) {
      throw const FormatException(
        'Enter a Swamp server address without a room.',
      );
    }
    final invite = role == SwampRole.join || address.hasFragment
        ? decodeSwampInvite(
            address,
            split: split,
            roomCodeDecoder: roomCodeDecoder,
            keyLength: cipher.secretKeyLength,
          )
        : null;
    final key = invite == null
        ? await cipher.newSecretKey()
        : await cipher.newSecretKeyFromBytes(invite.key);
    return SwampConnection(
      server: address,
      roomId: invite?.room,
      roomCodeEncoder: roomCodeEncoder,
      roomCodeDecoder: roomCodeDecoder,
      e2eePipe: E2EENetworkerPipe(cipher: cipher, secretKey: key),
      flags: flags,
      split: split,
      protocolVersion: protocolVersion,
      accessToken: accessToken?.isEmpty == true ? null : accessToken,
    );
  }

  /// Connects and waits for room admission, including guest authentication.
  ///
  /// [init] alone completes as soon as the room request has been sent.
  Future<RoomInfo> initRoom() async {
    // Listen before sending. A server may reject a guest immediately before
    // closing the socket, even though no authenticate command was sent.
    final admission = Rx.merge<RoomInfo>([
      onRoomInfo,
      read
          .where(
            (p) => p.data.function == SwampEvent.authenticationFailed.index,
          )
          .map((_) => throw const SwampAuthenticationException()),
      onCreationFailed.map(
        (reason) =>
            throw StateError('Swamp room creation failed: ${reason.name}'),
      ),
      onJoinFailed.map(
        (reason) => throw StateError('Swamp room join failed: ${reason.name}'),
      ),
      onClosed.map((_) => throw StateError('The Swamp connection was closed.')),
    ]).first;
    await Future.wait([admission, init()], eagerError: true);
    final info = await admission;
    if (isClosed || isServer != (roomId == null)) {
      throw StateError('Could not establish the Swamp room.');
    }
    return info;
  }

  @override
  Future<void> init() async {
    await super.init();
    _kickMessage = null;
    _kickReason = null;
    return _sendRequest();
  }

  Future<void> _sendRequest() {
    if (roomId == null) {
      final data = Uint8List.fromList([flags.value]);
      return sendMessage(
        RpcNetworkerPacket.named(name: SwampCommand.createRoom, data: data),
      );
    } else {
      return sendMessage(
        RpcNetworkerPacket.named(name: SwampCommand.joinRoom, data: roomId!),
      );
    }
  }

  void _initFunctions() {
    registerNamedFunction(SwampEvent.roomInfo).read.listen((packet) {
      _onRoomInfo.add(RoomInfo.fromBytes(packet.data));
    });
    registerNamedFunction(SwampEvent.welcome).read.listen((packet) {
      _onWelcome.add(null);
    });
    registerNamedFunction(SwampEvent.kicked).read.listen((packet) {
      try {
        final data = packet.data;
        _kickReason = KickReason.fromValue(data[0]);
        if (data.length > 1) {
          _kickMessage = data.sublist(1);
        } else {
          _kickMessage = null;
        }
      } catch (e) {
        _kickReason = null;
        _kickMessage = null;
      }
      close();
    });
    registerNamedFunction(SwampEvent.roomJoinFailed).read
        .listen((packet) => close());
    registerNamedFunction(SwampEvent.roomCreationFailed).read
        .listen((packet) => close());
    registerNamedFunction(SwampEvent.playerJoined).read.listen((packet) {
      final data = packet.data;
      if (data.length < 2) return;
      final playerId = data[0] << 8 | data[1];
      addClientConnection(SwampClientConnectionInfo(this, playerId), playerId);
    });
    registerNamedFunction(SwampEvent.playerLeft).read.listen((packet) {
      final data = packet.data;
      if (data.length < 2) return;
      final playerId = data[0] << 8 | data[1];
      removeConnection(playerId).ignore();
    });
    registerNamedFunction(SwampEvent.playerList).read.listen((packet) {
      final data = packet.data;
      if (data.length < 2) return;
      final count = data[0] << 8 | data[1];
      final expectedLength = 2 + count * 2;
      if (data.length < expectedLength) return;
      final playerIds = <Channel>{};
      for (var i = 2; i < expectedLength; i += 2) {
        playerIds.add(data[i] << 8 | data[i + 1]);
      }
      for (final id in playerIds) {
        if (clientConnections.contains(id)) continue;
        addClientConnection(SwampClientConnectionInfo(this, id), id);
      }
      for (final id in clientConnections) {
        if (playerIds.contains(id)) continue;
        removeConnection(id).ignore();
      }
    });
  }
}

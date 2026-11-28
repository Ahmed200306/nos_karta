import 'dart:async';
import 'dart:convert';
import 'dart:io';

class DiscoveredRoom {
  final String roomName;
  final String hostName;
  final String ip;
  final int port;
  final int playerCount;
  final String phase;
  DateTime lastSeen;

  DiscoveredRoom({
    required this.roomName,
    required this.hostName,
    required this.ip,
    required this.port,
    required this.playerCount,
    required this.phase,
    required this.lastSeen,
  });

  String get key => '$ip:$port';
}

class LanDiscoveryService {
  static const int udpPort = 45454;

  RawDatagramSocket? _broadcastSocket;
  Timer? _broadcastTimer;

  RawDatagramSocket? _listenSocket;
  Timer? _cleanupTimer;
  final Map<String, DiscoveredRoom> _rooms = {};
  final StreamController<List<DiscoveredRoom>> _roomsController =
      StreamController<List<DiscoveredRoom>>.broadcast();

  Stream<List<DiscoveredRoom>> get roomsStream => _roomsController.stream;

  /// استخراج عنوان IP المحلي للجهاز على شبكة Wi-Fi أو Hotspot
  static Future<String> getLocalIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallbackIp;
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('127.')) continue;
          // أولوية لشبكات Wi-Fi و Hotspot المعتادة
          if (name.contains('wlan') ||
              name.contains('ap') ||
              name.contains('en') ||
              ip.startsWith('192.168.')) {
            return ip;
          }
          fallbackIp ??= ip;
        }
      }
      return fallbackIp ?? '192.168.43.1';
    } catch (_) {
      return '192.168.43.1';
    }
  }

  /// بدء بث وجود الغرفة على الشبكة المحلية كل 1.5 ثانية (للمضيف فقط)
  Future<void> startBroadcasting({
    required String Function() payloadBuilder,
  }) async {
    stopBroadcasting();
    try {
      _broadcastSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
      );
      _broadcastSocket!.broadcastEnabled = true;

      void sendPacket() {
        try {
          final data = utf8.encode(payloadBuilder());
          _broadcastSocket?.send(
            data,
            InternetAddress('255.255.255.255'),
            udpPort,
          );
        } catch (_) {}
      }

      sendPacket();
      _broadcastTimer = Timer.periodic(
        const Duration(milliseconds: 1500),
        (_) => sendPacket(),
      );
    } catch (_) {}
  }

  void stopBroadcasting() {
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _broadcastSocket?.close();
    _broadcastSocket = null;
  }

  /// الاستماع لبث الغرف المتاحة على الشبكة المحلية (للاعبي أندرويد)
  Future<void> startListening() async {
    stopListening();
    _rooms.clear();
    try {
      _listenSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        udpPort,
        reuseAddress: true,
      );
      _listenSocket!.broadcastEnabled = true;
      _listenSocket!.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = _listenSocket?.receive();
          if (dg == null) return;
          try {
            final msg = utf8.decode(dg.data);
            final json = jsonDecode(msg) as Map<String, dynamic>;
            if (json['app'] != 'nos_karta') return;
            final ip = (json['ip'] as String?) ?? dg.address.address;
            final port = (json['port'] as int?) ?? 8080;
            final room = DiscoveredRoom(
              roomName: (json['roomName'] as String?) ?? 'غرفة نص كارطة',
              hostName: (json['hostName'] as String?) ?? 'المضيف',
              ip: ip,
              port: port,
              playerCount: (json['playerCount'] as int?) ?? 1,
              phase: (json['phase'] as String?) ?? 'lobby',
              lastSeen: DateTime.now(),
            );
            _rooms[room.key] = room;
            _emitRooms();
          } catch (_) {}
        }
      });

      _cleanupTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        final now = DateTime.now();
        final before = _rooms.length;
        _rooms.removeWhere(
          (_, r) => now.difference(r.lastSeen).inSeconds > 5,
        );
        if (_rooms.length != before) {
          _emitRooms();
        }
      });
    } catch (_) {}
  }

  void _emitRooms() {
    if (!_roomsController.isClosed) {
      _roomsController.add(_rooms.values.toList());
    }
  }

  void stopListening() {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    _listenSocket?.close();
    _listenSocket = null;
  }

  void dispose() {
    stopBroadcasting();
    stopListening();
    _roomsController.close();
  }
}

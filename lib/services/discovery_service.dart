import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../core/constants/app_constants.dart';

/// Сервис обнаружения устройств в локальной сети через UDP broadcast.
class DiscoveryService {
  RawDatagramSocket? _socket;
  final _discoveredController = StreamController<DiscoveryInfo>.broadcast();

  Stream<DiscoveryInfo> get discoveredStream => _discoveredController.stream;

  /// Запускает UDP-ответчик, чтобы ученики могли найти занятие в локальной сети.
  Future<void> startTeacherResponder({
    required String teacherId,
    required String teacherName,
    required int serverPort,
  }) async {
    stop();
    _socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      AppConstants.discoveryBroadcastPort,
    );
    _socket!.broadcastEnabled = true;
    _socket!.listen((event) {
      if (event == RawSocketEvent.read) {
        final datagram = _socket!.receive();
        if (datagram == null) return;
        final message = utf8.decode(datagram.data);
        if (message == AppConstants.discoveryMessage) {
          final response = jsonEncode({
            'type': 'REMOTE_CLASS_DISCOVERY_RESPONSE',
            'teacherId': teacherId,
            'teacherName': teacherName,
            'port': serverPort,
          });
          _socket!.send(utf8.encode(response), datagram.address, datagram.port);
        }
      }
    });
  }

  /// Отправляет UDP broadcast и собирает ответы учителей.
  Future<List<DiscoveryInfo>> discoverTeachers({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final found = <DiscoveryInfo>[];
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram == null) return;

      try {
        final json =
            jsonDecode(utf8.decode(datagram.data)) as Map<String, dynamic>;
        if (json['type'] != 'REMOTE_CLASS_DISCOVERY_RESPONSE') return;

        final info = DiscoveryInfo(
          id: json['teacherId'] as String? ?? datagram.address.address,
          name: json['teacherName'] as String? ?? 'Преподаватель',
          ip: datagram.address.address,
          port: json['port'] as int? ?? AppConstants.defaultServerPort,
        );
        if (!found.any((item) => item.id == info.id && item.ip == info.ip)) {
          found.add(info);
          _discoveredController.add(info);
        }
      } catch (_) {
        // ignore malformed discovery responses
      }
    });

    final data = utf8.encode(AppConstants.discoveryMessage);
    socket.send(
      data,
      InternetAddress('255.255.255.255'),
      AppConstants.discoveryBroadcastPort,
    );
    await Future<void>.delayed(timeout);
    socket.close();
    return found;
  }

  /// Отправляет UDP broadcast для поиска серверов (используется учеником).
  Future<void> sendDiscoveryBroadcast() async {
    await discoverTeachers();
  }

  void stop() {
    _socket?.close();
    _socket = null;
  }

  void dispose() {
    stop();
    _discoveredController.close();
  }
}

class DiscoveryInfo {
  final String id;
  final String name;
  final String ip;
  final int port;

  const DiscoveryInfo({
    required this.id,
    required this.name,
    required this.ip,
    required this.port,
  });
}

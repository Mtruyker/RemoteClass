import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/models/message.dart';

/// Сервис сетевого взаимодействия.
/// Поддерживает режим сервера (учитель) и клиента (ученик).
class NetworkService {
  ServerSocket? _serverSocket;
  final Map<String, Socket> _clientSockets = {};
  Socket? _teacherSocket;
  final _messageController = StreamController<NetworkMessage>.broadcast();
  final _disconnectController = StreamController<String>.broadcast();

  Stream<NetworkMessage> get messageStream => _messageController.stream;
  Stream<String> get disconnectStream => _disconnectController.stream;

  // --- Сервер (учитель) ---

  Future<void> startServer(int port) async {
    _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    _serverSocket!.listen((socket) {
      final clientId = '${socket.remoteAddress.address}:${socket.remotePort}';
      _clientSockets[clientId] = socket;

      socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) => _handleLine(
              line,
              clientId,
              socket.remoteAddress.address,
              socket.remotePort,
            ),
            onDone: () => _removeClient(clientId),
            onError: (_) => _removeClient(clientId),
          );
    });
  }

  void stopServer() {
    for (final socket in _clientSockets.values) {
      socket.destroy();
    }
    _clientSockets.clear();
    _serverSocket?.close();
    _serverSocket = null;
  }

  void broadcast(RemoteMessage message) {
    final bytes = _encodeMessage(message);
    for (final socket in _clientSockets.values) {
      socket.add(bytes);
    }
  }

  void sendTo(String clientId, RemoteMessage message) {
    final socket = _clientSockets[clientId];
    if (socket == null) return;
    socket.add(_encodeMessage(message));
  }

  // --- Клиент (ученик) ---

  Future<void> connectToTeacher(String ip, int port) async {
    final socket = await Socket.connect(ip, port);
    _teacherSocket = socket;
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) => _handleLine(
            line,
            'teacher',
            socket.remoteAddress.address,
            socket.remotePort,
          ),
          onDone: () => _removeTeacher(socket),
          onError: (_) => _removeTeacher(socket),
        );
  }

  void sendToTeacher(RemoteMessage message) {
    if (_teacherSocket == null) return;
    _teacherSocket!.add(_encodeMessage(message));
  }

  void disconnect() {
    _teacherSocket?.destroy();
    _teacherSocket = null;
  }

  // --- Общее ---

  List<int> _encodeMessage(RemoteMessage message) {
    return utf8.encode('${jsonEncode(message.toJson())}\n');
  }

  void _handleLine(
    String line,
    String connectionId,
    String ipAddress,
    int port,
  ) {
    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      final message = RemoteMessage.fromJson(json);
      _messageController.add(
        NetworkMessage(
          connectionId: connectionId,
          ipAddress: ipAddress,
          port: port,
          message: message,
        ),
      );
    } catch (_) {
      // ignore malformed data
    }
  }

  void _removeClient(String clientId) {
    _clientSockets.remove(clientId);
    _disconnectController.add(clientId);
  }

  void _removeTeacher(Socket socket) {
    if (!identical(_teacherSocket, socket)) return;
    _teacherSocket = null;
    _disconnectController.add('teacher');
  }

  void dispose() {
    stopServer();
    disconnect();
    _messageController.close();
    _disconnectController.close();
  }
}

class NetworkMessage {
  final String connectionId;
  final String ipAddress;
  final int port;
  final RemoteMessage message;

  const NetworkMessage({
    required this.connectionId,
    required this.ipAddress,
    required this.port,
    required this.message,
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/models/message.dart';

typedef FileTransferProgressCallback =
    void Function(String fileName, int transferredBytes, int totalBytes);
typedef FileTransferCompleteCallback =
    void Function(String fileName, String savedPath);
typedef FileTransferErrorCallback = void Function(String error);

class FileTransferService {
  FileTransferService({this.onProgress, this.onComplete, this.onError});

  final FileTransferProgressCallback? onProgress;
  final FileTransferCompleteCallback? onComplete;
  final FileTransferErrorCallback? onError;

  static const int _chunkSize = 65536; // 64 KB per chunk

  String? _currentDownloadPath;

  Future<void> sendFile(
    String filePath,
    void Function(RemoteMessage) sendMessage,
  ) async {
    final file = File(filePath);
    if (!await file.exists()) {
      onError?.call('File not found: $filePath');
      return;
    }

    final fileName = p.basename(filePath);
    final totalBytes = await file.length();
    final totalChunks = (totalBytes / _chunkSize).ceil();

    sendMessage(
      RemoteMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: MessageType.fileTransfer,
        senderId: 'teacher',
        payload: {
          'fileName': fileName,
          'totalBytes': totalBytes,
          'totalChunks': totalChunks,
          'chunkSize': _chunkSize,
        },
        timestamp: DateTime.now(),
      ),
    );

    int sentBytes = 0;
    int chunkIndex = 0;
    final stream = file.openRead();

    await for (final chunk in stream) {
      final base64Chunk = base64Encode(chunk);
      sendMessage(
        RemoteMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          type: MessageType.fileTransferData,
          senderId: 'teacher',
          payload: {
            'fileName': fileName,
            'chunkIndex': chunkIndex,
            'totalChunks': totalChunks,
            'data': base64Chunk,
          },
          timestamp: DateTime.now(),
        ),
      );

      sentBytes += chunk.length;
      chunkIndex++;
      onProgress?.call(fileName, sentBytes, totalBytes);
    }
  }

  void handleFileTransferStart(RemoteMessage message) {
    final rawFileName = message.payload['fileName'] as String? ?? 'unknown';
    final fileName = p.basename(rawFileName);
    final totalBytes = message.payload['totalBytes'] as int? ?? 0;

    final downloadsDir = Directory.systemTemp;
    final savedPath = p.join(downloadsDir.path, 'remote_class_downloads');
    Directory(savedPath).createSync(recursive: true);
    _currentDownloadPath = p.join(savedPath, fileName);
    final outputFile = File(_currentDownloadPath!);
    if (outputFile.existsSync()) {
      outputFile.deleteSync();
    }

    onProgress?.call(fileName, 0, totalBytes);
  }

  void handleFileTransferData(RemoteMessage message) {
    final fileName = message.payload['fileName'] as String? ?? '';
    final chunkIndex = message.payload['chunkIndex'] as int? ?? 0;
    final totalChunks = message.payload['totalChunks'] as int? ?? 1;
    final base64Data = message.payload['data'] as String? ?? '';

    if (_currentDownloadPath == null) return;

    try {
      final data = base64Decode(base64Data);
      final raf = File(_currentDownloadPath!).openSync(mode: FileMode.append);
      raf.writeFromSync(data);
      raf.closeSync();

      onProgress?.call(fileName, chunkIndex + 1, totalChunks);
    } catch (e) {
      onError?.call('Failed to write chunk: $e');
    }
  }

  void handleFileTransferComplete() {
    final path = _currentDownloadPath;
    if (path != null) {
      final fileName = p.basename(path);
      onComplete?.call(fileName, path);
    }
    _currentDownloadPath = null;
  }

  void cancelTransfer() {
    final path = _currentDownloadPath;
    if (path != null) {
      try {
        File(path).deleteSync();
      } catch (_) {}
    }
    _currentDownloadPath = null;
  }
}

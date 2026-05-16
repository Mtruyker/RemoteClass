import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:path/path.dart' as p;
import 'package:screen_capturer/screen_capturer.dart';

/// Сервис захвата и подготовки кадров экрана для передачи по сети.
class ScreenCaptureService {
  static const int defaultMaxWidth = 800;
  static const int defaultJpegQuality = 45;

  final _frameController = StreamController<Uint8List>.broadcast();

  Stream<Uint8List> get frameStream => _frameController.stream;

  Timer? _timer;
  bool _isCapturing = false;
  int _maxWidth = defaultMaxWidth;
  int _jpegQuality = defaultJpegQuality;
  int? _lastFrameHash;
  late final String _windowsFramePath = p.join(
    Directory.systemTemp.path,
    'remote_class_screen_frame_$pid.png',
  );

  Future<void> start({
    Duration interval = const Duration(milliseconds: 500),
    int maxWidth = defaultMaxWidth,
    int jpegQuality = defaultJpegQuality,
  }) async {
    _maxWidth = maxWidth;
    _jpegQuality = jpegQuality.clamp(1, 100);
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => _capture());
    await _capture();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _lastFrameHash = null;
  }

  Future<void> _capture() async {
    if (_isCapturing) return;
    _isCapturing = true;

    try {
      final sourceBytes = Platform.isWindows
          ? await _captureWindowsScreen()
          : await _captureSystemScreen();
      if (sourceBytes == null || sourceBytes.isEmpty) return;

      final optimizedFrame = _optimizeFrame(sourceBytes);
      final frameHash = Object.hashAll(optimizedFrame);
      if (frameHash == _lastFrameHash) return;
      _lastFrameHash = frameHash;
      _frameController.add(optimizedFrame);
    } catch (_) {
      // ignore capture errors
    } finally {
      _isCapturing = false;
    }
  }

  Future<Uint8List?> _captureWindowsScreen() async {
    final frameFile = File(_windowsFramePath);
    await ScreenCapturerPlatform.instance.captureScreen(
      imagePath: frameFile.path,
    );
    if (!await frameFile.exists()) return null;
    return frameFile.readAsBytes();
  }

  Future<Uint8List?> _captureSystemScreen() async {
    final capturedData = await ScreenCapturer.instance.capture(
      mode: CaptureMode.screen,
      copyToClipboard: false,
    );
    return capturedData?.imageBytes;
  }

  Uint8List _optimizeFrame(Uint8List sourceBytes) {
    try {
      final decoded = image.decodeImage(sourceBytes);
      if (decoded == null) return sourceBytes;

      final resized = decoded.width > _maxWidth
          ? image.copyResize(
              decoded,
              width: _maxWidth,
              interpolation: image.Interpolation.average,
            )
          : decoded;

      return Uint8List.fromList(
        image.encodeJpg(resized, quality: _jpegQuality),
      );
    } catch (_) {
      return sourceBytes;
    }
  }

  void dispose() {
    stop();
    if (Platform.isWindows) {
      File(_windowsFramePath).delete().ignore();
    }
    _frameController.close();
  }
}

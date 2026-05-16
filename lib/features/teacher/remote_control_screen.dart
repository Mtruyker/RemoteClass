import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/models/device.dart';
import 'cubit/teacher_cubit.dart';

class RemoteControlScreen extends StatelessWidget {
  final String deviceId;

  const RemoteControlScreen({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TeacherCubit, TeacherState>(
      buildWhen: (previous, current) =>
          previous.devices != current.devices ||
          previous.selectedDeviceId != current.selectedDeviceId ||
          previous.statusMessage != current.statusMessage,
      builder: (context, state) {
        final device = state.devices
            .where((item) => item.id == deviceId)
            .cast<Device?>()
            .firstWhere((item) => item != null, orElse: () => null);

        if (device == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Remote View')),
            body: const Center(child: Text('Компьютер больше не подключен')),
          );
        }

        final cubit = context.read<TeacherCubit>();

        return Scaffold(
          appBar: AppBar(
            title: Text('Remote View: ${device.name}'),
            actions: [
              TextButton.icon(
                icon: Icon(device.isLocked ? Icons.lock_open : Icons.lock),
                label: Text(
                  device.isLocked ? 'Разблокировать' : 'Заблокировать',
                ),
                onPressed: () => device.isLocked
                    ? cubit.unlockDevice(device.id)
                    : cubit.lockDevice(device.id),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              _DeviceStatusBar(device: device),
              Expanded(
                child: Container(
                  color: Colors.black,
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: _LiveScreenView(
                      deviceId: device.id,
                      isLocked: device.isLocked,
                    ),
                  ),
                ),
              ),
              _RemoteActionBar(device: device),
            ],
          ),
        );
      },
    );
  }
}

class _LiveScreenView extends StatelessWidget {
  final String deviceId;
  final bool isLocked;

  const _LiveScreenView({required this.deviceId, required this.isLocked});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RTCVideoRenderer>(
      future: context.read<TeacherCubit>().getRenderer(deviceId),
      builder: (context, snapshot) {
        final renderer = snapshot.data;
        if (renderer == null) {
          return const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.desktop_windows_outlined,
                size: 96,
                color: Colors.white30,
              ),
              SizedBox(height: 16),
              Text(
                'Ожидание первого кадра экрана...',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          );
        }

        try {
          return _RemoteInputSurface(
            deviceId: deviceId,
            renderer: renderer,
            child: Stack(
              alignment: Alignment.center,
              children: [
                InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4,
                  child: RTCVideoView(
                    renderer,
                    objectFit:
                        RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
                    placeholderBuilder: (_) => const _WaitingForVideoView(),
                  ),
                ),
                if (isLocked)
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black45,
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lock, color: Colors.white),
                                SizedBox(width: 8),
                                Text(
                                  'Экран заблокирован',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                const Positioned(left: 12, bottom: 12, child: _InputHint()),
              ],
            ),
          );
        } catch (_) {
          return const _FrameErrorView();
        }
      },
    );
  }
}

class _WaitingForVideoView extends StatelessWidget {
  const _WaitingForVideoView();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.desktop_windows_outlined, size: 96, color: Colors.white30),
        SizedBox(height: 16),
        Text(
          'РћР¶РёРґР°РЅРёРµ WebRTC-РІРёРґРµРѕ...',
          style: TextStyle(color: Colors.white70),
        ),
      ],
    );
  }
}

class _RemoteInputSurface extends StatelessWidget {
  final String deviceId;
  final RTCVideoRenderer renderer;
  final Widget child;

  const _RemoteInputSurface({
    required this.deviceId,
    required this.renderer,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return _ResolvedRemoteInputSurface(
      deviceId: deviceId,
      renderer: renderer,
      child: child,
    );
  }
}

class _ResolvedRemoteInputSurface extends StatefulWidget {
  final String deviceId;
  final RTCVideoRenderer renderer;
  final Widget child;

  const _ResolvedRemoteInputSurface({
    required this.deviceId,
    required this.renderer,
    required this.child,
  });

  @override
  State<_ResolvedRemoteInputSurface> createState() =>
      _ResolvedRemoteInputSurfaceState();
}

class _ResolvedRemoteInputSurfaceState
    extends State<_ResolvedRemoteInputSurface> {
  Size? _frameSize;
  Offset _lastPointerPosition = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.renderer.onResize = _resolveFrameSize;
    _resolveFrameSize();
  }

  @override
  void didUpdateWidget(_ResolvedRemoteInputSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.renderer, widget.renderer)) {
      if (identical(oldWidget.renderer.onResize, _resolveFrameSize)) {
        oldWidget.renderer.onResize = null;
      }
      widget.renderer.onResize = _resolveFrameSize;
      _resolveFrameSize();
    }
  }

  @override
  void dispose() {
    if (identical(widget.renderer.onResize, _resolveFrameSize)) {
      widget.renderer.onResize = null;
    }
    super.dispose();
  }

  void _resolveFrameSize() {
    final width = widget.renderer.videoWidth;
    final height = widget.renderer.videoHeight;
    if (width <= 0 || height <= 0) return;

    final nextSize = Size(width.toDouble(), height.toDouble());
    if (_frameSize == nextSize) return;
    if (mounted) {
      setState(() => _frameSize = nextSize);
    } else {
      _frameSize = nextSize;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TeacherCubit>();

    return LayoutBuilder(
      builder: (context, constraints) {
        Rect imageRect() {
          final width = constraints.maxWidth <= 0 ? 1.0 : constraints.maxWidth;
          final height = constraints.maxHeight <= 0
              ? 1.0
              : constraints.maxHeight;
          final frameSize = _frameSize;
          if (frameSize == null ||
              frameSize.width <= 0 ||
              frameSize.height <= 0) {
            return Offset.zero & Size(width, height);
          }

          final containerAspect = width / height;
          final frameAspect = frameSize.width / frameSize.height;
          if (containerAspect > frameAspect) {
            final fittedHeight = height;
            final fittedWidth = fittedHeight * frameAspect;
            return Rect.fromLTWH(
              (width - fittedWidth) / 2,
              0,
              fittedWidth,
              fittedHeight,
            );
          }

          final fittedWidth = width;
          final fittedHeight = fittedWidth / frameAspect;
          return Rect.fromLTWH(
            0,
            (height - fittedHeight) / 2,
            fittedWidth,
            fittedHeight,
          );
        }

        Offset normalize(Offset localPosition) {
          final rect = imageRect();
          return Offset(
            ((localPosition.dx - rect.left) / rect.width).clamp(0.0, 1.0),
            ((localPosition.dy - rect.top) / rect.height).clamp(0.0, 1.0),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) {
            final position = normalize(details.localPosition);
            _lastPointerPosition = position;
            cubit.sendMouseEvent(
              widget.deviceId,
              action: 'down',
              x: position.dx,
              y: position.dy,
            );
          },
          onTapDown: (details) {
            final position = normalize(details.localPosition);
            _lastPointerPosition = position;
            cubit.sendMouseEvent(
              widget.deviceId,
              action: 'click',
              x: position.dx,
              y: position.dy,
            );
          },
          onSecondaryTapDown: (details) {
            final position = normalize(details.localPosition);
            _lastPointerPosition = position;
            cubit.sendMouseEvent(
              widget.deviceId,
              action: 'click',
              x: position.dx,
              y: position.dy,
              button: 'right',
            );
          },
          onPanUpdate: (details) {
            final position = normalize(details.localPosition);
            _lastPointerPosition = position;
            cubit.sendMouseEvent(
              widget.deviceId,
              action: 'move',
              x: position.dx,
              y: position.dy,
            );
          },
          onPanEnd: (_) {
            cubit.sendMouseEvent(
              widget.deviceId,
              action: 'up',
              x: _lastPointerPosition.dx,
              y: _lastPointerPosition.dy,
            );
          },
          onPanCancel: () {
            cubit.sendMouseEvent(
              widget.deviceId,
              action: 'up',
              x: _lastPointerPosition.dx,
              y: _lastPointerPosition.dy,
            );
          },
          child: SizedBox.expand(child: widget.child),
        );
      },
    );
  }
}

class _InputHint extends StatelessWidget {
  const _InputHint();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mouse, size: 16, color: Colors.white70),
            SizedBox(width: 6),
            Text(
              'Клик и движение отправляются клиенту',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceStatusBar extends StatelessWidget {
  final Device device;

  const _DeviceStatusBar({required this.device});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              device.isOnline ? Icons.circle : Icons.circle_outlined,
              size: 14,
              color: device.isOnline ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${device.name}  ${device.ipAddress}:${device.port}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (device.isLocked)
              const Chip(
                avatar: Icon(Icons.lock, size: 16),
                label: Text('Locked'),
                visualDensity: VisualDensity.compact,
              ),
            const SizedBox(width: 8),
            _WebRTCStatusChip(deviceId: device.id),
          ],
        ),
      ),
    );
  }
}

class _WebRTCStatusChip extends StatelessWidget {
  final String deviceId;

  const _WebRTCStatusChip({required this.deviceId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RTCVideoRenderer>(
      future: context.read<TeacherCubit>().getRenderer(deviceId),
      builder: (context, snapshot) {
        final renderer = snapshot.data;
        if (renderer == null) {
          return const Chip(
            avatar: Icon(Icons.visibility_off),
            label: Text('No video yet'),
            visualDensity: VisualDensity.compact,
          );
        }

        return ValueListenableBuilder<RTCVideoValue>(
          valueListenable: renderer,
          builder: (context, value, _) {
            final hasVideo = renderer.renderVideo;
            return Chip(
              avatar: Icon(hasVideo ? Icons.visibility : Icons.visibility_off),
              label: Text(hasVideo ? 'WebRTC live' : 'No video yet'),
              visualDensity: VisualDensity.compact,
            );
          },
        );
      },
    );
  }
}

class _RemoteActionBar extends StatelessWidget {
  final Device device;

  const _RemoteActionBar({required this.device});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TeacherCubit>();

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              FilledButton.tonalIcon(
                icon: Icon(device.isLocked ? Icons.lock_open : Icons.lock),
                label: Text(
                  device.isLocked ? 'Разблокировать' : 'Заблокировать',
                ),
                onPressed: () => device.isLocked
                    ? cubit.unlockDevice(device.id)
                    : cubit.lockDevice(device.id),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.message),
                label: const Text('Сообщение'),
                onPressed: () => _showMessageDialog(
                  context,
                  onSend: (text) => cubit.sendMessageToDevice(device.id, text),
                  title: 'Сообщение ${device.name}',
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.keyboard),
                label: const Text('Ввод текста'),
                onPressed: () => _showTextInputDialog(
                  context,
                  onSend: (text) => cubit.sendKeyboardText(device.id, text),
                ),
              ),
              const Spacer(),
              const Text('Координаты мыши нормализованы от 0 до 1'),
            ],
          ),
        ),
      ),
    );
  }
}

class _FrameErrorView extends StatelessWidget {
  const _FrameErrorView();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.broken_image_outlined, size: 80, color: Colors.white30),
        SizedBox(height: 12),
        Text(
          'Не удалось показать кадр',
          style: TextStyle(color: Colors.white70),
        ),
      ],
    );
  }
}

void _showTextInputDialog(
  BuildContext context, {
  required ValueChanged<String> onSend,
}) {
  final controller = TextEditingController();
  showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Ввод на удаленном компьютере'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'Текст для отправки в Student Service',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (value) {
          final text = value.trim();
          if (text.isNotEmpty) {
            onSend(text);
          }
          Navigator.pop(context);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            final text = controller.text.trim();
            if (text.isNotEmpty) {
              onSend(text);
            }
            Navigator.pop(context);
          },
          child: const Text('Отправить'),
        ),
      ],
    ),
  );
}

void _showMessageDialog(
  BuildContext context, {
  required ValueChanged<String> onSend,
  required String title,
}) {
  final controller = TextEditingController();
  showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Введите текст сообщения...',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            final text = controller.text.trim();
            if (text.isNotEmpty) {
              onSend(text);
            }
            Navigator.pop(context);
          },
          child: const Text('Отправить'),
        ),
      ],
    ),
  );
}

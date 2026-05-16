import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/teacher_cubit.dart';

class ScreenshotsPanel extends StatelessWidget {
  const ScreenshotsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TeacherCubit, TeacherState>(
      buildWhen: (prev, cur) =>
          prev.screenshots != cur.screenshots ||
          prev.isRightPanelVisible != cur.isRightPanelVisible,
      builder: (context, state) {
        return Container(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: Column(
            children: [
              _ScreenshotsHeader(state: state),
              const Divider(height: 1),
              Expanded(
                child: state.screenshots.isEmpty
                    ? _EmptyView()
                    : _ScreenshotsList(state: state),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ScreenshotsHeader extends StatelessWidget {
  final TeacherState state;

  const _ScreenshotsHeader({required this.state});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.photo_camera, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Снимки экранов',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          if (state.screenshots.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.cleaning_services_outlined, size: 18),
              tooltip: 'Очистить',
              onPressed: () => context.read<TeacherCubit>().clearScreenshots(),
            ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 8),
            Text(
              'Снимков пока нет',
              style: TextStyle(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Выберите компьютер и нажмите\n«Снимок» в панели инструментов',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScreenshotsList extends StatelessWidget {
  final TeacherState state;

  const _ScreenshotsList({required this.state});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: state.screenshots.length,
      itemBuilder: (context, index) {
        final shot = state.screenshots[index];
        return _ScreenshotTile(entry: shot);
      },
    );
  }
}

class _ScreenshotTile extends StatelessWidget {
  final ScreenshotEntry entry;

  const _ScreenshotTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.read<TeacherCubit>().selectDevice(entry.deviceId),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 90,
              child: _buildImage(context),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              color: Theme.of(context).colorScheme.surface,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.deviceName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    _formatTime(entry.timestamp),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context) {
    final bytes = entry.imageBytes;
    if (bytes.isEmpty) {
      return Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: Theme.of(context).colorScheme.outline,
        ),
      );
    }

    try {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: Theme.of(context).colorScheme.outline,
          ),
        ),
      );
    } catch (_) {
      return Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: Theme.of(context).colorScheme.outline,
        ),
      );
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
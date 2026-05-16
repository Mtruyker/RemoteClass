import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/device.dart';
import '../../../core/models/device_group.dart';
import '../cubit/teacher_cubit.dart';

class ComputerTreePanel extends StatelessWidget {
  const ComputerTreePanel({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TeacherCubit, TeacherState>(
      buildWhen: (prev, cur) =>
          prev.groups != cur.groups ||
          prev.devices != cur.devices ||
          prev.selectedDeviceId != cur.selectedDeviceId ||
          prev.selectedGroupId != cur.selectedGroupId,
      builder: (context, state) {
        return Container(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: Column(
            children: [
              _TreeHeader(),
              const Divider(height: 1),
              Expanded(
                child: state.groups.isEmpty
                    ? _NoGroupsView(state: state)
                    : _TreeListView(state: state),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TreeHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.computer, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Компьютеры',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined, size: 18),
            tooltip: 'Добавить группу',
            onPressed: () => _showAddGroupDialog(context),
          ),
        ],
      ),
    );
  }

  void _showAddGroupDialog(BuildContext context) {
    final controller = TextEditingController();
    final cubit = context.read<TeacherCubit>();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Новая группа'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Название группы',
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
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                cubit.addGroup(name);
              }
              Navigator.pop(context);
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }
}

class _NoGroupsView extends StatelessWidget {
  final TeacherState state;

  const _NoGroupsView({required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.folder_off_outlined,
          size: 40,
          color: Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(height: 8),
        Text(
          'Нет групп',
          style: TextStyle(color: Theme.of(context).colorScheme.outline),
        ),
        const SizedBox(height: 4),
        Text(
          'Нажмите + чтобы создать\nпервую группу',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
        const SizedBox(height: 12),
        if (state.devices.isNotEmpty)
          ...state.devices.map(
            (d) => _DeviceTreeItem(device: d, isSelected: false, inGroup: false),
          ),
      ],
    );
  }
}

class _TreeListView extends StatelessWidget {
  final TeacherState state;

  const _TreeListView({required this.state});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: [
        if (state.devices.isNotEmpty && state.selectedGroupId != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: TextButton.icon(
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: const Text('Показать всех'),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
              ),
              onPressed: () =>
                  context.read<TeacherCubit>().selectGroup(null),
            ),
          ),
        for (final group in state.groups) _GroupTile(group: group, state: state),
      ],
    );
  }
}

class _GroupTile extends StatelessWidget {
  final DeviceGroup group;
  final TeacherState state;

  const _GroupTile({required this.group, required this.state});

  @override
  Widget build(BuildContext context) {
    final isSelected = state.selectedGroupId == group.id;
    final cubit = context.read<TeacherCubit>();
    final devicesInGroup =
        state.devices.where((d) => group.deviceIds.contains(d.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => cubit.selectGroup(isSelected ? null : group.id),
          onSecondaryTap: () => _showGroupMenu(context),
          child: Container(
            color: isSelected
                ? Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: 0.5)
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                InkWell(
                  onTap: () => cubit.toggleGroupExpanded(group.id),
                  child: Icon(
                    group.isExpanded
                        ? Icons.expand_more
                        : Icons.chevron_right,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  group.isExpanded ? Icons.folder_open : Icons.folder,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    group.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${devicesInGroup.length}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (group.isExpanded)
          for (final device in devicesInGroup)
            _DeviceTreeItem(
              device: device,
              isSelected: state.selectedDeviceId == device.id,
              inGroup: true,
              groupId: group.id,
            ),
      ],
    );
  }

  void _showGroupMenu(BuildContext context) {
    final cubit = context.read<TeacherCubit>();
    showMenu<String>(
      context: context,
      items: [
        const PopupMenuItem(value: 'rename', child: Text('Переименовать')),
        const PopupMenuItem(value: 'delete', child: Text('Удалить')),
      ],
    ).then((value) {
      if (value == null) return;
      if (value == 'delete') {
        cubit.removeGroup(group.id);
        return;
      }
      if (value == 'rename') {
        final nav = Navigator.of(context);
        final ctrl = TextEditingController(text: group.name);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          nav.push(
            DialogRoute(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Переименовать группу'),
                content: TextField(
                  controller: ctrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Название',
                    border: OutlineInputBorder(),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => nav.pop(),
                    child: const Text('Отмена'),
                  ),
                  FilledButton(
                    onPressed: () {
                      final name = ctrl.text.trim();
                      if (name.isNotEmpty) cubit.renameGroup(group.id, name);
                      nav.pop();
                    },
                    child: const Text('Сохранить'),
                  ),
                ],
              ),
            ),
          );
        });
      }
    });
  }
}

class _DeviceTreeItem extends StatelessWidget {
  final Device device;
  final bool isSelected;
  final bool inGroup;
  final String? groupId;

  const _DeviceTreeItem({
    required this.device,
    required this.isSelected,
    required this.inGroup,
    this.groupId,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.read<TeacherCubit>().selectDevice(device.id),
      onDoubleTap: () {
        context.read<TeacherCubit>().selectDevice(device.id);
        context.read<TeacherCubit>().setView(TeacherView.remoteView);
      },
      child: Container(
        color: isSelected
            ? Theme.of(context).colorScheme.primaryContainer
            : null,
        padding: EdgeInsets.only(
          left: inGroup ? 36 : 28,
          right: 8,
          top: 5,
          bottom: 5,
        ),
        child: Row(
          children: [
            _DeviceStatusIndicator(device: device),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    device.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w600 : null,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    device.ipAddress,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (device.isLocked)
              const Icon(Icons.lock, size: 14, color: Colors.orange),
          ],
        ),
      ),
    );
  }
}

class _DeviceStatusIndicator extends StatelessWidget {
  final Device device;

  const _DeviceStatusIndicator({required this.device});

  @override
  Widget build(BuildContext context) {
    Color color;
    if (!device.isOnline) {
      color = Colors.grey;
    } else if (device.isLocked) {
      color = Colors.orange;
    } else {
      color = Colors.green;
    }

    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}
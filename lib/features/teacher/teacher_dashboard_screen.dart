import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter/services.dart';

import '../../core/models/device.dart';
import '../../services/master_settings_store.dart';
import 'cubit/teacher_cubit.dart';
import 'remote_control_screen.dart';
import 'widgets/computer_tree_panel.dart';
import 'widgets/screenshots_panel.dart';

class TeacherDashboardScreen extends StatelessWidget {
  const TeacherDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TeacherCubit, TeacherState>(
      buildWhen: (previous, current) =>
          previous.isServerRunning != current.isServerRunning ||
          previous.devices != current.devices ||
          previous.selectedDeviceId != current.selectedDeviceId ||
          previous.isDemonstrationActive != current.isDemonstrationActive ||
          previous.statusMessage != current.statusMessage ||
          previous.streamQuality != current.streamQuality ||
          previous.streamMaxWidth != current.streamMaxWidth ||
          previous.streamJpegQuality != current.streamJpegQuality ||
          previous.streamIntervalMs != current.streamIntervalMs ||
          previous.serverPort != current.serverPort ||
          previous.screenshotsDirectory != current.screenshotsDirectory ||
          previous.autoStartServer != current.autoStartServer ||
          previous.sessionPin != current.sessionPin ||
          previous.classKey != current.classKey ||
          previous.currentView != current.currentView ||
          previous.isLeftPanelVisible != current.isLeftPanelVisible ||
          previous.isRightPanelVisible != current.isRightPanelVisible ||
          previous.groups != current.groups ||
          previous.selectedGroupId != current.selectedGroupId,
      builder: (context, state) {
        return Scaffold(
          body: Column(
            children: [
              _TopBar(state: state),
              _AccessBanner(
                pin: state.isServerRunning ? state.sessionPin : null,
                classKey: state.classKey,
              ),
              _VeyonToolbar(state: state),
              if (state.statusMessage != null)
                _StatusBanner(message: state.statusMessage!),
              Expanded(
                child: Row(
                  children: [
                    if (state.isLeftPanelVisible)
                      SizedBox(width: 220, child: const ComputerTreePanel()),
                    if (state.isLeftPanelVisible)
                      const VerticalDivider(width: 1),
                    Expanded(child: _CenterContent(state: state)),
                    if (state.isRightPanelVisible)
                      const VerticalDivider(width: 1),
                    if (state.isRightPanelVisible)
                      const SizedBox(width: 180, child: ScreenshotsPanel()),
                  ],
                ),
              ),
              _StatusBar(state: state),
            ],
          ),
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  final TeacherState state;

  const _TopBar({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Настройки Master',
            onPressed: () => _showMasterSettingsDialog(context, state),
          ),
          IconButton(
            icon: Icon(
              state.isLeftPanelVisible
                  ? Icons.chevron_left
                  : Icons.chevron_right,
            ),
            tooltip: state.isLeftPanelVisible
                ? 'Скрыть панель компьютеров'
                : 'Показать панель компьютеров',
            onPressed: () => context.read<TeacherCubit>().toggleLeftPanel(),
          ),
          Text(
            'RemoteClass Master',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(
              state.isRightPanelVisible
                  ? Icons.chevron_right
                  : Icons.chevron_left,
            ),
            tooltip: state.isRightPanelVisible
                ? 'Скрыть снимки экранов'
                : 'Показать снимки экранов',
            onPressed: () => context.read<TeacherCubit>().toggleRightPanel(),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: state.isServerRunning
                ? FilledButton.tonalIcon(
                    icon: const Icon(Icons.stop, size: 18),
                    label: const Text('Остановить службу'),
                    onPressed: () => context.read<TeacherCubit>().stopServer(),
                  )
                : FilledButton.icon(
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Запустить службу'),
                    onPressed: () => context.read<TeacherCubit>().startServer(),
                  ),
          ),
        ],
      ),
    );
  }

  void _showMasterSettingsDialog(BuildContext context, TeacherState state) {
    final portController = TextEditingController(text: '${state.serverPort}');
    final widthController = TextEditingController(
      text: '${state.streamMaxWidth}',
    );
    final jpegController = TextEditingController(
      text: '${state.streamJpegQuality}',
    );
    final intervalController = TextEditingController(
      text: '${state.streamIntervalMs}',
    );
    final screenshotsController = TextEditingController(
      text: state.screenshotsDirectory,
    );
    var autoStart = state.autoStartServer;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Настройки Master'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: portController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Порт сервера',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: widthController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Ширина стрима',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: jpegController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'JPEG',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: intervalController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Интервал кадров, мс',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: screenshotsController,
                    decoration: const InputDecoration(
                      labelText: 'Папка скриншотов',
                      hintText: r'C:\Users\...\Pictures\RemoteClass',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Запускать сервер автоматически'),
                    value: autoStart,
                    onChanged: (value) =>
                        setDialogState(() => autoStart = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                final settings = MasterSettings(
                  serverPort:
                      int.tryParse(portController.text.trim()) ??
                      state.serverPort,
                  streamQualityLabel: 'Custom',
                  streamMaxWidth:
                      int.tryParse(widthController.text.trim()) ??
                      state.streamMaxWidth,
                  streamJpegQuality:
                      int.tryParse(jpegController.text.trim()) ??
                      state.streamJpegQuality,
                  streamIntervalMs:
                      int.tryParse(intervalController.text.trim()) ??
                      state.streamIntervalMs,
                  screenshotsDirectory: screenshotsController.text.trim(),
                  autoStartServer: autoStart,
                );
                context.read<TeacherCubit>().updateSettings(settings);
                Navigator.pop(dialogContext);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessBanner extends StatelessWidget {
  final String? pin;
  final String classKey;

  const _AccessBanner({required this.pin, required this.classKey});

  @override
  Widget build(BuildContext context) {
    if (pin == null) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: colorScheme.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          Icon(Icons.password, color: colorScheme.onPrimaryContainer, size: 20),
          _AccessLabel(label: 'PIN:', value: pin!),
          const SizedBox(width: 16),
          Icon(Icons.vpn_key, color: colorScheme.onPrimaryContainer, size: 20),
          _AccessLabel(
            label: 'Ключ:',
            value: classKey.isEmpty ? '...' : classKey,
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            tooltip: 'Копировать ключ',
            color: colorScheme.onPrimaryContainer,
            onPressed: classKey.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: classKey));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Ключ класса скопирован')),
                    );
                  },
          ),
          IconButton(
            icon: const Icon(Icons.edit, size: 18),
            tooltip: 'Изменить ключ',
            color: colorScheme.onPrimaryContainer,
            onPressed: classKey.isEmpty
                ? null
                : () => _showClassKeyDialog(context),
          ),
        ],
      ),
    );
  }

  void _showClassKeyDialog(BuildContext context) {
    final controller = TextEditingController(text: classKey);
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Ключ класса'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Ключ класса',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton.icon(
            icon: const Icon(Icons.autorenew),
            label: const Text('Сгенерировать'),
            onPressed: () {
              Navigator.pop(context);
              context.read<TeacherCubit>().regenerateClassKey();
            },
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) {
                context.read<TeacherCubit>().updateClassKey(value);
              }
              Navigator.pop(context);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }
}

class _AccessLabel extends StatelessWidget {
  final String label;
  final String value;

  const _AccessLabel({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onPrimaryContainer;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 6),
        SelectableText(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: value.length > 8 ? 0.6 : 2,
          ),
        ),
      ],
    );
  }
}

class _VeyonToolbar extends StatelessWidget {
  final TeacherState state;

  const _VeyonToolbar({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TeacherCubit>();
    final hasDevices = state.devices.isNotEmpty;
    final selected = state.selectedDevice;

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _ViewToggle(state: state, cubit: cubit),
              const SizedBox(width: 8),
              _ToolbarButton(
                icon: Icons.block,
                label: 'Apps',
                enabled: selected != null,
                onPressed: selected == null
                    ? null
                    : () =>
                          _showRestrictAppsDialog(context, cubit, selected.id),
              ),
              const _ToolbarDivider(),
              _ToolbarButton(
                icon: state.isDemonstrationActive
                    ? Icons.stop_screen_share
                    : Icons.screen_share,
                label: state.isDemonstrationActive ? 'Остановить демо' : 'Демо',
                color: state.isDemonstrationActive ? Colors.red : null,
                enabled: hasDevices,
                onPressed: state.isDemonstrationActive
                    ? cubit.stopDemonstration
                    : cubit.startDemonstration,
              ),
              _ToolbarButton(
                icon: Icons.lock,
                label: 'Блокировать',
                enabled: hasDevices,
                onPressed: cubit.lockAllDevices,
              ),
              _ToolbarButton(
                icon: Icons.lock_open,
                label: 'Разблокировать',
                enabled: hasDevices,
                onPressed: cubit.unlockAllDevices,
              ),
              const _ToolbarDivider(),
              _ToolbarButton(
                icon: Icons.mouse,
                label: 'Управление',
                enabled: selected != null,
                onPressed: selected == null
                    ? null
                    : () => _openRemoteControl(context, selected.id),
              ),
              _ToolbarButton(
                icon: Icons.camera_alt,
                label: 'Снимок',
                enabled: selected != null,
                onPressed: selected == null
                    ? null
                    : () => cubit.takeScreenshot(),
              ),
              const _ToolbarDivider(),
              _ToolbarButton(
                icon: Icons.message,
                label: 'Сообщение',
                enabled: hasDevices,
                onPressed: () => _showBroadcastMessageDialog(context, cubit),
              ),
              _ToolbarButton(
                icon: Icons.keyboard,
                label: 'Ввод текста',
                enabled: selected != null,
                onPressed: selected == null
                    ? null
                    : () => _showTextInputDialog(context, cubit, selected.id),
              ),
              _ToolbarButton(
                icon: Icons.shortcut,
                label: 'Горячие клавиши',
                enabled: selected != null,
                onPressed: selected == null
                    ? null
                    : () => _showShortcutsDialog(context, cubit, selected.id),
              ),
              const _ToolbarDivider(),
              _ToolbarButton(
                icon: Icons.power_settings_new,
                label: 'Питание',
                enabled: hasDevices,
                onPressed: () => _showPowerDialog(context, cubit),
              ),
              _ToolbarButton(
                icon: Icons.rocket_launch,
                label: 'Запустить',
                enabled: hasDevices,
                onPressed: () => _showRunDialog(context, cubit),
              ),
              _ToolbarButton(
                icon: Icons.folder_copy,
                label: 'Файл',
                enabled: hasDevices,
                onPressed: () => _showFileTransferDialog(context),
              ),
              const _ToolbarDivider(),
              _QualityMenu(
                currentQuality: state.streamQuality,
                onSelected: cubit.setStreamQuality,
              ),
              const SizedBox(width: 8),
              _Counters(state: state),
            ],
          ),
        ),
      ),
    );
  }

  void _openRemoteControl(BuildContext context, String deviceId) {
    final cubit = context.read<TeacherCubit>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: RemoteControlScreen(deviceId: deviceId),
        ),
      ),
    );
  }

  void _showBroadcastMessageDialog(BuildContext context, TeacherCubit cubit) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Сообщение всем ученикам'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: controller,
            maxLines: 3,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Введите текст...',
              border: OutlineInputBorder(),
            ),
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
              if (text.isNotEmpty) cubit.sendMessageToAll(text);
              Navigator.pop(context);
            },
            child: const Text('Отправить'),
          ),
        ],
      ),
    );
  }

  void _showTextInputDialog(
    BuildContext context,
    TeacherCubit cubit,
    String deviceId,
  ) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Ввод текста'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Текст для отправки...',
              border: OutlineInputBorder(),
            ),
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
              if (text.isNotEmpty) cubit.sendKeyboardText(deviceId, text);
              Navigator.pop(context);
            },
            child: const Text('Отправить'),
          ),
        ],
      ),
    );
  }

  void _showShortcutsDialog(
    BuildContext context,
    TeacherCubit cubit,
    String deviceId,
  ) {
    final shortcuts = [
      ('Ctrl+Alt+Del', 'ctrl_alt_del'),
      ('Ctrl+C', 'ctrl_c'),
      ('Ctrl+V', 'ctrl_v'),
      ('Alt+Tab', 'alt_tab'),
      ('PrintScreen', 'print_screen'),
      ('Ctrl+Z', 'ctrl_z'),
      ('Ctrl+A', 'ctrl_a'),
      ('Ctrl+S', 'ctrl_s'),
    ];

    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Горячие клавиши'),
        content: SizedBox(
          width: 320,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: shortcuts.map((s) {
              return OutlinedButton(
                onPressed: () {
                  cubit.sendShortcut(deviceId, s.$2);
                  Navigator.pop(context);
                },
                child: Text(s.$1),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  void _showPowerDialog(BuildContext context, TeacherCubit cubit) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Управление питанием'),
        content: const Text(
          'Удалённое управление питанием клиентских машин.\n\n'
          'Требуется поддержка Wake-on-LAN или административный доступ.',
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.lock),
            label: const Text('Lock OS'),
            onPressed: () {
              cubit.sendPowerControl('lock');
              Navigator.pop(context);
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Log off'),
            onPressed: () {
              cubit.sendPowerControl('logoff');
              Navigator.pop(context);
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.restart_alt),
            label: const Text('Restart'),
            onPressed: () {
              cubit.sendPowerControl('restart');
              Navigator.pop(context);
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.power_settings_new),
            label: const Text('Shutdown'),
            onPressed: () {
              cubit.sendPowerControl('shutdown');
              Navigator.pop(context);
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  void _showRunDialog(BuildContext context, TeacherCubit cubit) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Запустить программу'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Имя или путь программы',
              hintText: 'Например: notepad.exe',
              border: OutlineInputBorder(),
            ),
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
                cubit.runProgram(text);
                Navigator.pop(context);
              }
            },
            child: const Text('Запустить'),
          ),
        ],
      ),
    );
  }

  void _showRestrictAppsDialog(
    BuildContext context,
    TeacherCubit cubit,
    String deviceId,
  ) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('App restrictions'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Blocked apps',
              hintText: 'chrome.exe, steam.exe, game.exe',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              cubit.restrictApps(deviceId, const []);
              Navigator.pop(context);
            },
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () {
              final apps = controller.text
                  .split(RegExp(r'[,;\n]'))
                  .map((value) => value.trim())
                  .where((value) => value.isNotEmpty)
                  .toList();
              cubit.restrictApps(deviceId, apps);
              Navigator.pop(context);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  void _showFileTransferDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _FileTransferDialog(
        onSend: (path) {
          context.read<TeacherCubit>().sendFile(path);
        },
      ),
    );
  }
}

class _FileTransferDialog extends StatefulWidget {
  final void Function(String path) onSend;

  const _FileTransferDialog({required this.onSend});

  @override
  State<_FileTransferDialog> createState() => _FileTransferDialogState();
}

class _FileTransferDialogState extends State<_FileTransferDialog> {
  String? _selectedPath;
  String? _fileName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Передача файлов'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Выберите файл для передачи на компьютеры учеников.'),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.folder_open),
              label: Text(_fileName ?? 'Выбрать файл...'),
              onPressed: () => _pickFile(context),
            ),
            if (_selectedPath != null) ...[
              const SizedBox(height: 8),
              Text(
                _selectedPath!,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.outline,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Файл будет отправлен всем подключённым ученикам.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _selectedPath == null
              ? null
              : () {
                  Navigator.pop(context);
                  widget.onSend(_selectedPath!);
                },
          child: const Text('Отправить'),
        ),
      ],
    );
  }

  Future<void> _pickFile(BuildContext context) async {
    try {
      final result = await _showNativeFilePicker();
      if (result != null) {
        setState(() {
          _selectedPath = result;
          _fileName = result.split(RegExp(r'[/\\]')).last;
        });
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Не удалось выбрать файл: $e')));
      }
    }
  }

  Future<String?> _showNativeFilePicker() async {
    // For Windows, use file_picker package if available,
    // otherwise use PowerShell dialog
    try {
      final result = await _runFilePicker();
      return result;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _runFilePicker() async {
    final script =
        'Add-Type -AssemblyName System.Windows.Forms\n'
        '\$dialog = New-Object System.Windows.Forms.OpenFileDialog\n'
        '\$dialog.Title = \'Выберите файл для передачи\'\n'
        '\$dialog.InitialDirectory = [Environment]::GetFolderPath(\'Desktop\')\n'
        '\$result = \$dialog.ShowDialog()\n'
        'if (\$result -eq [System.Windows.Forms.DialogResult]::OK) {\n'
        '    Write-Output \$dialog.FileName\n'
        '}\n';
    final result = await Process.run('powershell', [
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      script,
    ]);
    final output = result.stdout.toString().trim();
    return output.isEmpty ? null : output;
  }
}

class _ViewToggle extends StatelessWidget {
  final TeacherState state;
  final TeacherCubit cubit;

  const _ViewToggle({required this.state, required this.cubit});

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TeacherView>(
      segments: const [
        ButtonSegment(
          value: TeacherView.monitoring,
          label: Text('Мониторинг', style: TextStyle(fontSize: 12)),
          icon: Icon(Icons.grid_view, size: 18),
        ),
        ButtonSegment(
          value: TeacherView.remoteView,
          label: Text('Просмотр', style: TextStyle(fontSize: 12)),
          icon: Icon(Icons.visibility, size: 18),
        ),
        ButtonSegment(
          value: TeacherView.remoteControl,
          label: Text('Управление', style: TextStyle(fontSize: 12)),
          icon: Icon(Icons.mouse, size: 18),
        ),
      ],
      selected: {state.currentView},
      onSelectionChanged: (selected) {
        cubit.setView(selected.first);
      },
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 8),
        ),
      ),
    );
  }
}

class _QualityMenu extends StatelessWidget {
  final String currentQuality;
  final ValueChanged<StreamQualityPreset> onSelected;

  const _QualityMenu({required this.currentQuality, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<StreamQualityPreset>(
      tooltip: 'Качество трансляции',
      onSelected: onSelected,
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: StreamQualityPreset.low,
          child: Text('Низкое — 640px / JPEG 40 / 0.8с'),
        ),
        const PopupMenuItem(
          value: StreamQualityPreset.balanced,
          child: Text('Сбалансированное — 800px / JPEG 45 / 0.5с'),
        ),
        const PopupMenuItem(
          value: StreamQualityPreset.high,
          child: Text('Высокое — 960px / JPEG 55 / 0.3с'),
        ),
      ],
      child: Chip(
        avatar: const Icon(Icons.high_quality, size: 16),
        label: Text(currentQuality, style: const TextStyle(fontSize: 12)),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final Color? color;

  const _ToolbarButton({
    required this.icon,
    required this.label,
    this.onPressed,
    this.enabled = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: TextButton.icon(
        icon: Icon(icon, size: 18, color: color),
        label: Text(label, style: TextStyle(fontSize: 12, color: color)),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: enabled ? onPressed : null,
      ),
    );
  }
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

class _Counters extends StatelessWidget {
  final TeacherState state;

  const _Counters({required this.state});

  @override
  Widget build(BuildContext context) {
    final online = state.onlineCount;
    final locked = state.lockedCount;

    return Wrap(
      spacing: 6,
      children: [
        _CounterChip(
          icon: Icons.computer,
          label: '${state.devices.length}',
          tooltip: 'Всего',
        ),
        _CounterChip(
          icon: Icons.circle,
          color: Colors.green,
          label: '$online',
          tooltip: 'Онлайн',
        ),
        _CounterChip(
          icon: Icons.lock,
          color: Colors.orange,
          label: '$locked',
          tooltip: 'Заблокировано',
        ),
      ],
    );
  }
}

class _CounterChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final Color? color;

  const _CounterChip({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterContent extends StatelessWidget {
  final TeacherState state;

  const _CenterContent({required this.state});

  @override
  Widget build(BuildContext context) {
    if (!state.isServerRunning) {
      return const _ServiceStoppedView();
    }

    switch (state.currentView) {
      case TeacherView.remoteView:
      case TeacherView.remoteControl:
        final selected = state.selectedDevice;
        if (selected == null) {
          return const Center(child: Text('Выберите компьютер для просмотра'));
        }
        return _RemoteViewContent(device: selected);
      case TeacherView.monitoring:
        return _MonitoringGrid(state: state);
    }
  }
}

class _RemoteViewContent extends StatelessWidget {
  final Device device;

  const _RemoteViewContent({required this.device});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TeacherCubit>();

    return Column(
      children: [
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              _DeviceStateIndicator(device: device),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${device.name}  ${device.ipAddress}:${device.port}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              FilledButton.tonalIcon(
                icon: Icon(
                  device.isLocked ? Icons.lock_open : Icons.lock,
                  size: 18,
                ),
                label: Text(
                  device.isLocked ? 'Разблокировать' : 'Заблокировать',
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: () => device.isLocked
                    ? cubit.unlockDevice(device.id)
                    : cubit.lockDevice(device.id),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.mouse, size: 18),
                label: const Text('Управление', style: TextStyle(fontSize: 12)),
                onPressed: () => _openRemoteControl(context, device.id),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: Colors.black,
            padding: const EdgeInsets.all(16),
            child: Center(child: _LiveScreenView(deviceId: device.id)),
          ),
        ),
      ],
    );
  }

  void _openRemoteControl(BuildContext context, String deviceId) {
    final cubit = context.read<TeacherCubit>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: RemoteControlScreen(deviceId: deviceId),
        ),
      ),
    );
  }
}

class _DeviceStateIndicator extends StatelessWidget {
  final Device device;

  const _DeviceStateIndicator({required this.device});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    if (!device.isOnline) {
      color = Colors.grey;
      label = 'Offline';
    } else if (device.isLocked) {
      color = Colors.orange;
      label = 'Locked';
    } else {
      color = Colors.green;
      label = 'Online';
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 12, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _LiveScreenView extends StatelessWidget {
  final String deviceId;

  const _LiveScreenView({required this.deviceId});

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

        return InteractiveViewer(
          minScale: 0.5,
          maxScale: 4,
          child: RTCVideoView(
            renderer,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
          ),
        );
      },
    );
  }
}

class _MonitoringGrid extends StatelessWidget {
  final TeacherState state;

  const _MonitoringGrid({required this.state});

  @override
  Widget build(BuildContext context) {
    final devices = state.filteredDevices;

    if (devices.isEmpty) {
      return const Center(
        child: Text('Ожидание подключения компьютеров учащихся...'),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        childAspectRatio: 4 / 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: devices.length,
      itemBuilder: (context, index) {
        final device = devices[index];
        final isSelected = state.selectedDeviceId == device.id;
        return _ComputerTile(device: device, isSelected: isSelected);
      },
    );
  }
}

class _ComputerTile extends StatelessWidget {
  final Device device;
  final bool isSelected;

  const _ComputerTile({required this.device, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Color borderColor;
    if (isSelected) {
      borderColor = colorScheme.primary;
    } else if (!device.isOnline) {
      borderColor = Colors.grey.shade400;
    } else if (device.isLocked) {
      borderColor = Colors.orange;
    } else {
      borderColor = colorScheme.outlineVariant;
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: isSelected ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: borderColor, width: isSelected ? 2 : 1),
      ),
      child: InkWell(
        onTap: () => context.read<TeacherCubit>().selectDevice(device.id),
        onDoubleTap: () => _openRemoteControl(context, device.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                color: device.isLocked
                    ? Colors.orange.shade50
                    : colorScheme.surfaceContainerLow,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _ScreenPreview(
                        deviceId: device.id,
                        isLocked: device.isLocked,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: _StatePill(
                        color: !device.isOnline
                            ? Colors.grey
                            : device.isLocked
                            ? Colors.orange
                            : Colors.green,
                        label: !device.isOnline
                            ? 'Offline'
                            : device.isLocked
                            ? 'Locked'
                            : 'Online',
                      ),
                    ),
                    if (device.isLocked)
                      const Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(Icons.lock, size: 16),
                      ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              color: colorScheme.surface,
              child: Row(
                children: [
                  const Icon(Icons.computer, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '${device.ipAddress}:${device.port}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(fontSize: 10),
                        ),
                      ],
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

  void _openRemoteControl(BuildContext context, String deviceId) {
    final cubit = context.read<TeacherCubit>();
    context.read<TeacherCubit>().selectDevice(deviceId);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: RemoteControlScreen(deviceId: deviceId),
        ),
      ),
    );
  }
}

class _ScreenPreview extends StatefulWidget {
  final String deviceId;
  final bool isLocked;

  const _ScreenPreview({required this.deviceId, required this.isLocked});

  @override
  State<_ScreenPreview> createState() => _ScreenPreviewState();
}

class _ScreenPreviewState extends State<_ScreenPreview> {
  late Future<RTCVideoRenderer> _rendererFuture;

  @override
  void initState() {
    super.initState();
    _rendererFuture = context.read<TeacherCubit>().getRenderer(widget.deviceId);
  }

  @override
  void didUpdateWidget(_ScreenPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deviceId != widget.deviceId) {
      _rendererFuture = context.read<TeacherCubit>().getRenderer(
        widget.deviceId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return FutureBuilder<RTCVideoRenderer>(
      future: _rendererFuture,
      builder: (context, snapshot) {
        final renderer = snapshot.data;
        if (renderer == null) {
          return _EmptyScreenPreview(
            isLocked: widget.isLocked,
            colorScheme: colorScheme,
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            RTCVideoView(
              renderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              placeholderBuilder: (_) => _EmptyScreenPreview(
                isLocked: widget.isLocked,
                colorScheme: colorScheme,
              ),
            ),
            if (widget.isLocked) const ColoredBox(color: Colors.black38),
          ],
        );
      },
    );
  }
}

class _EmptyScreenPreview extends StatelessWidget {
  final bool isLocked;
  final ColorScheme colorScheme;

  const _EmptyScreenPreview({
    required this.isLocked,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        isLocked ? Icons.lock : Icons.desktop_windows_outlined,
        size: 48,
        color: isLocked ? Colors.orange.shade700 : colorScheme.outline,
      ),
    );
  }
}

class _StatePill extends StatelessWidget {
  final Color color;
  final String label;

  const _StatePill({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String message;

  const _StatusBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSecondaryContainer,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  final TeacherState state;

  const _StatusBar({required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      height: 22,
      color: colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Icon(
            state.isServerRunning ? Icons.circle : Icons.circle_outlined,
            size: 10,
            color: state.isServerRunning ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 6),
          Text(
            state.isServerRunning ? 'Служба активна' : 'Служба остановлена',
            style: const TextStyle(fontSize: 11),
          ),
          const Spacer(),
          if (state.isDemonstrationActive) ...[
            const Icon(Icons.screen_share, size: 12, color: Colors.red),
            const SizedBox(width: 4),
            const Text(
              'Демонстрация',
              style: TextStyle(fontSize: 11, color: Colors.red),
            ),
            const SizedBox(width: 12),
          ],
          Text(
            'RemoteClass v0.1',
            style: TextStyle(fontSize: 11, color: colorScheme.outline),
          ),
        ],
      ),
    );
  }
}

class _ServiceStoppedView extends StatelessWidget {
  const _ServiceStoppedView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.dns_outlined, size: 64),
          SizedBox(height: 16),
          Text('Служба класса остановлена'),
          SizedBox(height: 8),
          Text('Запустите службу, чтобы ученики могли найти этот компьютер.'),
        ],
      ),
    );
  }
}

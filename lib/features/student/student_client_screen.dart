import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:window_manager/window_manager.dart';

import '../../services/discovery_service.dart';
import 'cubit/student_cubit.dart';
import 'demonstration_view_screen.dart';

class StudentClientScreen extends StatefulWidget {
  const StudentClientScreen({super.key, this.onExitRequested});

  final VoidCallback? onExitRequested;

  @override
  State<StudentClientScreen> createState() => _StudentClientScreenState();
}

class _StudentClientScreenState extends State<StudentClientScreen>
    with WindowListener {
  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() async {
    final shouldHide = context.read<StudentCubit>().shouldMinimizeToTray;
    if (shouldHide) {
      await windowManager.hide();
    } else {
      widget.onExitRequested?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<StudentCubit, StudentState>(
      listenWhen: (previous, current) =>
          (!previous.isDemonstrationActive && current.isDemonstrationActive) ||
          previous.isScreenLocked != current.isScreenLocked ||
          previous.lastMessageSequence != current.lastMessageSequence,
      listener: (context, state) {
        if (state.isDemonstrationActive) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const DemonstrationViewScreen()),
          );
        }

        if (state.isScreenLocked) {
          _showLockedWindow();
        } else {
          _restoreUnlockedWindow();
        }

        final message = state.lastMessage?.trim();
        if (message != null && message.isNotEmpty) {
          _showTeacherMessage(context, message);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ученик'),
          actions: [
            BlocBuilder<StudentCubit, StudentState>(
              builder: (context, state) {
                if (!state.isConnected &&
                    !state.isConnecting &&
                    !state.isReconnecting) {
                  return const SizedBox.shrink();
                }
                return TextButton.icon(
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text(
                    'Отключиться',
                    style: TextStyle(color: Colors.red),
                  ),
                  onPressed: () => context.read<StudentCubit>().disconnect(),
                );
              },
            ),
          ],
        ),
        body: BlocBuilder<StudentCubit, StudentState>(
          builder: (context, state) {
            if (state.isScreenLocked) {
              return const _LockedScreenOverlay();
            }
            if (state.isReconnecting) {
              return _ReconnectingView(state: state);
            }
            if (state.isConnecting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.isConnected) {
              return _ConnectedView(state: state);
            }
            return _DiscoveryView(state: state);
          },
        ),
      ),
    );
  }

  Future<void> _showLockedWindow() async {
    await windowManager.show();
    await windowManager.setSkipTaskbar(false);
    await windowManager.setAlwaysOnTop(true);
    await windowManager.setFullScreen(true);
    await windowManager.focus();
  }

  Future<void> _restoreUnlockedWindow() async {
    await windowManager.setFullScreen(false);
    await windowManager.setAlwaysOnTop(false);
  }

  Future<void> _showTeacherMessage(BuildContext context, String message) async {
    await windowManager.show();
    await windowManager.setSkipTaskbar(false);
    await windowManager.setAlwaysOnTop(true);
    await windowManager.focus();

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        title: const Text('РЎРѕРѕР±С‰РµРЅРёРµ РѕС‚ РїСЂРµРїРѕРґР°РІР°С‚РµР»СЏ'),
        content: SelectableText(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );

    if (!context.mounted || context.read<StudentCubit>().state.isScreenLocked) {
      return;
    }
    await windowManager.setAlwaysOnTop(false);
  }
}

class _ReconnectingView extends StatelessWidget {
  final StudentState state;

  const _ReconnectingView({required this.state});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.wifi_off, size: 64, color: Colors.orange),
              const SizedBox(height: 16),
              Text(
                'Нет связи с Master',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                state.statusMessage ??
                    'Student Service пытается переподключиться автоматически.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.close),
                label: const Text('Остановить переподключение'),
                onPressed: () => context.read<StudentCubit>().disconnect(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoveryView extends StatelessWidget {
  final StudentState state;

  const _DiscoveryView({required this.state});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.search, size: 64, color: Colors.indigo),
              const SizedBox(height: 16),
              Text(
                'Поиск преподавателя',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Найдите занятие в локальной сети и подключитесь к нему.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              if (state.isScanning)
                const Center(child: CircularProgressIndicator())
              else
                ElevatedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Найти занятие'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: () =>
                      context.read<StudentCubit>().discoverTeachers(),
                ),
              if (state.statusMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  state.statusMessage!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              _ClassKeyTile(state: state),
              const SizedBox(height: 12),
              _AutostartTile(state: state),
              const SizedBox(height: 24),
              if (state.discoveredTeachers.isEmpty)
                const Text(
                  'Найденные занятия будут отображаться здесь',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                )
              else
                ...state.discoveredTeachers.map(
                  (teacher) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.cast_connected),
                      title: Text(teacher.name),
                      subtitle: Text('${teacher.ip}:${teacher.port}'),
                      trailing: FilledButton(
                        onPressed: () async {
                          final connected = await context
                              .read<StudentCubit>()
                              .connectToDiscoveredTeacher(teacher);
                          if (!context.mounted || connected) return;
                          _showConnectDialog(context, teacher, state.classKey);
                        },
                        child: const Text('Подключиться'),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showConnectDialog(
    BuildContext context,
    DiscoveryInfo teacher,
    String classKey,
  ) {
    final pinController = TextEditingController();
    final classKeyController = TextEditingController(text: classKey);
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Подключение к занятию'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinController,
                autofocus: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'PIN занятия',
                  hintText: 'Введите PIN преподавателя',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: classKeyController,
                decoration: const InputDecoration(
                  labelText: 'Ключ класса',
                  hintText: 'Введите постоянный ключ класса',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _connect(
                  context,
                  teacher,
                  pinController,
                  classKeyController,
                ),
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
            onPressed: () =>
                _connect(context, teacher, pinController, classKeyController),
            child: const Text('Подключиться'),
          ),
        ],
      ),
    );
  }

  void _connect(
    BuildContext context,
    DiscoveryInfo teacher,
    TextEditingController pinController,
    TextEditingController classKeyController,
  ) {
    final pin = pinController.text.trim();
    final classKey = classKeyController.text.trim();
    if (pin.isEmpty || classKey.isEmpty) return;
    Navigator.pop(context);
    context.read<StudentCubit>().connectToTeacher(
      teacher.id,
      teacher.ip,
      teacher.port,
      pin: pin,
      classKey: classKey,
    );
  }
}

class _ConnectedView extends StatelessWidget {
  final StudentState state;

  const _ConnectedView({required this.state});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle, size: 64, color: Colors.green),
                const SizedBox(height: 16),
                Text(
                  'Подключено',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  state.currentSession?.teacherName ?? 'Преподаватель',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Chip(
                  avatar: const Icon(Icons.high_quality),
                  label: Text(
                    'Стрим: ${state.streamQuality} '
                    '${state.streamMaxWidth}px / JPEG ${state.streamJpegQuality}',
                  ),
                ),
                const SizedBox(height: 24),
                if (state.isDemonstrationActive)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.live_tv, color: Colors.red),
                      title: const Text('Идет демонстрация'),
                      trailing: const Icon(Icons.arrow_forward),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DemonstrationViewScreen(),
                          ),
                        );
                      },
                    ),
                  )
                else
                  const Text('Ожидание действий преподавателя...'),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  icon: const Icon(Icons.help_outline),
                  label: const Text('Попросить помощь'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () => context.read<StudentCubit>().requestHelp(),
                ),
                if (state.statusMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(state.statusMessage!, textAlign: TextAlign.center),
                ],
                const SizedBox(height: 16),
                _ClassKeyTile(state: state),
                const SizedBox(height: 12),
                _AutostartTile(state: state),
                if (state.lastRemoteInput != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.keyboard_command_key),
                      title: const Text('Последний удаленный ввод'),
                      subtitle: Text(state.lastRemoteInput!),
                    ),
                  ),
                ],
                if (state.lastMessage != null) ...[
                  const SizedBox(height: 24),
                  Card(
                    color: Colors.indigo.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Text(
                        'Сообщение: ${state.lastMessage}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClassKeyTile extends StatelessWidget {
  final StudentState state;

  const _ClassKeyTile({required this.state});

  @override
  Widget build(BuildContext context) {
    final hasKey = state.classKey.trim().isNotEmpty;

    return Card(
      child: ListTile(
        leading: Icon(hasKey ? Icons.vpn_key : Icons.vpn_key_off),
        title: const Text('Ключ класса'),
        subtitle: Text(
          hasKey
              ? 'Сохранен локально и будет отправлен при подключении.'
              : 'Введите ключ, который показан в Master Console.',
        ),
        trailing: TextButton(
          onPressed: () => _showStudentClassKeyDialog(context, state.classKey),
          child: Text(hasKey ? 'Изменить' : 'Задать'),
        ),
      ),
    );
  }
}

void _showStudentClassKeyDialog(BuildContext context, String initialValue) {
  final controller = TextEditingController(text: initialValue);
  showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Ключ класса'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Постоянный ключ класса',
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
            context.read<StudentCubit>().updateClassKey(controller.text);
            Navigator.pop(context);
          },
          child: const Text('Сохранить'),
        ),
      ],
    ),
  );
}

class _AutostartTile extends StatelessWidget {
  final StudentState state;

  const _AutostartTile({required this.state});

  @override
  Widget build(BuildContext context) {
    if (!state.isAutostartSupported) {
      return const SizedBox.shrink();
    }

    return Card(
      child: SwitchListTile(
        secondary: const Icon(Icons.start),
        title: const Text('Запускать при входе в Windows'),
        subtitle: const Text(
          'Student Service будет стартовать автоматически для текущего пользователя.',
        ),
        value: state.isAutostartEnabled,
        onChanged: (value) =>
            context.read<StudentCubit>().setAutostartEnabled(value),
      ),
    );
  }
}

class _LockedScreenOverlay extends StatelessWidget {
  const _LockedScreenOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.indigo.shade900,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, size: 80, color: Colors.white70),
            SizedBox(height: 16),
            Text(
              'Экран заблокирован',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Ожидайте разблокировки от преподавателя',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

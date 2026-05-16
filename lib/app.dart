import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:window_manager/window_manager.dart';

import 'features/student/cubit/student_cubit.dart';
import 'features/student/student_client_screen.dart';
import 'features/teacher/cubit/teacher_cubit.dart';
import 'features/teacher/teacher_dashboard_screen.dart';
import 'router.dart';

class RemoteClassApp extends StatelessWidget {
  const RemoteClassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RemoteClass',
      debugShowCheckedModeBanner: false,
      theme: buildRemoteClassTheme(),
      routerConfig: appRouter,
    );
  }
}

class RemoteClassMasterApp extends StatelessWidget {
  const RemoteClassMasterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RemoteClass Master',
      debugShowCheckedModeBanner: false,
      theme: buildRemoteClassTheme(),
      home: BlocProvider(
        create: (_) => TeacherCubit(),
        child: const TeacherDashboardScreen(),
      ),
    );
  }
}

class RemoteClassStudentApp extends StatefulWidget {
  const RemoteClassStudentApp({
    super.key,
    this.startHidden = false,
  });

  final bool startHidden;

  @override
  State<RemoteClassStudentApp> createState() => _RemoteClassStudentAppState();
}

class _RemoteClassStudentAppState extends State<RemoteClassStudentApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RemoteClass Student Service',
      debugShowCheckedModeBanner: false,
      theme: buildRemoteClassTheme(),
      home: _StudentShell(startHidden: widget.startHidden),
    );
  }
}

class _StudentShell extends StatefulWidget {
  const _StudentShell({required this.startHidden});

  final bool startHidden;

  @override
  State<_StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<_StudentShell> {
  late final StudentCubit _cubit;

  @override
  void initState() {
    super.initState();

    _cubit = StudentCubit(
      onShowWindow: _showWindow,
      onExitRequested: _exitApp,
    );

    if (widget.startHidden) {
      windowManager.hide();
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _showWindow() async {
    await windowManager.show();
    await windowManager.focus();
  }

  void _exitApp() {
    windowManager.destroy();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: StudentClientScreen(onExitRequested: _exitApp),
    );
  }
}

ThemeData buildRemoteClassTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
    useMaterial3: true,
  );
}

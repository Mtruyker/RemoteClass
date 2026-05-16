import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'features/role_selection/cubit/role_selection_cubit.dart';
import 'features/role_selection/role_selection_screen.dart';
import 'features/teacher/cubit/teacher_cubit.dart';
import 'features/teacher/teacher_dashboard_screen.dart';
import 'features/student/cubit/student_cubit.dart';
import 'features/student/student_client_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => BlocProvider(
        create: (_) => RoleSelectionCubit(),
        child: const RoleSelectionScreen(),
      ),
    ),
    GoRoute(
      path: '/teacher',
      builder: (context, state) => BlocProvider(
        create: (_) => TeacherCubit(),
        child: const TeacherDashboardScreen(),
      ),
    ),
    GoRoute(
      path: '/student',
      builder: (context, state) => BlocProvider(
        create: (_) => StudentCubit(),
        child: const StudentClientScreen(onExitRequested: null),
      ),
    ),
  ],
);

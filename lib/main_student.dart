import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();

  const windowOptions = WindowOptions(
    size: Size(800, 600),
    minimumSize: Size(600, 400),
    center: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: false,
    title: 'RemoteClass Student Service',
    titleBarStyle: TitleBarStyle.normal,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    final startHidden = args.contains('--hidden') || args.contains('-h');
    if (!startHidden) {
      await windowManager.show();
      await windowManager.focus();
    }

    runApp(RemoteClassStudentApp(startHidden: startHidden));
  });
}

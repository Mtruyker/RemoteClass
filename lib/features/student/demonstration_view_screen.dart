import 'package:flutter/material.dart';

class DemonstrationViewScreen extends StatelessWidget {
  const DemonstrationViewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.live_tv, size: 100, color: Colors.white24),
            const SizedBox(height: 16),
            Text(
              'Демонстрация экрана преподавателя',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              'Здесь будет отображаться поток экрана учителя.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 24),
            const Text(
              'TODO: реализовать декодинг и отображение видео-потока',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              icon: const Icon(Icons.fullscreen_exit),
              label: const Text('Выйти из демонстрации'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

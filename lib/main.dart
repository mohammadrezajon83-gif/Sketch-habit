import 'package:flutter/material.dart';

void main() {
  runApp(const SketchHabitApp());
}

class SketchHabitApp extends StatelessWidget {
  const SketchHabitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sketch Habit',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.orange,
        useMaterial3: true,
      ),
      home: const BuildTestScreen(),
    );
  }
}

class BuildTestScreen extends StatefulWidget {
  const BuildTestScreen({super.key});

  @override
  State<BuildTestScreen> createState() => _BuildTestScreenState();
}

class _BuildTestScreenState extends State<BuildTestScreen> {
  int _taps = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sketch Habit')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_fire_department,
                size: 80, color: Colors.orange),
            const SizedBox(height: 16),
            const Text('Build works!', style: TextStyle(fontSize: 24)),
            const SizedBox(height: 8),
            Text('Taps: $_taps'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _taps++),
        child: const Icon(Icons.add),
      ),
    );
  }
}

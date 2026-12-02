import 'package:material_ui/material_ui.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CallStoperApp());
}

class CallStoperApp extends StatelessWidget {
  const CallStoperApp({super.key});

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF10B981);

    return MaterialApp(
      title: 'CallStoper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          brightness: Brightness.dark,
          surface: const Color(0xFF0A101D),
        ),
        scaffoldBackgroundColor: const Color(0xFF070B14),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0D1422),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white12),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

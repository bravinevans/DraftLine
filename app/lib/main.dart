import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DraftLineApp());
}

class DraftLineApp extends StatelessWidget {
  const DraftLineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DraftLine',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFCFBF7),
        colorScheme: const ColorScheme.light(
          surface: Color(0xFFFCFBF7),
          onSurface: Color(0xFF18181B),
          primary: Color(0xFF18181B),
          onPrimary: Color(0xFFFCFBF7),
          outline: Color(0xFFD4D2CA),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121316),
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF121316),
          onSurface: Color(0xFFEAE6DF),
          primary: Color(0xFFEAE6DF),
          onPrimary: Color(0xFF121316),
          outline: Color(0xFF2B2E36),
        ),
      ),
      themeMode: ThemeMode.system,
      home: const StudioBootScreen(),
    );
  }
}

class StudioBootScreen extends StatelessWidget {
  const StudioBootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const sampleBlock = ScriptBlock(
      id: 'init-1',
      type: BlockType.sceneHeading,
      text: 'INT. STUDIO - NIGHT',
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'DraftLine',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.3),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'STUDIO ENGINE READY',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              sampleBlock.text,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

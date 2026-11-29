import 'package:material_ui/material_ui.dart';
import 'package:screenplay_core/screenplay_core.dart';
import 'data/script_repository.dart';
import 'screens/breakdown_screen.dart';
import 'screens/corkboard_screen.dart';
import 'screens/project_hub_screen.dart';
import 'services/monetization_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DraftLineApp());
}

class DraftLineApp extends StatefulWidget {
  const DraftLineApp({
    super.key,
    this.repository,
    this.monetization,
  });

  final ScriptRepository? repository;
  final MonetizationService? monetization;

  @override
  State<DraftLineApp> createState() => _DraftLineAppState();
}

class _DraftLineAppState extends State<DraftLineApp> {
  late final ScriptRepository _repository;
  late final MonetizationService _monetization;
  final ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ScriptRepository();
    _monetization = widget.monetization ?? MonetizationService();
    _monetization.init();
  }

  @override
  void dispose() {
    if (widget.monetization == null) {
      _monetization.dispose();
    }
    super.dispose();
  }

  Future<Screenplay?> _openProCorkboard(
    BuildContext context,
    Screenplay script,
  ) async {
    if (!_monetization.isPro) {
      await _showProUpgradeSheet(context);
      if (!_monetization.isPro) return null;
    }
    if (!context.mounted) return null;
    final updated = await Navigator.push<Screenplay>(
      context,
      MaterialPageRoute(
        builder: (_) => CorkboardScreen(script: script),
      ),
    );
    if (updated != null) {
      await _repository.save(updated);
    }
    return updated;
  }

  Future<Screenplay?> _openProBreakdown(
    BuildContext context,
    Screenplay script,
  ) async {
    if (!_monetization.isPro) {
      await _showProUpgradeSheet(context);
      if (!_monetization.isPro) return null;
    }
    if (!context.mounted) return null;
    final updated = await Navigator.push<Screenplay>(
      context,
      MaterialPageRoute(
        builder: (_) => BreakdownScreen(script: script),
      ),
    );
    if (updated != null) {
      await _repository.save(updated);
    }
    return updated;
  }

  Future<void> _showProUpgradeSheet(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('DraftLine Pro Studio'),
        content: const Text(
          'Scene Index Cards (Corkboard), Script Breakdown Tagging, Final Draft (.fdx) Export, Custom PDF Watermarks, and Industry Revision Colors are included in Lifetime Pro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not Now'),
          ),
          OutlinedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _monetization.unlockPro();
            },
            child: const Text('Preview Pro'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _monetization.purchaseLifetimePro();
            },
            child: const Text('Unlock Lifetime Pro'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DraftLine',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFEEECE4),
        colorScheme: const ColorScheme.light(
          surface: Color(0xFFFAF8F2),
          surfaceContainerLow: Color(0xFFEEECE4),
          surfaceContainerLowest: Color(0xFFFFFFFF),
          onSurface: Color(0xFF18181B),
          primary: Color(0xFF18181B),
          onPrimary: Color(0xFFFAF8F2),
          outline: Color(0xFFD5D1C5),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0E0F12),
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF16181D),
          surfaceContainerLow: Color(0xFF0E0F12),
          surfaceContainerLowest: Color(0xFF1C1F26),
          onSurface: Color(0xFFEAE6DF),
          primary: Color(0xFFEAE6DF),
          onPrimary: Color(0xFF121316),
          outline: Color(0xFF2B2E36),
        ),
      ),
      themeMode: _themeMode,
      home: Builder(
        builder: (navContext) => ProjectHubScreen(
          repository: _repository,
          monetization: _monetization,
          onOpenCorkboard: (s) => _openProCorkboard(navContext, s),
          onOpenBreakdown: (s) => _openProBreakdown(navContext, s),
        ),
      ),
    );
  }
}

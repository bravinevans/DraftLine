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
          if (_monetization.canStartPreview)
            OutlinedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _monetization.startPreview();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        '5-minute one-time Pro Studio preview activated. Tap PRO PREVIEW anytime to end or upgrade.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Preview Pro'),
            ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final started = await _monetization.purchaseLifetimePro();
              if (!started && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Google Play Billing unavailable right now. Check your connection and try again.',
                    ),
                  ),
                );
              }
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
        scaffoldBackgroundColor: const Color(0xFFFAFAFA),
        colorScheme: const ColorScheme.light(
          surface: Color(0xFFFAFAFA),
          surfaceContainerLow: Color(0xFFF4F4F5),
          surfaceContainerLowest: Color(0xFFFFFFFF),
          onSurface: Color(0xFF09090B),
          primary: Color(0xFF09090B),
          onPrimary: Color(0xFFFAFAFA),
          outline: Color(0xFFE4E4E7),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF09090B),
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF121215),
          surfaceContainerLow: Color(0xFF09090B),
          surfaceContainerLowest: Color(0xFF18181B),
          onSurface: Color(0xFFFAFAFA),
          primary: Color(0xFFFAFAFA),
          onPrimary: Color(0xFF09090B),
          outline: Color(0xFF27272A),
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

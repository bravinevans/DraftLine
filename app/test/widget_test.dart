import 'package:draftline/data/script_repository.dart';
import 'package:draftline/main.dart';
import 'package:draftline/services/monetization_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screenplay_core/screenplay_core.dart';

class _InMemoryRepository extends ScriptRepository {
  _InMemoryRepository() {
    _items = [createStarterScript()];
  }

  late List<Screenplay> _items;

  @override
  Future<List<Screenplay>> loadAll() async => List<Screenplay>.from(_items);

  @override
  Future<void> save(Screenplay script) async {
    _items.removeWhere((s) => s.id == script.id);
    _items.insert(0, script);
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((s) => s.id == id);
  }
}

class _TestMonetization extends MonetizationService {
  @override
  Future<void> init() async {}
}

void main() {
  testWidgets('DraftLine loads starter script and opens studio editor', (tester) async {
    final repo = _InMemoryRepository();
    final monetization = _TestMonetization();

    await tester.pumpWidget(
      DraftLineApp(repository: repo, monetization: monetization),
    );
    await tester.pumpAndSettle();

    expect(find.text('DraftLine'), findsOneWidget);
    expect(find.text('THE LAST TRAIN OUT'), findsOneWidget);

    await tester.tap(find.text('THE LAST TRAIN OUT'));
    await tester.pumpAndSettle();

    expect(find.text('INT. SUBWAY CAR - NIGHT'), findsOneWidget);
    expect(find.text('MAYA'), findsOneWidget);
  });
}

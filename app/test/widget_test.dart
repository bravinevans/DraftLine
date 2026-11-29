import 'package:draftline/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DraftLine boots cleanly with studio heading', (tester) async {
    await tester.pumpWidget(const DraftLineApp());
    expect(find.text('DraftLine'), findsOneWidget);
    expect(find.text('INT. STUDIO - NIGHT'), findsOneWidget);
  });
}

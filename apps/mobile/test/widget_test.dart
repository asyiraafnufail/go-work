import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:go_work_mobile/main.dart';

void main() {
  testWidgets('GoWorkApp renders Phase 0 foundation screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: GoWorkApp()));
    await tester.pumpAndSettle();

    expect(find.text('Go-Work Attendance'), findsOneWidget);
    expect(find.text('Phase 0 — Project Foundation'), findsOneWidget);
  });
}

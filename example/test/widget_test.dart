import 'package:flutter_test/flutter_test.dart';

import 'package:app_toolbox_example/main.dart';

void main() {
  testWidgets('example opens the toolbox and updates app state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('Page state counter: 0'), findsOneWidget);
    await tester.tap(find.text('Increment'));
    await tester.pump();
    expect(find.text('Page state counter: 1'), findsOneWidget);

    await tester.tap(find.byTooltip('Open app toolbox'));
    await tester.pump();
    expect(find.text('Runtime toolbox'), findsOneWidget);
  });
}

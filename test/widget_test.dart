import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kari/main.dart';

void main() {
  testWidgets('Karigar can be added and opened', (tester) async {
    await tester.pumpWidget(
      const KariApp(useFirestore: false, requireAuth: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Karigar List'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_add_alt_1));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Ramesh');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Ramesh'), findsOneWidget);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('कारीगर से प्राप्त'), findsOneWidget);
    expect(find.text('कारीगर ने लिया'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();

    expect(find.text('Purity optional'), findsOneWidget);
  });
}

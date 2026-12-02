import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/main.dart';

void main() {
  testWidgets('app shell renders', (tester) async {
    await tester.pumpWidget(const MahfazaApp());
    expect(find.text('Mahfaza'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:flea_market/main.dart';

void main() {
  testWidgets('FleaMarket app initializes properly', (WidgetTester tester) async {
    await tester.pumpWidget(const FleaMarketApp());
    expect(find.byType(FleaMarketApp), findsOneWidget);
  });
}

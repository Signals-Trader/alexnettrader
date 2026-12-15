import 'package:flutter_test/flutter_test.dart';
import 'package:market_analysis_app/main.dart';

void main() {
  testWidgets('NEXUS app renders header', (WidgetTester tester) async {
    await tester.pumpWidget(const MarketAnalysisApp());
    expect(find.text('NEXUS'), findsOneWidget);
  });
}

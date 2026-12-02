import 'package:flutter_test/flutter_test.dart';
import 'package:untitled1/main.dart';

void main() {
  testWidgets('приложение стартует с приветственного экрана', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Начать показ'), findsOneWidget);
  });
}

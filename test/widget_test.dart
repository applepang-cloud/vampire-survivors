import 'package:flutter_test/flutter_test.dart';

import 'package:flame_game/main.dart';

void main() {
  testWidgets('App boots with the start overlay', (WidgetTester tester) async {
    await tester.pumpWidget(const GameApp());
    await tester.pump();
    expect(find.text('대원 선택'), findsOneWidget);
    expect(find.text('VAMPIRE SURVIVORS'), findsOneWidget);
  });
}

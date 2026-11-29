import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:super_lario/game/lario_world.dart';
import 'package:super_lario/ui/game_hud.dart';

void main() {
  testWidgets('GameHud displays Super Lario start overlay and score', (
    WidgetTester tester,
  ) async {
    var started = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameHud(
            snapshot: const HudSnapshot(
              status: GameStatus.ready,
              score: 0,
              coins: 0,
              lives: 3,
            ),
            showTouchControls: false,
            onToggleTouchControls: () {},
            onStartOrRetry: () => started = true,
            onMoveLeft: (_) {},
            onMoveRight: (_) {},
            onMoveUp: (_) {},
            onMoveDown: (_) {},
            onJumpChanged: (_) {},
            onRunChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('SUPER LARIO 3D'), findsOneWidget);
    expect(find.text('EMPEZAR'), findsOneWidget);
    expect(find.text('1-1'), findsOneWidget);
    expect(find.text('COINS'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('00'), findsNothing);
    expect(find.text('LIVES'), findsOneWidget);
    expect(find.text('LARIO'), findsNothing);
    expect(find.text('TIME'), findsNothing);

    await tester.tap(find.text('EMPEZAR'));
    expect(started, isTrue);
  });
}

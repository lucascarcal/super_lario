import 'package:flutter_test/flutter_test.dart';
import 'package:super_lario/game/lario_world.dart';

void main() {
  group('LarioWorld', () {
    test('moves horizontally and jumps cleanly on ground', () {
      final world = LarioWorld()..start();
      expect(world.status, GameStatus.playing);

      for (int i = 0; i < 20; i++) {
        world.step(1 / 60, const PlayerInput(moveX: 1));
      }
      expect(world.player.x, greaterThan(1.0));
      expect(world.player.onGround, isTrue);

      world.step(
        1 / 60,
        const PlayerInput(jumpJustPressed: true, jumpHeld: true),
      );
      expect(world.player.vy, greaterThan(10.0));
      expect(world.player.onGround, isFalse);

      for (int i = 0; i < 90; i++) {
        world.step(1 / 60, const PlayerInput());
      }
      expect(world.player.onGround, isTrue);
      expect(world.player.y, closeTo(0.0, 0.01));
    });

    test('bumping a question block from underneath awards coin and score', () {
      final world = LarioWorld()..start();
      final qBlock = world.blocks.firstWhere(
        (b) => b.kind == BlockKind.question && b.x == 6.0,
      );

      world.player
        ..x = qBlock.x
        ..y = qBlock.minY - PlayerState.height - 0.05
        ..vy = 8.0
        ..onGround = false;

      world.step(1 / 60, const PlayerInput(jumpHeld: true));

      expect(qBlock.kind, BlockKind.usedQuestion);
      expect(qBlock.hasCoin, isFalse);
      expect(world.coinCount, 1);
      expect(world.score, 200);
      expect(world.coins.any((c) => c.isPopup), isTrue);
    });

    test('stomping an enemy defeats it and bounces player', () {
      final world = LarioWorld()..start();
      final enemy = world.enemies.first;

      world.player
        ..x = enemy.x
        ..y = enemy.y + EnemyEntity.height - 0.1
        ..vy = -4.0
        ..onGround = false;

      world.step(1 / 60, const PlayerInput());

      expect(enemy.alive, isFalse);
      expect(world.player.vy, greaterThan(5.0));
      expect(world.score, greaterThanOrEqualTo(100));
    });

    test('reaching the flagpole completes the course', () {
      final world = LarioWorld()..start();
      world.player
        ..x = LarioWorld.flagpoleX
        ..y = 0.0
        ..z = 0.0;

      world.step(1 / 60, const PlayerInput());

      expect(world.status, GameStatus.won);
      expect(world.score, greaterThanOrEqualTo(1000));
    });
  });
}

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

    test('can jump over the second pipe', () {
      final world = LarioWorld()..start();
      world.enemies.firstWhere((enemy) => enemy.id == 'e2').alive = false;
      world.player.x = 24.0;

      for (int i = 0; i < 42; i++) {
        world.step(
          1 / 60,
          PlayerInput(
            moveX: 1,
            jumpHeld: true,
            jumpJustPressed: i == 0,
            runHeld: true,
          ),
        );
      }

      expect(world.player.x, greaterThan(26.5));
    });

    test('down on a pipe travels to the next pipe in order', () {
      final world = LarioWorld()..start();
      final pipes =
          world.blocks.where((block) => block.kind == BlockKind.pipe).toList()
            ..sort((a, b) => a.x.compareTo(b.x));
      final firstPipe = pipes[0];
      final nextPipe = pipes[1];
      world.player
        ..x = firstPipe.x
        ..y = firstPipe.maxY
        ..z = firstPipe.z
        ..onGround = true;

      world.step(1 / 60, const PlayerInput(moveZ: 1));
      expect(world.player.travelingThroughPipe, isTrue);

      for (int i = 0; i < 80; i++) {
        world.step(1 / 60, const PlayerInput(moveZ: 1));
      }

      expect(world.player.travelingThroughPipe, isFalse);
      expect(world.player.x, nextPipe.x);
      expect(world.player.y, nextPipe.maxY);
      expect(world.player.onGround, isTrue);

      world.step(1 / 60, const PlayerInput());
      world.step(1 / 60, const PlayerInput(moveZ: 1));
      expect(world.player.travelingThroughPipe, isFalse);
      expect(world.player.x, nextPipe.x);
    });

    test('can cross the final pit in the extended course', () {
      final world = LarioWorld()..start();
      world.enemies.firstWhere((enemy) => enemy.id == 'e6').alive = false;
      world.player.x = 97.5;

      for (int i = 0; i < 60; i++) {
        world.step(
          1 / 60,
          PlayerInput(
            moveX: 1,
            jumpHeld: true,
            jumpJustPressed: i == 0,
            runHeld: true,
          ),
        );
      }

      expect(world.player.x, greaterThan(103.0));
      expect(world.player.onGround, isTrue);
    });

    test('replaces the old staircase with obstacles through the middle', () {
      final world = LarioWorld();
      final stairBlocks = world.blocks.where(
        (block) => block.kind == BlockKind.stair,
      );
      final pipes = world.blocks.where(
        (block) => block.kind == BlockKind.pipe,
      );
      final raisedFinalBlocks = world.blocks.where(
        (block) => block.x >= 106.0 && block.x <= 108.4,
      );

      expect(stairBlocks.every((block) => block.x >= 115.0), isTrue);
      expect(pipes, hasLength(2));
      expect(pipes.every((block) => block.x < 30.0), isTrue);
      expect(world.enemies.any((enemy) => enemy.id == 'e8'), isTrue);
      expect(raisedFinalBlocks.every((block) => block.minY >= 4.9), isTrue);
    });

    test('can jump past the raised final blocks and pipe', () {
      final world = LarioWorld()..start();
      world.enemies.firstWhere((enemy) => enemy.id == 'e6').alive = false;
      world.player.x = 103.0;

      for (int i = 0; i < 15; i++) {
        world.step(1 / 60, const PlayerInput(moveX: 1, runHeld: true));
      }

      for (int i = 0; i < 60; i++) {
        world.step(
          1 / 60,
          PlayerInput(
            moveX: 1,
            jumpHeld: true,
            jumpJustPressed: i == 0,
            runHeld: true,
          ),
        );
      }

      expect(world.player.x, greaterThan(112.0));
    });

    test('second pit bricks leave headroom for a jump', () {
      final world = LarioWorld()..start();
      world.player
        ..x = 40.15
        ..onGround = true;

      for (int i = 0; i < 18; i++) {
        world.step(
          1 / 60,
          PlayerInput(jumpHeld: true, jumpJustPressed: i == 0),
        );
      }

      expect(world.player.y, greaterThan(2.5));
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

      expect(world.status, GameStatus.playing);
      expect(world.player.slidingOnFlagpole, isTrue);
      expect(world.flagHeight, 6.2);

      for (int i = 0; i < 60; i++) {
        world.step(1 / 60, const PlayerInput());
      }

      expect(world.status, GameStatus.won);
      expect(world.player.y, 0.0);
      expect(world.flagHeight, 1.2);
      expect(world.score, greaterThanOrEqualTo(1000));
    });
  });
}

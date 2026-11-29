import 'dart:math' as math;

enum GameStatus { ready, playing, won, gameOver }

enum BlockKind { ground, brick, question, usedQuestion, pipe, stair, castle }

class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  static const zero = Vec3(0, 0, 0);
}

class PlayerInput {
  const PlayerInput({
    this.moveX = 0,
    this.moveZ = 0,
    this.jumpHeld = false,
    this.jumpJustPressed = false,
    this.runHeld = false,
  });

  final double moveX;
  final double moveZ;
  final bool jumpHeld;
  final bool jumpJustPressed;
  final bool runHeld;
}

class PlatformBlock {
  PlatformBlock({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.z,
    required this.width,
    required this.height,
    required this.depth,
    this.hasCoin = false,
    this.isSolid = true,
  });

  final String id;
  BlockKind kind;
  final double x;
  final double y;
  final double z;
  final double width;
  final double height;
  final double depth;
  bool hasCoin;
  final bool isSolid;
  double bumpTimer = 0;

  double get minX => x - width * 0.5;
  double get maxX => x + width * 0.5;
  double get minY => y - height * 0.5;
  double get maxY => y + height * 0.5;
  double get minZ => z - depth * 0.5;
  double get maxZ => z + depth * 0.5;

  double get bumpOffset =>
      bumpTimer > 0 ? math.sin((bumpTimer / 0.22) * math.pi) * 0.28 : 0.0;
}

class CoinEntity {
  CoinEntity({
    required this.id,
    required this.x,
    required this.y,
    required this.z,
    this.isPopup = false,
  });

  final String id;
  double x;
  double y;
  double z;
  final bool isPopup;
  bool collected = false;
  double spinAngle = 0;
  double popupTimer = 0;
}

class EnemyEntity {
  EnemyEntity({
    required this.id,
    required this.x,
    required this.y,
    required this.z,
    required this.minX,
    required this.maxX,
    this.vx = 2.2,
  });

  final String id;
  double x;
  double y;
  double z;
  final double minX;
  final double maxX;
  double vx;
  bool alive = true;
  double squashTimer = 0;

  static const double halfWidth = 0.45;
  static const double height = 0.85;
  static const double halfDepth = 0.45;
}

class _PipeTravel {
  _PipeTravel({
    required this.source,
    required this.destination,
    required this.startY,
  });

  final PlatformBlock source;
  final PlatformBlock destination;
  final double startY;
  double elapsed = 0.0;
}

class PlayerState {
  double x = 0;
  double y = 0;
  double z = 0;
  double vx = 0;
  double vy = 0;
  double vz = 0;
  double facingAngle = math.pi * 0.5;
  bool onGround = false;
  bool slidingOnFlagpole = false;
  bool travelingThroughPipe = false;
  double coyoteTimer = 0;
  double jumpBufferTimer = 0;
  double walkCycle = 0;
  double invulnTimer = 0;

  static const double halfWidth = 0.36;
  static const double height = 1.45;
  static const double halfDepth = 0.36;

  double get centerY => y + height * 0.5;
}

class LarioWorld {
  LarioWorld() {
    reset();
  }

  static const double gravity = -34.0;
  static const double jumpVelocity = 14.8;
  static const double stompBounceVelocity = 11.2;
  static const double walkSpeed = 6.8;
  static const double runSpeed = 10.2;
  static const double laneHalfBound = 2.4;
  static const double flagpoleX = 124.5;
  static const double _pipeTravelDuration = 1.2;
  static const double _pipeInteriorY = 0.15;

  GameStatus status = GameStatus.ready;
  final PlayerState player = PlayerState();
  final List<PlatformBlock> blocks = [];
  final List<CoinEntity> coins = [];
  final List<EnemyEntity> enemies = [];

  int score = 0;
  int coinCount = 0;
  int lives = 3;
  double timeLeft = 300.0;
  double elapsedTime = 0.0;
  double flagHeight = 6.2;
  double _respawnX = 0.0;
  int _popupCounter = 0;
  bool _goalSliding = false;
  bool _pipeInputReleased = true;
  _PipeTravel? _pipeTravel;

  void start() {
    if (status == GameStatus.ready) {
      status = GameStatus.playing;
    } else if (status == GameStatus.won || status == GameStatus.gameOver) {
      reset();
      status = GameStatus.playing;
    }
  }

  void reset() {
    status = GameStatus.ready;
    score = 0;
    coinCount = 0;
    lives = 3;
    timeLeft = 300.0;
    elapsedTime = 0.0;
    flagHeight = 6.2;
    _respawnX = 0.0;
    _popupCounter = 0;
    _goalSliding = false;
    _pipeInputReleased = true;
    _pipeTravel = null;

    blocks.clear();
    coins.clear();
    enemies.clear();

    _resetPlayerAt(0.0);
    _buildLevelOneOne();
  }

  void _resetPlayerAt(double x) {
    player
      ..x = x
      ..y = 0.05
      ..z = 0.0
      ..vx = 0
      ..vy = 0
      ..vz = 0
      ..facingAngle = math.pi * 0.5
      ..onGround = true
      ..slidingOnFlagpole = false
      ..travelingThroughPipe = false
      ..coyoteTimer = 0.12
      ..jumpBufferTimer = 0
      ..walkCycle = 0
      ..invulnTimer = 0;
  }

  void _buildLevelOneOne() {
    // Ground segments (top at y = 0.0) with two Mario-style pits.
    _addGroundSegment('g1', startX: -4.0, endX: 20.0);
    _addGroundSegment('g2', startX: 23.0, endX: 39.0);
    _addGroundSegment('g3', startX: 42.5, endX: 83.0);
    _addGroundSegment('g4', startX: 86.5, endX: 99.0);
    _addGroundSegment('g5', startX: 102.5, endX: 138.0);

    // Classic overhead brick & ?-block cluster 1
    _addBlock(BlockKind.question, 6.0, 3.6, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 8.2, 3.6, 0.0);
    _addBlock(BlockKind.question, 9.4, 3.6, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 10.6, 3.6, 0.0);
    _addBlock(BlockKind.question, 11.8, 3.6, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 13.0, 3.6, 0.0);
    _addBlock(BlockKind.question, 10.6, 6.8, 0.0, hasCoin: true);

    // Iconic green warp pipes
    _addPipe('p1', x: 16.0, height: 2.0);
    _addPipe('p2', x: 26.5, height: 2.8);

    // Keep enough headroom to jump through the second pit.
    for (int i = 0; i < 4; i++) {
      _addBlock(BlockKind.brick, 39.0 + i * 1.15, 5.5, 0.0);
    }
    _addBlock(BlockKind.question, 46.5, 3.8, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 47.7, 3.8, 0.0);
    _addBlock(BlockKind.question, 48.9, 3.8, 0.0, hasCoin: true);

    // A second section with reward blocks and a raised coin route.
    _addBlock(BlockKind.question, 79.0, 3.8, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 80.2, 3.8, 0.0);
    _addBlock(BlockKind.question, 81.4, 3.8, 0.0, hasCoin: true);
    for (int i = 0; i < 4; i++) {
      _addBlock(BlockKind.brick, 83.0 + i * 1.15, 5.5, 0.0);
    }

    _addBlock(BlockKind.brick, 89.0, 3.4, 0.0);
    _addBlock(BlockKind.question, 90.2, 3.8, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 91.4, 3.4, 0.0);
    for (int i = 0; i < 4; i++) {
      _addBlock(BlockKind.brick, 99.0 + i * 1.15, 5.5, 0.0);
    }

    _addBlock(BlockKind.question, 106.0, 5.5, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 107.2, 5.5, 0.0);
    _addBlock(BlockKind.question, 108.4, 5.5, 0.0, hasCoin: true);

    // Replace the former finish staircase with a steady obstacle section.
    _addBlock(BlockKind.question, 60.5, 3.8, 0.0, hasCoin: true);
    _addBlock(BlockKind.brick, 61.7, 3.8, 0.0);
    _addBlock(BlockKind.question, 62.9, 3.8, 0.0, hasCoin: true);

    // Final staircase and castle
    for (int step = 0; step < 5; step++) {
      for (int row = 0; row <= step; row++) {
        _addBlock(
          BlockKind.stair,
          115.0 + step * 1.15,
          0.55 + row * 1.1,
          0.0,
          width: 1.15,
          height: 1.1,
          depth: 3.4,
        );
      }
    }

    blocks.add(
      PlatformBlock(
        id: 'castle_base',
        kind: BlockKind.castle,
        x: 131.5,
        y: 2.2,
        z: 0.0,
        width: 4.8,
        height: 4.4,
        depth: 4.4,
        isSolid: false,
      ),
    );

    // Coins in fun arcs and lanes
    const coinCoords = <List<double>>[
      [3.0, 1.2, 0.0],
      [4.2, 1.2, 0.0],
      [9.4, 4.7, 0.0],
      [10.6, 4.7, 0.0],
      [11.8, 4.7, 0.0],
      [20.6, 2.2, 0.0],
      [21.5, 2.8, 0.0],
      [22.4, 2.2, 0.0],
      [29.5, 1.3, 0.9],
      [31.0, 1.3, -0.9],
      [32.5, 1.3, 0.0],
      [39.8, 4.5, 0.0],
      [41.0, 4.5, 0.0],
      [42.2, 4.5, 0.0],
      [47.7, 4.7, 0.0],
      [74.0, 1.3, 0.0],
      [78.4, 4.7, 0.0],
      [80.2, 4.7, 0.0],
      [81.4, 4.7, 0.0],
      [83.5, 4.5, 0.0],
      [85.0, 4.5, 0.0],
      [86.2, 4.5, 0.0],
      [88.2, 1.3, 0.8],
      [89.6, 1.8, 0.0],
      [91.0, 1.3, -0.8],
      [97.0, 1.3, 0.0],
      [99.8, 4.5, 0.0],
      [101.0, 4.5, 0.0],
      [102.2, 4.5, 0.0],
      [105.0, 1.3, 0.0],
      [60.5, 4.7, 0.0],
      [62.9, 4.7, 0.0],
      [66.0, 2.1, 0.8],
      [67.2, 2.6, 0.0],
      [68.4, 2.1, -0.8],
      [106.0, 6.4, 0.0],
      [108.4, 6.4, 0.0],
      [111.0, 1.4, 0.8],
      [112.2, 2.0, 0.0],
      [113.4, 1.4, -0.8],
      [121.0, 1.4, 0.0],
      [122.2, 2.0, 0.0],
      [123.4, 1.4, 0.0],
    ];
    for (int i = 0; i < coinCoords.length; i++) {
      final c = coinCoords[i];
      coins.add(CoinEntity(id: 'coin_$i', x: c[0], y: c[1], z: c[2]));
    }

    // Patrolling Shroomba enemies
    enemies.addAll([
      EnemyEntity(
        id: 'e1',
        x: 11.5,
        y: 0.0,
        z: 0.0,
        minX: 7.5,
        maxX: 14.3,
        vx: -2.0,
      ),
      EnemyEntity(
        id: 'e2',
        x: 31.0,
        y: 0.0,
        z: 0.0,
        minX: 28.2,
        maxX: 33.8,
        vx: 2.4,
      ),
      EnemyEntity(
        id: 'e3',
        x: 47.0,
        y: 0.0,
        z: 0.0,
        minX: 44.0,
        maxX: 51.2,
        vx: -2.5,
      ),
      EnemyEntity(
        id: 'e8',
        x: 66.5,
        y: 0.0,
        z: 0.0,
        minX: 64.5,
        maxX: 69.5,
        vx: 2.2,
      ),
      EnemyEntity(
        id: 'e4',
        x: 79.5,
        y: 0.0,
        z: 0.0,
        minX: 78.0,
        maxX: 81.0,
        vx: -2.1,
      ),
      EnemyEntity(
        id: 'e5',
        x: 92.0,
        y: 0.0,
        z: 0.0,
        minX: 88.0,
        maxX: 93.0,
        vx: 2.3,
      ),
      EnemyEntity(
        id: 'e6',
        x: 106.5,
        y: 0.0,
        z: 0.0,
        minX: 103.0,
        maxX: 108.5,
        vx: -2.2,
      ),
      EnemyEntity(
        id: 'e7',
        x: 118.5,
        y: 0.0,
        z: 0.0,
        minX: 116.0,
        maxX: 121.0,
        vx: 2.0,
      ),
    ]);
  }

  void _addGroundSegment(
    String id, {
    required double startX,
    required double endX,
  }) {
    final width = endX - startX;
    blocks.add(
      PlatformBlock(
        id: id,
        kind: BlockKind.ground,
        x: startX + width * 0.5,
        y: -1.5,
        z: 0.0,
        width: width,
        height: 3.0,
        depth: 6.4,
      ),
    );
  }

  void _addBlock(
    BlockKind kind,
    double x,
    double y,
    double z, {
    bool hasCoin = false,
    double width = 1.1,
    double height = 1.1,
    double depth = 1.1,
  }) {
    blocks.add(
      PlatformBlock(
        id: 'blk_${blocks.length}',
        kind: kind,
        x: x,
        y: y,
        z: z,
        width: width,
        height: height,
        depth: depth,
        hasCoin: hasCoin,
      ),
    );
  }

  void _addPipe(String id, {required double x, required double height}) {
    blocks.add(
      PlatformBlock(
        id: id,
        kind: BlockKind.pipe,
        x: x,
        y: height * 0.5,
        z: 0.0,
        width: 1.7,
        height: height,
        depth: 1.7,
      ),
    );
  }

  void step(double rawDt, PlayerInput input) {
    final dt = rawDt.clamp(0.0, 0.05);
    elapsedTime += dt;

    // Spin coins and animate block bumps even on win/ready screens.
    for (final coin in coins) {
      coin.spinAngle += dt * 4.2;
      if (coin.isPopup && !coin.collected) {
        coin.popupTimer += dt;
        coin.y += dt * 4.0;
        if (coin.popupTimer >= 0.45) {
          coin.collected = true;
        }
      }
    }
    for (final block in blocks) {
      if (block.bumpTimer > 0) {
        block.bumpTimer = math.max(0, block.bumpTimer - dt);
      }
    }
    for (final enemy in enemies) {
      if (!enemy.alive && enemy.squashTimer > 0) {
        enemy.squashTimer = math.max(0, enemy.squashTimer - dt);
      }
    }

    if (_goalSliding) {
      final nextY = player.y - dt * 5.0;
      player
        ..x = flagpoleX
        ..z = 0.0
        ..vx = 0.0
        ..vy = 0.0
        ..vz = 0.0
        ..y = math.max(0.0, nextY)
        ..onGround = nextY <= 0.0;
      flagHeight = math.max(1.2, flagHeight - dt * 6.5);
      if (player.onGround) {
        player.slidingOnFlagpole = false;
      }
      if (player.onGround && flagHeight <= 1.2) {
        _goalSliding = false;
        status = GameStatus.won;
      }
      return;
    }

    if (_pipeTravel != null) {
      _advancePipeTravel(dt);
      return;
    }

    if (status == GameStatus.won) {
      if (flagHeight > 1.2) {
        flagHeight = math.max(1.2, flagHeight - dt * 6.5);
      }
      return;
    }
    if (status != GameStatus.playing) {
      return;
    }

    timeLeft = math.max(0.0, timeLeft - dt);
    if (timeLeft <= 0) {
      status = GameStatus.gameOver;
      return;
    }

    if (player.invulnTimer > 0) {
      player.invulnTimer = math.max(0, player.invulnTimer - dt);
    }

    if (input.moveZ <= 0.2) {
      _pipeInputReleased = true;
    }
    var pipeEntryHandled = false;
    if (_pipeInputReleased && input.moveZ > 0.5 && player.onGround) {
      pipeEntryHandled = _tryStartPipeTravel();
      if (_pipeTravel != null) {
        return;
      }
    }

    // Update checkpoint after clearing pits
    if (player.x > 24.0 && player.onGround) {
      _respawnX = math.max(_respawnX, 24.0);
    }
    if (player.x > 44.0 && player.onGround) {
      _respawnX = math.max(_respawnX, 44.0);
    }
    if (player.x > 68.0 && player.onGround) {
      _respawnX = math.max(_respawnX, 68.0);
    }
    if (player.x > 88.0 && player.onGround) {
      _respawnX = math.max(_respawnX, 88.0);
    }
    if (player.x > 104.0 && player.onGround) {
      _respawnX = math.max(_respawnX, 104.0);
    }

    // Horizontal movement
    final maxSpd = input.runHeld ? runSpeed : walkSpeed;
    final targetVx = input.moveX.clamp(-1.0, 1.0) * maxSpd;
    final moveZ = pipeEntryHandled || (!_pipeInputReleased && input.moveZ > 0)
        ? 0.0
        : input.moveZ;
    final targetVz = moveZ.clamp(-1.0, 1.0) * (maxSpd * 0.72);
    final accel = player.onGround ? 38.0 : 22.0;

    player.vx = _approach(player.vx, targetVx, accel * dt);
    player.vz = _approach(player.vz, targetVz, accel * dt);

    if (player.vx.abs() > 0.25 || player.vz.abs() > 0.25) {
      player.facingAngle = math.atan2(player.vx, player.vz);
      if (player.onGround) {
        final speedNorm = math.sqrt(
          player.vx * player.vx + player.vz * player.vz,
        );
        player.walkCycle += dt * speedNorm * 1.9;
      }
    } else if (player.onGround) {
      player.walkCycle = 0;
    }

    // Coyote time & jump buffer for crisp Mario controls
    if (player.onGround) {
      player.coyoteTimer = 0.12;
    } else {
      player.coyoteTimer = math.max(0, player.coyoteTimer - dt);
    }
    if (input.jumpJustPressed) {
      player.jumpBufferTimer = 0.14;
    } else {
      player.jumpBufferTimer = math.max(0, player.jumpBufferTimer - dt);
    }

    if (player.jumpBufferTimer > 0 && player.coyoteTimer > 0) {
      player.vy = jumpVelocity;
      player.onGround = false;
      player.coyoteTimer = 0;
      player.jumpBufferTimer = 0;
    }

    // Variable jump height when button released early
    if (!input.jumpHeld && player.vy > 4.0) {
      player.vy += gravity * 1.5 * dt;
    }

    // Gravity
    player.vy = math.max(-24.0, player.vy + gravity * dt);

    // Axis-separated AABB resolution
    player.x += player.vx * dt;
    if (player.x < -3.2) {
      player.x = -3.2;
      player.vx = 0;
    }
    _resolveHorizontalX();

    player.z = (player.z + player.vz * dt).clamp(-laneHalfBound, laneHalfBound);
    _resolveHorizontalZ();

    player.y += player.vy * dt;
    player.onGround = false;
    _resolveVerticalY();

    // Pit check
    if (player.y < -6.0) {
      _damageOrLoseLife(fallDeath: true);
      return;
    }

    // Collect coins
    _checkCoins();

    // Update & collide enemies
    _updateAndCheckEnemies(dt);

    // Goal flagpole check
    if ((player.x - flagpoleX).abs() < 0.85 && player.z.abs() < 1.5) {
      _goalSliding = true;
      player
        ..slidingOnFlagpole = true
        ..x = flagpoleX
        ..z = 0.0
        ..vx = 0.0
        ..vy = 0.0
        ..vz = 0.0
        ..onGround = false;
      score += 1000 + timeLeft.round() * 5;
    }
  }

  bool _tryStartPipeTravel() {
    final source = _standingPipe();
    if (source == null) return false;

    final pipes = blocks.where((block) => block.kind == BlockKind.pipe).toList()
      ..sort((a, b) => a.x.compareTo(b.x));
    if (pipes.length < 2) return true;

    final sourceIndex = pipes.indexOf(source);
    if (sourceIndex < 0 || sourceIndex == pipes.length - 1) return true;

    final destination = pipes[sourceIndex + 1];
    _pipeTravel = _PipeTravel(
      source: source,
      destination: destination,
      startY: player.y,
    );
    _pipeInputReleased = false;
    player
      ..x = source.x
      ..y = source.maxY
      ..z = source.z
      ..vx = 0.0
      ..vy = 0.0
      ..vz = 0.0
      ..onGround = false
      ..travelingThroughPipe = true;
    return true;
  }

  PlatformBlock? _standingPipe() {
    for (final block in blocks) {
      if (block.kind != BlockKind.pipe) continue;
      if ((player.y - block.maxY).abs() > 0.08) continue;
      if ((player.x - block.x).abs() > 0.4) continue;
      if ((player.z - block.z).abs() > 0.4) continue;
      return block;
    }
    return null;
  }

  void _advancePipeTravel(double dt) {
    final travel = _pipeTravel!;
    travel.elapsed += dt;
    final halfDuration = _pipeTravelDuration * 0.5;

    if (travel.elapsed < halfDuration) {
      final progress = (travel.elapsed / halfDuration).clamp(0.0, 1.0);
      player
        ..x = travel.source.x
        ..y = travel.startY + (_pipeInteriorY - travel.startY) * progress
        ..z = travel.source.z;
    } else {
      final progress = ((travel.elapsed - halfDuration) / halfDuration).clamp(
        0.0,
        1.0,
      );
      player
        ..x = travel.destination.x
        ..y =
            _pipeInteriorY +
            (travel.destination.maxY - _pipeInteriorY) * progress
        ..z = travel.destination.z;
    }

    if (travel.elapsed >= _pipeTravelDuration) {
      player
        ..x = travel.destination.x
        ..y = travel.destination.maxY
        ..z = travel.destination.z
        ..vx = 0.0
        ..vy = 0.0
        ..vz = 0.0
        ..onGround = true
        ..travelingThroughPipe = false
        ..coyoteTimer = 0.12;
      _pipeTravel = null;
    }
  }

  void _resolveHorizontalX() {
    for (final b in blocks) {
      if (!b.isSolid) continue;
      if (!_overlapsY(b) || !_overlapsZ(b)) continue;
      if (player.x + PlayerState.halfWidth > b.minX &&
          player.x - PlayerState.halfWidth < b.maxX) {
        if (player.vx > 0) {
          player.x = b.minX - PlayerState.halfWidth;
        } else if (player.vx < 0) {
          player.x = b.maxX + PlayerState.halfWidth;
        }
        player.vx = 0;
      }
    }
  }

  void _resolveHorizontalZ() {
    for (final b in blocks) {
      if (!b.isSolid) continue;
      if (!_overlapsY(b) || !_overlapsX(b)) continue;
      if (player.z + PlayerState.halfDepth > b.minZ &&
          player.z - PlayerState.halfDepth < b.maxZ) {
        if (player.vz > 0) {
          player.z = b.minZ - PlayerState.halfDepth;
        } else if (player.vz < 0) {
          player.z = b.maxZ + PlayerState.halfDepth;
        }
        player.vz = 0;
      }
    }
  }

  void _resolveVerticalY() {
    for (final b in blocks) {
      if (!b.isSolid) continue;
      if (!_overlapsX(b) || !_overlapsZ(b)) continue;

      final playerBottom = player.y;
      final playerTop = player.y + PlayerState.height;

      if (playerTop > b.minY && playerBottom < b.maxY) {
        if (player.vy <= 0 && playerBottom >= b.maxY - 0.65) {
          player.y = b.maxY;
          player.vy = 0;
          player.onGround = true;
        } else if (player.vy > 0 && playerTop <= b.minY + 0.65) {
          player.y = b.minY - PlayerState.height;
          player.vy = -1.5;
          _onBlockHitFromBelow(b);
        }
      }
    }
  }

  void _onBlockHitFromBelow(PlatformBlock block) {
    if (block.kind == BlockKind.brick || block.kind == BlockKind.question) {
      block.bumpTimer = 0.22;
    }
    if (block.kind == BlockKind.question && block.hasCoin) {
      block.hasCoin = false;
      block.kind = BlockKind.usedQuestion;
      coinCount += 1;
      score += 200;
      coins.add(
        CoinEntity(
          id: 'popup_${_popupCounter++}',
          x: block.x,
          y: block.maxY + 0.4,
          z: block.z,
          isPopup: true,
        ),
      );
    }
  }

  void _checkCoins() {
    for (final coin in coins) {
      if (coin.collected || coin.isPopup) continue;
      final dx = player.x - coin.x;
      final dy = player.centerY - coin.y;
      final dz = player.z - coin.z;
      if (dx * dx + dy * dy + dz * dz < 0.95 * 0.95) {
        coin.collected = true;
        coinCount += 1;
        score += 100;
      }
    }
  }

  void _updateAndCheckEnemies(double dt) {
    for (final enemy in enemies) {
      if (!enemy.alive) continue;

      enemy.x += enemy.vx * dt;
      if (enemy.x <= enemy.minX) {
        enemy.x = enemy.minX;
        enemy.vx = enemy.vx.abs();
      } else if (enemy.x >= enemy.maxX) {
        enemy.x = enemy.maxX;
        enemy.vx = -enemy.vx.abs();
      }

      final overlapX =
          (player.x - enemy.x).abs() <
          (PlayerState.halfWidth + EnemyEntity.halfWidth);
      final overlapZ =
          (player.z - enemy.z).abs() <
          (PlayerState.halfDepth + EnemyEntity.halfDepth);
      final overlapY =
          player.y < enemy.y + EnemyEntity.height &&
          player.y + PlayerState.height > enemy.y;

      if (overlapX && overlapZ && overlapY) {
        final stomping =
            player.vy < 0 && player.y >= enemy.y + EnemyEntity.height * 0.42;
        if (stomping) {
          enemy.alive = false;
          enemy.squashTimer = 0.45;
          player.vy = stompBounceVelocity;
          player.onGround = false;
          score += 100;
        } else if (player.invulnTimer <= 0) {
          _damageOrLoseLife(fallDeath: false);
          return;
        }
      }
    }
  }

  void _damageOrLoseLife({required bool fallDeath}) {
    lives -= 1;
    if (lives <= 0) {
      lives = 0;
      status = GameStatus.gameOver;
      return;
    }
    if (fallDeath) {
      _resetPlayerAt(_respawnX);
      player.invulnTimer = 1.6;
    } else {
      player.invulnTimer = 1.6;
      player.vy = 8.5;
      player.vx = -4.5;
    }
  }

  bool _overlapsX(PlatformBlock b) =>
      player.x + PlayerState.halfWidth > b.minX + 0.01 &&
      player.x - PlayerState.halfWidth < b.maxX - 0.01;

  bool _overlapsY(PlatformBlock b) =>
      player.y + PlayerState.height > b.minY + 0.02 && player.y < b.maxY - 0.02;

  bool _overlapsZ(PlatformBlock b) =>
      player.z + PlayerState.halfDepth > b.minZ + 0.01 &&
      player.z - PlayerState.halfDepth < b.maxZ - 0.01;

  double _approach(double value, double target, double maxDelta) {
    if (value < target) return math.min(value + maxDelta, target);
    if (value > target) return math.max(value - maxDelta, target);
    return target;
  }
}

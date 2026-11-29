import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'lario_world.dart';
import 'trail_hero_model.dart';

/// Builds and synchronizes the `flutter_scene` 3D scene graph for [LarioWorld].
class LarioSceneController {
  LarioSceneController() : scene = Scene();

  final Scene scene;

  late final Node _playerRoot;
  late final Node _playerLeftArm;
  late final Node _playerRightArm;
  late final Node _playerLeftLeg;
  late final Node _playerRightLeg;
  late final Node _flagNode;

  final Map<String, Node> _blockNodes = {};
  final Map<String, Node> _usedBlockNodes = {};
  final Map<String, Node> _coinNodes = {};
  final Map<String, Node> _enemyNodes = {};
  final Map<int, Node> _cloudNodes = {};
  final Map<int, Node> _hillNodes = {};
  final List<_SceneParticle> _particles = [];

  final vm.Vector3 _camPos = vm.Vector3(2.5, 4.6, 11.4);
  final vm.Vector3 _camTarget = vm.Vector3(2.0, 1.8, 0.0);

  late final PhysicallyBasedMaterial _coinMaterial;
  late final PhysicallyBasedMaterial _coinReliefMaterial;
  late final PhysicallyBasedMaterial _usedBlockMaterial;
  late final PhysicallyBasedMaterial _dustMaterial;

  bool _built = false;
  bool _wasOnGround = true;
  int _previousCoinCount = 0;
  final Set<String> _previousAliveEnemies = {};

  Node _groupNode(String name, List<Node> children, {Mesh? mesh}) {
    final node = Node(name: name, mesh: mesh);
    node.addAll(children);
    return node;
  }

  void build(LarioWorld world) {
    if (_built) return;
    _built = true;

    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-0.35, -1.0, -0.45),
      color: vm.Vector3(1.0, 0.97, 0.90),
      intensity: 3.2,
      castsShadow: true,
    );

    _coinMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.80, 0.12, 1.0)
      ..metallicFactor = 0.85
      ..roughnessFactor = 0.18;
    _coinReliefMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.75, 0.43, 0.07, 1.0)
      ..metallicFactor = 0.72
      ..roughnessFactor = 0.24;

    _usedBlockMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.42, 0.28, 0.16, 1.0)
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.58;
    _dustMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.82, 0.67, 0.42, 0.72)
      ..metallicFactor = 0.0
      ..roughnessFactor = 1.0;

    _buildScenery();
    _buildBlocks(world);
    _buildFlagpole();
    _buildCoins(world);
    _buildEnemies(world);
    _buildPlayer();
    _previousCoinCount = world.coinCount;
    _previousAliveEnemies
      ..clear()
      ..addAll(world.enemies.map((enemy) => enemy.id));
    sync(world, dt: 0.0);
  }

  void resetWorldNodes(LarioWorld world) {
    for (final block in world.blocks) {
      final active = _blockNodes[block.id];
      final used = _usedBlockNodes[block.id];
      if (active != null) {
        active.visible = true;
        active.position = vm.Vector3(block.x, block.y, block.z);
      }
      if (used != null) {
        used.visible = false;
        used.position = vm.Vector3(block.x, block.y, block.z);
      }
    }
    for (final coin in world.coins) {
      final node = _ensureCoinNode(coin);
      node.visible = !coin.collected;
      node.position = vm.Vector3(coin.x, coin.y, coin.z);
    }
    for (final entry in _coinNodes.entries) {
      final exists = world.coins.any((c) => c.id == entry.key);
      if (!exists) {
        entry.value.visible = false;
      }
    }
    for (final enemy in world.enemies) {
      final node = _enemyNodes[enemy.id];
      if (node != null) {
        node.visible = true;
        node.position = vm.Vector3(enemy.x, enemy.y, enemy.z);
        node.scale = vm.Vector3.all(1.0);
      }
    }
    _previousCoinCount = world.coinCount;
    _previousAliveEnemies
      ..clear()
      ..addAll(world.enemies.map((enemy) => enemy.id));
    _wasOnGround = world.player.onGround;
    _camPos.setValues(world.player.x + 2.5, 4.6, 11.4);
    _camTarget.setValues(world.player.x + 2.0, 1.8, 0.0);
    sync(world, dt: 0.0);
  }

  void sync(LarioWorld world, {required double dt}) {
    if (!_built) return;

    // Living scenery: drifting clouds and subtly swaying hills.
    for (final entry in _cloudNodes.entries) {
      final nextX =
          (entry.value.position.x + dt * (0.08 + entry.key * 0.008) + 2.0) %
              (LarioWorld.flagpoleX + 22.0) -
          2.0;
      entry.value.position = vm.Vector3(
        nextX,
        entry.value.position.y,
        entry.value.position.z,
      );
    }
    for (final entry in _hillNodes.entries) {
      entry.value.scale = vm.Vector3(
        1.4,
        1.2 + math.sin(world.elapsedTime * 0.25 + entry.key) * 0.025,
        0.65,
      );
    }

    _updateParticles(dt);

    // 1. Sync blocks (bump animation + used ?-block swap)
    for (final block in world.blocks) {
      final active = _blockNodes[block.id];
      final used = _usedBlockNodes[block.id];
      final bumpY = block.y + block.bumpOffset;

      if (block.kind == BlockKind.usedQuestion && used != null) {
        if (active != null) {
          active.visible = false;
        }
        used.visible = true;
        used.position = vm.Vector3(block.x, bumpY, block.z);
      } else if (active != null) {
        active.visible = true;
        active.position = vm.Vector3(block.x, bumpY, block.z);
      }
    }

    // 2. Sync coins (including dynamic popup coins)
    for (final coin in world.coins) {
      final node = _ensureCoinNode(coin);
      if (coin.collected) {
        node.visible = false;
      } else {
        node.visible = true;
        final bob = coin.isPopup
            ? 0.0
            : math.sin(world.elapsedTime * 3.5 + coin.x) * 0.10;
        node.position = vm.Vector3(coin.x, coin.y + bob, coin.z);
        node.rotation = vm.Quaternion.axisAngle(
          vm.Vector3(0, 1, 0),
          coin.spinAngle,
        );
      }
    }

    // 3. Sync enemies
    for (final enemy in world.enemies) {
      final node = _enemyNodes[enemy.id];
      if (node == null) continue;
      if (!enemy.alive && enemy.squashTimer <= 0) {
        node.visible = false;
      } else if (!enemy.alive) {
        node.visible = true;
        node.position = vm.Vector3(enemy.x, enemy.y, enemy.z);
        node.scale = vm.Vector3(1.25, 0.25, 1.25);
      } else {
        node.visible = true;
        final waddle = math.sin(world.elapsedTime * 10.0 + enemy.x) * 0.08;
        node.position = vm.Vector3(enemy.x, enemy.y, enemy.z);
        node.scale = vm.Vector3.all(1.0);
        node.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), waddle);
      }
    }

    // 4. Sync flagpole pennant
    _flagNode.position = vm.Vector3(
      LarioWorld.flagpoleX - 0.55,
      world.flagHeight,
      0.0,
    );
    _flagNode.rotation = vm.Quaternion.axisAngle(
      vm.Vector3(0, 1, 0),
      math.sin(world.elapsedTime * 3.2) * 0.12,
    );

    // 5. Spawn procedural particles for impacts and movement.
    final pBeforeEffects = world.player;
    if (_wasOnGround && !pBeforeEffects.onGround && pBeforeEffects.vy > 8.0) {
      // Jumping is mostly an airy action, but fast takeoff gets a little dust.
      _spawnDust(
        pBeforeEffects.x,
        pBeforeEffects.y,
        pBeforeEffects.z,
        count: 3,
      );
    }
    if (!_wasOnGround && pBeforeEffects.onGround) {
      _spawnDust(
        pBeforeEffects.x,
        pBeforeEffects.y,
        pBeforeEffects.z,
        count: 8,
      );
    }
    if (pBeforeEffects.onGround &&
        math.sqrt(
              pBeforeEffects.vx * pBeforeEffects.vx +
                  pBeforeEffects.vz * pBeforeEffects.vz,
            ) >
            3.2 &&
        ((world.elapsedTime * 12).floor() % 4 == 0)) {
      _spawnDust(
        pBeforeEffects.x,
        pBeforeEffects.y,
        pBeforeEffects.z,
        count: 1,
      );
    }
    if (world.coinCount > _previousCoinCount) {
      _spawnSpark(pBeforeEffects.x, pBeforeEffects.y + 1.0, pBeforeEffects.z);
    }
    for (final enemy in world.enemies) {
      if (!enemy.alive && _previousAliveEnemies.contains(enemy.id)) {
        _spawnDust(enemy.x, enemy.y, enemy.z, count: 7);
      }
    }
    _previousCoinCount = world.coinCount;
    _previousAliveEnemies
      ..clear()
      ..addAll(world.enemies.where((enemy) => enemy.alive).map((e) => e.id));
    _wasOnGround = pBeforeEffects.onGround;

    // 5. Sync Lario character
    final p = world.player;
    final blinkHide =
        p.invulnTimer > 0 && ((p.invulnTimer * 16).floor() % 2 == 1);
    _playerRoot.visible = !blinkHide;
    _playerRoot.position = vm.Vector3(p.x, p.y, p.z);
    final speedForward = math.sqrt(p.vx * p.vx + p.vz * p.vz);
    final leanForward = (-p.vy * 0.018 + speedForward * 0.018).clamp(
      -0.28,
      0.28,
    );
    final leanSide = (p.vx * 0.012).clamp(-0.18, 0.18);
    final yawRotation = vm.Quaternion.axisAngle(
      vm.Vector3(0, 1, 0),
      p.facingAngle,
    );
    final pitchRotation = vm.Quaternion.axisAngle(
      vm.Vector3(1, 0, 0),
      leanForward,
    );
    final rollRotation = vm.Quaternion.axisAngle(
      vm.Vector3(0, 0, 1),
      -leanSide,
    );
    _playerRoot.rotation = yawRotation * pitchRotation * rollRotation;

    if (p.slidingOnFlagpole) {
      _playerLeftArm.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        2.55,
      );
      _playerRightArm.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        -2.55,
      );
      _playerLeftLeg.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        -0.35,
      );
      _playerRightLeg.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        0.35,
      );
    } else if (!p.onGround) {
      _playerLeftArm.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        -2.2,
      );
      _playerRightArm.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        -0.4,
      );
      _playerLeftLeg.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        0.55,
      );
      _playerRightLeg.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        -0.55,
      );
    } else {
      final swing = math.sin(p.walkCycle) * 0.65;
      _playerLeftArm.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        swing,
      );
      _playerRightArm.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        -swing,
      );
      _playerLeftLeg.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        -swing,
      );
      _playerRightLeg.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(1, 0, 0),
        swing,
      );
    }

    // 6. Smooth follow camera
    final cameraMaxX = LarioWorld.flagpoleX + 2.0;
    final desiredCamX = (p.x + 2.6).clamp(0.0, cameraMaxX);
    final desiredCamY = (4.4 + math.max(0.0, p.y) * 0.35).clamp(4.0, 9.0);
    const desiredCamZ = 11.4;

    final desiredTargetX = (p.x + 2.0).clamp(-1.0, cameraMaxX);
    final desiredTargetY = (1.8 + math.max(0.0, p.y) * 0.42).clamp(1.5, 6.5);

    final smooth = dt <= 0 ? 1.0 : (1.0 - math.exp(-7.5 * dt));
    _camPos.x += (desiredCamX - _camPos.x) * smooth;
    _camPos.y += (desiredCamY - _camPos.y) * smooth;
    _camPos.z += (desiredCamZ - _camPos.z) * smooth;

    _camTarget.x += (desiredTargetX - _camTarget.x) * smooth;
    _camTarget.y += (desiredTargetY - _camTarget.y) * smooth;
    _camTarget.z = 0.0;
  }

  void _spawnDust(double x, double y, double z, {required int count}) {
    for (int i = 0; i < count; i++) {
      final angle =
          (i / count) * math.pi * 2 + math.Random().nextDouble() * 0.6;
      final speed = 0.8 + math.Random().nextDouble() * 1.4;
      _spawnParticle(
        vm.Vector3(x, y + 0.12, z),
        vm.Vector3(
          math.cos(angle) * speed,
          0.8 + math.Random().nextDouble() * 1.2,
          math.sin(angle) * speed,
        ),
        0.48,
      );
    }
  }

  void _spawnSpark(double x, double y, double z) {
    for (int i = 0; i < 20; i++) {
      final angle = (i / 10) * math.pi * 2;
      _spawnParticle(
        vm.Vector3(x, y, z),
        vm.Vector3(
          math.cos(angle) * (1.2 + (i % 3) * 0.25),
          1.8 + (i % 2) * 0.8,
          math.sin(angle) * (1.2 + (i % 3) * 0.25),
        ),
        0.36,
        color: vm.Vector4(1.0, 0.78, 0.12, 0.9),
      );
    }
  }

  void _spawnParticle(
    vm.Vector3 position,
    vm.Vector3 velocity,
    double life, {
    vm.Vector4? color,
  }) {
    final available = _particles
        .where((particle) => particle.life <= 0)
        .toList(growable: false);
    if (available.isNotEmpty) {
      final particle = available.first;
      particle
        ..life = life
        ..position.setFrom(position)
        ..velocity.setFrom(velocity)
        ..node.visible = true
        ..node.scale = vm.Vector3.all(0.12);
      return;
    }

    if (_particles.length >= 48) return;
    final material = color == null
        ? _dustMaterial
        : (PhysicallyBasedMaterial()
            ..baseColorFactor = color
            ..metallicFactor = 0.55
            ..roughnessFactor = 0.25);
    final node =
        Node(
            name: 'particle_${_particles.length}',
            mesh: Mesh(SphereGeometry(radius: 0.12), material),
          )
          ..position = position.clone()
          ..scale = vm.Vector3.all(0.12);
    scene.add(node);
    _particles.add(
      _SceneParticle(
        node: node,
        position: position.clone(),
        velocity: velocity.clone(),
        life: life,
      ),
    );
  }

  void _updateParticles(double dt) {
    for (final particle in _particles) {
      if (particle.life <= 0) continue;
      particle.life -= dt;
      if (particle.life <= 0) {
        particle.node.visible = false;
        continue;
      }
      particle.velocity.y -= 5.5 * dt;
      particle.position.setFrom(particle.position + particle.velocity * dt);
      particle.node.position = particle.position;
      final shrink = (particle.life * 0.22).clamp(0.04, 0.12);
      particle.node.scale = vm.Vector3.all(shrink);
    }
  }

  PerspectiveCamera buildCamera() {
    return PerspectiveCamera(
      position: _camPos.clone(),
      target: _camTarget.clone(),
    );
  }

  void _buildScenery() {
    final cloudMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.99, 1.0, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.9;

    final hillMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.18, 0.66, 0.24, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.78;

    // Fluffy Mario clouds along the sky lane
    for (int i = 0; i < 10; i++) {
      final cx = i * 7.5 - 2.0;
      final cy = 7.0 + (i % 3) * 1.4;
      final cz = -6.5 - (i % 2) * 2.0;
      final cloud = _groupNode('cloud_$i', [
        Node(mesh: Mesh(SphereGeometry(radius: 1.0), cloudMat)),
        Node(mesh: Mesh(SphereGeometry(radius: 0.78), cloudMat))
          ..position = vm.Vector3(-0.85, -0.18, 0.0),
        Node(mesh: Mesh(SphereGeometry(radius: 0.82), cloudMat))
          ..position = vm.Vector3(0.85, -0.15, 0.0),
      ])..position = vm.Vector3(cx, cy, cz);
      _cloudNodes[i] = cloud;
      scene.add(cloud);
    }

    // Background rolling green hills
    for (int i = 0; i < 16; i++) {
      final hx = i * 10.0 - 1.0;
      final radius = 2.6 + (i % 2) * 0.9;
      final hill =
          Node(
              name: 'hill_$i',
              mesh: Mesh(SphereGeometry(radius: radius), hillMat),
            )
            ..position = vm.Vector3(hx, -0.6, -5.6)
            ..scale = vm.Vector3(1.4, 1.2, 0.65);
      _hillNodes[i] = hill;
      scene.add(hill);
    }
  }

  void _buildBlocks(LarioWorld world) {
    final grassMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.16, 0.74, 0.22, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.70;

    final soilMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.56, 0.34, 0.16, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.88;

    final brickMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.76, 0.31, 0.15, 1.0)
      ..metallicFactor = 0.12
      ..roughnessFactor = 0.44;

    final questionMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.74, 0.10, 1.0)
      ..metallicFactor = 0.35
      ..roughnessFactor = 0.19;

    final creamMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 0.95, 0.75, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.28;

    final mortarMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.88, 0.57, 0.38, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.9;

    final grassBladeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.28, 0.62, 0.16, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.82;

    final rockMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.38, 0.25, 0.15, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.96;

    final pipeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.08, 0.48, 0.16, 1.0)
      ..metallicFactor = 0.10
      ..roughnessFactor = 0.18;

    final pipeHighlightMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.34, 0.78, 0.28, 1.0)
      ..metallicFactor = 0.04
      ..roughnessFactor = 0.22;

    final pipeInteriorMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.12, 0.32, 0.12, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.9;

    final darkMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.05, 0.08, 0.06, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.9;

    final stairMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.68, 0.44, 0.22, 1.0)
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.52;

    final castleMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.74, 0.36, 0.24, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.72;

    final roofMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.56, 0.12, 0.10, 1.0)
      ..metallicFactor = 0.10
      ..roughnessFactor = 0.56;

    final stoneTrimMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.85, 0.72, 0.54, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.84;

    for (final block in world.blocks) {
      late final Node node;
      switch (block.kind) {
        case BlockKind.ground:
          const grassH = 0.34;
          final soilH = block.height - grassH;
          final groundParts = <Node>[
            Node(
              mesh: Mesh(
                CuboidGeometry(vm.Vector3(block.width, grassH, block.depth)),
                grassMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 - grassH * 0.5, 0),
            Node(
              mesh: Mesh(
                CuboidGeometry(vm.Vector3(block.width, soilH, block.depth)),
                soilMat,
              ),
            )..position = vm.Vector3(0, -grassH * 0.5, 0),
          ];
          for (
            double x = -block.width * 0.5 + 1.0;
            x < block.width * 0.5 - 0.5;
            x += 2.6
          ) {
            for (final z in [-block.depth * 0.42, block.depth * 0.42]) {
              groundParts.addAll([
                Node(
                    mesh: Mesh(
                      CylinderGeometry(
                        bottomRadius: 0.07,
                        topRadius: 0.0,
                        height: 0.28,
                        radialSegments: 5,
                      ),
                      grassBladeMat,
                    ),
                  )
                  ..position = vm.Vector3(
                    x - 0.12,
                    block.height * 0.5 + 0.12,
                    z,
                  )
                  ..rotation = vm.Quaternion.axisAngle(
                    vm.Vector3(0, 0, 1),
                    -0.22,
                  ),
                Node(
                    mesh: Mesh(
                      CylinderGeometry(
                        bottomRadius: 0.06,
                        topRadius: 0.0,
                        height: 0.22,
                        radialSegments: 5,
                      ),
                      grassBladeMat,
                    ),
                  )
                  ..position = vm.Vector3(
                    x + 0.12,
                    block.height * 0.5 + 0.09,
                    z,
                  )
                  ..rotation = vm.Quaternion.axisAngle(
                    vm.Vector3(0, 0, 1),
                    0.26,
                  ),
              ]);
            }
          }
          for (
            double x = -block.width * 0.5 + 1.1;
            x < block.width * 0.5 - 0.5;
            x += 1.9
          ) {
            final stone =
                Node(mesh: Mesh(SphereGeometry(radius: 0.16), rockMat))
                  ..position = vm.Vector3(
                    x,
                    -0.62 + (x * 0.37).remainder(0.35),
                    block.depth * 0.5 + 0.015,
                  )
                  ..scale = vm.Vector3(1.35, 0.75, 0.45);
            groundParts.add(stone);
          }
          node = _groupNode(block.id, groundParts);
        case BlockKind.brick:
          node = _groupNode(block.id, [
            Node(
              mesh: Mesh(
                CuboidGeometry(
                  vm.Vector3(block.width, block.height, block.depth),
                ),
                brickMat,
              ),
            ),
            Node(
              mesh: Mesh(
                CuboidGeometry(vm.Vector3(block.width * 0.94, 0.045, 0.035)),
                mortarMat,
              ),
            )..position = vm.Vector3(0, 0, block.depth * 0.5 + 0.018),
            for (final x in [-block.width * 0.25, block.width * 0.25])
              Node(
                  mesh: Mesh(
                    CuboidGeometry(
                      vm.Vector3(0.04, block.height * 0.46, 0.035),
                    ),
                    mortarMat,
                  ),
                )
                ..position = vm.Vector3(
                  x,
                  block.height * (x < 0 ? 0.25 : -0.25),
                  block.depth * 0.5 + 0.018,
                ),
            Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(block.width * 0.94, 0.035, 0.035)),
                  mortarMat,
                ),
              )
              ..position = vm.Vector3(
                0,
                block.height * 0.5 - 0.02,
                block.depth * 0.5 + 0.018,
              ),
          ]);
        case BlockKind.question:
          node = _groupNode(
            block.id,
            [
              Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(0.24, 0.46, 0.08)),
                  creamMat,
                ),
              )..position = vm.Vector3(0, 0.08, block.depth * 0.5 + 0.02),
              Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(0.20, 0.16, 0.08)),
                  creamMat,
                ),
              )..position = vm.Vector3(0, -0.28, block.depth * 0.5 + 0.02),
              for (final x in [-0.40, 0.40])
                for (final y in [-0.40, 0.40])
                  Node(mesh: Mesh(SphereGeometry(radius: 0.045), creamMat))
                    ..position = vm.Vector3(x, y, block.depth * 0.5 + 0.04),
            ],
            mesh: Mesh(
              CuboidGeometry(
                vm.Vector3(block.width, block.height, block.depth),
              ),
              questionMat,
            ),
          );
          final usedNode =
              Node(
                  name: '${block.id}_used',
                  mesh: Mesh(
                    CuboidGeometry(
                      vm.Vector3(block.width, block.height, block.depth),
                    ),
                    _usedBlockMaterial,
                  ),
                )
                ..position = vm.Vector3(block.x, block.y, block.z)
                ..visible = false;
          _usedBlockNodes[block.id] = usedNode;
          scene.add(usedNode);
        case BlockKind.usedQuestion:
          node = Node(
            name: block.id,
            mesh: Mesh(
              CuboidGeometry(
                vm.Vector3(block.width, block.height, block.depth),
              ),
              _usedBlockMaterial,
            ),
          );
        case BlockKind.pipe:
          final shaftH = block.height - 0.36;
          node = _groupNode(block.id, [
            Node(
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 0.72,
                  topRadius: 0.72,
                  height: shaftH,
                ),
                pipeMat,
              ),
            )..position = vm.Vector3(0, -0.18, 0),
            Node(
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 0.88,
                  topRadius: 0.88,
                  height: 0.38,
                ),
                pipeMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 - 0.19, 0),
            Node(
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 0.48,
                  topRadius: 0.56,
                  height: 0.10,
                ),
                pipeInteriorMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 - 0.30, 0),
            Node(
              mesh: Mesh(
                TorusGeometry(radius: 0.56, tubeRadius: 0.055),
                pipeMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 - 0.14, 0),
            Node(
              mesh: Mesh(
                TorusGeometry(radius: 0.78, tubeRadius: 0.085),
                pipeHighlightMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 - 0.19, 0),
            Node(
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 0.055,
                  topRadius: 0.075,
                  height: math.max(0.35, shaftH * 0.78),
                  radialSegments: 10,
                ),
                pipeHighlightMat,
              ),
            )..position = vm.Vector3(0.36, -0.20, 0.62),
          ]);
        case BlockKind.stair:
          node = _groupNode(block.id, [
            Node(
              mesh: Mesh(
                CuboidGeometry(
                  vm.Vector3(block.width, block.height, block.depth),
                ),
                stairMat,
              ),
            ),
            Node(
              mesh: Mesh(
                CuboidGeometry(
                  vm.Vector3(block.width * 0.96, 0.06, block.depth * 0.94),
                ),
                stoneTrimMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 - 0.015, 0),
            Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(block.width * 0.96, 0.035, 0.04)),
                  mortarMat,
                ),
              )
              ..position = vm.Vector3(
                0,
                -block.height * 0.15,
                block.depth * 0.5 + 0.022,
              ),
          ]);
        case BlockKind.castle:
          node = _groupNode(block.id, [
            Node(
              mesh: Mesh(
                CuboidGeometry(
                  vm.Vector3(block.width, block.height, block.depth),
                ),
                castleMat,
              ),
            ),
            Node(
              mesh: Mesh(
                CylinderGeometry(
                  bottomRadius: 2.3,
                  topRadius: 0.15,
                  height: 2.2,
                ),
                roofMat,
              ),
            )..position = vm.Vector3(0, block.height * 0.5 + 1.1, 0),
            for (final x in [-1.4, 1.4])
              Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(0.42, 0.72, 0.16)),
                  darkMat,
                ),
              )..position = vm.Vector3(x, 0.35, block.depth * 0.5 + 0.04),
            for (final x in [-1.4, 1.4])
              Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(0.62, 0.045, 0.035)),
                  stoneTrimMat,
                ),
              )..position = vm.Vector3(x, 0.78, block.depth * 0.5 + 0.13),
            for (final x in [-1.8, 1.8])
              Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(0.38, 0.62, 0.38)),
                  stoneTrimMat,
                ),
              )..position = vm.Vector3(x, block.height * 0.5 + 0.31, 0),
            Node(
                mesh: Mesh(CuboidGeometry(vm.Vector3(1.2, 2.0, 0.25)), darkMat),
              )
              ..position = vm.Vector3(
                0,
                -block.height * 0.5 + 1.0,
                block.depth * 0.5 + 0.05,
              ),
          ]);
      }
      node.position = vm.Vector3(block.x, block.y, block.z);
      _blockNodes[block.id] = node;
      scene.add(node);
    }
  }

  void _buildFlagpole() {
    final baseMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.14, 0.66, 0.24, 1.0)
      ..roughnessFactor = 0.5;
    final poleMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.92, 0.94, 0.96, 1.0)
      ..metallicFactor = 0.75
      ..roughnessFactor = 0.2;
    final flagMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.92, 0.16, 0.16, 1.0)
      ..roughnessFactor = 0.45;

    scene.add(
      _groupNode('flagpole', [
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(1.0, 0.8, 1.0)), baseMat))
          ..position = vm.Vector3(0, 0.4, 0),
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.09, topRadius: 0.09, height: 6.8),
            poleMat,
          ),
        )..position = vm.Vector3(0, 3.8, 0),
        Node(mesh: Mesh(SphereGeometry(radius: 0.24), _coinMaterial))
          ..position = vm.Vector3(0, 7.25, 0),
      ])..position = vm.Vector3(LarioWorld.flagpoleX, 0.0, 0.0),
    );

    _flagNode = Node(
      name: 'goal_flag',
      mesh: Mesh(CuboidGeometry(vm.Vector3(1.1, 0.65, 0.1)), flagMat),
    )..position = vm.Vector3(LarioWorld.flagpoleX - 0.55, 6.2, 0.0);
    scene.add(_flagNode);
  }

  void _buildCoins(LarioWorld world) {
    for (final coin in world.coins) {
      _ensureCoinNode(coin);
    }
  }

  Node _ensureCoinNode(CoinEntity coin) {
    final existing = _coinNodes[coin.id];
    if (existing != null) return existing;

    final coinNode = Node(
      name: coin.id,
      mesh: Mesh(
        CylinderGeometry(bottomRadius: 0.34, topRadius: 0.34, height: 0.12),
        _coinMaterial,
      ),
    )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi * 0.5);

    // Tilt cylinder upright so it spins like a Mario coin.
    final wrapper = _groupNode('${coin.id}_wrap', [
      coinNode,
      Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.21, tubeRadius: 0.025),
            _coinReliefMaterial,
          ),
        )
        ..position = vm.Vector3(0, 0, 0.066)
        ..rotation = vm.Quaternion.axisAngle(
          vm.Vector3(1, 0, 0),
          math.pi * 0.5,
        ),
      Node(mesh: Mesh(SphereGeometry(radius: 0.075), _coinReliefMaterial))
        ..position = vm.Vector3(0, 0, 0.064)
        ..scale = vm.Vector3(1.0, 1.0, 0.28),
    ])..position = vm.Vector3(coin.x, coin.y, coin.z);

    _coinNodes[coin.id] = wrapper;
    scene.add(wrapper);
    return wrapper;
  }

  void _buildEnemies(LarioWorld world) {
    final capMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.38, 0.20, 0.10, 1.0)
      ..roughnessFactor = 0.76;
    final bodyMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.92, 0.80, 0.62, 1.0)
      ..roughnessFactor = 0.86;
    final footMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.22, 0.11, 0.06, 1.0)
      ..roughnessFactor = 0.9;
    final whiteMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.96, 0.91, 0.78, 1.0)
      ..roughnessFactor = 0.48;
    final eyeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.035, 0.025, 0.02, 1.0)
      ..roughnessFactor = 0.24;

    for (final enemy in world.enemies) {
      final node = _groupNode(enemy.id, [
        Node(
            mesh: Mesh(
              SphereGeometry(radius: 0.40, segments: 40, rings: 24),
              capMat,
            ),
          )
          ..position = vm.Vector3(0, 0.57, 0)
          ..scale = vm.Vector3(1.12, 0.76, 1.0),
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.29, height: 0.16), bodyMat))
          ..position = vm.Vector3(0, 0.30, 0),
        Node(mesh: Mesh(SphereGeometry(radius: 0.31), capMat))
          ..position = vm.Vector3(0, 0.59, 0.03)
          ..scale = vm.Vector3(1.05, 0.52, 0.98),
        for (final x in [-0.16, 0.16])
          Node(mesh: Mesh(SphereGeometry(radius: 0.092), whiteMat))
            ..position = vm.Vector3(x, 0.52, 0.345),
        for (final x in [-0.16, 0.16])
          Node(mesh: Mesh(SphereGeometry(radius: 0.046), eyeMat))
            ..position = vm.Vector3(x + (x < 0 ? 0.018 : -0.018), 0.52, 0.425),
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.035, height: 0.10), footMat))
          ..position = vm.Vector3(-0.15, 0.15, 0.10)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -0.35),
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.035, height: 0.10), footMat))
          ..position = vm.Vector3(0.15, 0.15, 0.10)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), 0.35),
        Node(mesh: Mesh(SphereGeometry(radius: 0.045), capMat))
          ..position = vm.Vector3(0, 0.40, 0.40),
      ])..position = vm.Vector3(enemy.x, enemy.y, enemy.z);

      _enemyNodes[enemy.id] = node;
      scene.add(node);
    }
  }

  void _buildPlayer() {
    final model = TrailHeroModel.build();
    _playerRoot = model.root;
    _playerLeftArm = model.leftArm;
    _playerRightArm = model.rightArm;
    _playerLeftLeg = model.leftLeg;
    _playerRightLeg = model.rightLeg;
    scene.add(_playerRoot);
  }
}

class _SceneParticle {
  _SceneParticle({
    required this.node,
    required this.position,
    required this.velocity,
    required this.life,
  });

  final Node node;
  final vm.Vector3 position;
  final vm.Vector3 velocity;
  double life;
}

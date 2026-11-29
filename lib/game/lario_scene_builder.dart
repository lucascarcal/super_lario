import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'lario_world.dart';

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

  final vm.Vector3 _camPos = vm.Vector3(2.5, 4.6, 11.4);
  final vm.Vector3 _camTarget = vm.Vector3(2.0, 1.8, 0.0);

  late final PhysicallyBasedMaterial _coinMaterial;
  late final PhysicallyBasedMaterial _usedBlockMaterial;

  bool _built = false;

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

    _usedBlockMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.42, 0.28, 0.16, 1.0)
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.78;

    _buildScenery();
    _buildBlocks(world);
    _buildFlagpole();
    _buildCoins(world);
    _buildEnemies(world);
    _buildPlayer();
    sync(world, dt: 0.0);
  }

  void resetWorldNodes(LarioWorld world) {
    for (final block in world.blocks) {
      final active = _blockNodes[block.id];
      final used = _usedBlockNodes[block.id];
      if (active != null) {
        active.position = vm.Vector3(block.x, block.y, block.z);
      }
      if (used != null) {
        used.position = vm.Vector3(block.x, -120, block.z);
      }
    }
    for (final coin in world.coins) {
      _ensureCoinNode(coin);
      final node = _coinNodes[coin.id];
      if (node != null) {
        node.position = vm.Vector3(coin.x, coin.y, coin.z);
      }
    }
    for (final entry in _coinNodes.entries) {
      final exists = world.coins.any((c) => c.id == entry.key);
      if (!exists) {
        entry.value.position = vm.Vector3(0, -120, 0);
      }
    }
    for (final enemy in world.enemies) {
      final node = _enemyNodes[enemy.id];
      if (node != null) {
        node.position = vm.Vector3(enemy.x, enemy.y, enemy.z);
        node.scale = vm.Vector3.all(1.0);
      }
    }
    _camPos.setValues(world.player.x + 2.5, 4.6, 11.4);
    _camTarget.setValues(world.player.x + 2.0, 1.8, 0.0);
    sync(world, dt: 0.0);
  }

  void sync(LarioWorld world, {required double dt}) {
    if (!_built) return;

    // 1. Sync blocks (bump animation + used ?-block swap)
    for (final block in world.blocks) {
      final active = _blockNodes[block.id];
      final used = _usedBlockNodes[block.id];
      final bumpY = block.y + block.bumpOffset;

      if (block.kind == BlockKind.usedQuestion && used != null) {
        if (active != null) {
          active.position = vm.Vector3(block.x, -120, block.z);
        }
        used.position = vm.Vector3(block.x, bumpY, block.z);
      } else if (active != null) {
        active.position = vm.Vector3(block.x, bumpY, block.z);
      }
    }

    // 2. Sync coins (including dynamic popup coins)
    for (final coin in world.coins) {
      final node = _ensureCoinNode(coin);
      if (coin.collected) {
        node.position = vm.Vector3(coin.x, -120, coin.z);
      } else {
        final bob = coin.isPopup
            ? 0.0
            : math.sin(world.elapsedTime * 3.5 + coin.x) * 0.10;
        node.position = vm.Vector3(coin.x, coin.y + bob, coin.z);
        node.rotation =
            vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), coin.spinAngle);
      }
    }

    // 3. Sync enemies
    for (final enemy in world.enemies) {
      final node = _enemyNodes[enemy.id];
      if (node == null) continue;
      if (!enemy.alive && enemy.squashTimer <= 0) {
        node.position = vm.Vector3(enemy.x, -120, enemy.z);
      } else if (!enemy.alive) {
        node.position = vm.Vector3(enemy.x, enemy.y, enemy.z);
        node.scale = vm.Vector3(1.25, 0.25, 1.25);
      } else {
        final waddle = math.sin(world.elapsedTime * 10.0 + enemy.x) * 0.08;
        node.position = vm.Vector3(enemy.x, enemy.y, enemy.z);
        node.scale = vm.Vector3.all(1.0);
        node.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), waddle);
      }
    }

    // 4. Sync flagpole pennant
    _flagNode.position =
        vm.Vector3(LarioWorld.flagpoleX - 0.55, world.flagHeight, 0.0);

    // 5. Sync Lario character
    final p = world.player;
    final blinkHide =
        p.invulnTimer > 0 && ((p.invulnTimer * 16).floor() % 2 == 1);
    _playerRoot.position =
        vm.Vector3(p.x, blinkHide ? -120.0 : p.y, p.z);
    _playerRoot.rotation =
        vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), p.facingAngle);

    if (!p.onGround) {
      _playerLeftArm.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -2.2);
      _playerRightArm.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.4);
      _playerLeftLeg.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.55);
      _playerRightLeg.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.55);
    } else {
      final swing = math.sin(p.walkCycle) * 0.65;
      _playerLeftArm.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), swing);
      _playerRightArm.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -swing);
      _playerLeftLeg.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -swing);
      _playerRightLeg.rotation =
          vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), swing);
    }

    // 6. Smooth follow camera
    final desiredCamX = (p.x + 2.6).clamp(0.0, 62.0);
    final desiredCamY = (4.4 + math.max(0.0, p.y) * 0.35).clamp(4.0, 9.0);
    const desiredCamZ = 11.4;

    final desiredTargetX = (p.x + 2.0).clamp(-1.0, 62.0);
    final desiredTargetY = (1.8 + math.max(0.0, p.y) * 0.42).clamp(1.5, 6.5);

    final smooth = dt <= 0 ? 1.0 : (1.0 - math.exp(-7.5 * dt));
    _camPos.x += (desiredCamX - _camPos.x) * smooth;
    _camPos.y += (desiredCamY - _camPos.y) * smooth;
    _camPos.z += (desiredCamZ - _camPos.z) * smooth;

    _camTarget.x += (desiredTargetX - _camTarget.x) * smooth;
    _camTarget.y += (desiredTargetY - _camTarget.y) * smooth;
    _camTarget.z = 0.0;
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
      scene.add(
        Node(
          name: 'cloud_$i',
          children: [
            Node(
              mesh: Mesh(SphereGeometry(radius: 1.0), cloudMat),
            ),
            Node(
              mesh: Mesh(SphereGeometry(radius: 0.78), cloudMat),
            )..position = vm.Vector3(-0.85, -0.18, 0.0),
            Node(
              mesh: Mesh(SphereGeometry(radius: 0.82), cloudMat),
            )..position = vm.Vector3(0.85, -0.15, 0.0),
          ],
        )..position = vm.Vector3(cx, cy, cz),
      );
    }

    // Background rolling green hills
    for (int i = 0; i < 8; i++) {
      final hx = i * 10.0 - 1.0;
      final radius = 2.6 + (i % 2) * 0.9;
      scene.add(
        Node(
          name: 'hill_$i',
          mesh: Mesh(SphereGeometry(radius: radius), hillMat),
        )
          ..position = vm.Vector3(hx, -0.6, -5.6)
          ..scale = vm.Vector3(1.4, 1.2, 0.65),
      );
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
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.65;

    final questionMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.74, 0.10, 1.0)
      ..metallicFactor = 0.25
      ..roughnessFactor = 0.30;

    final creamMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 0.95, 0.75, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.50;

    final pipeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.10, 0.72, 0.20, 1.0)
      ..metallicFactor = 0.20
      ..roughnessFactor = 0.24;

    final darkMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.05, 0.08, 0.06, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.9;

    final stairMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.68, 0.44, 0.22, 1.0)
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.68;

    final castleMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.74, 0.36, 0.24, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.72;

    final roofMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.86, 0.14, 0.14, 1.0)
      ..metallicFactor = 0.10
      ..roughnessFactor = 0.42;

    for (final block in world.blocks) {
      late final Node node;
      switch (block.kind) {
        case BlockKind.ground:
          final grassH = 0.34;
          final soilH = block.height - grassH;
          node = Node(
            name: block.id,
            children: [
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
            ],
          );
        case BlockKind.brick:
          node = Node(
            name: block.id,
            mesh: Mesh(
              CuboidGeometry(vm.Vector3(block.width, block.height, block.depth)),
              brickMat,
            ),
          );
        case BlockKind.question:
          node = Node(
            name: block.id,
            mesh: Mesh(
              CuboidGeometry(vm.Vector3(block.width, block.height, block.depth)),
              questionMat,
            ),
            children: [
              // Cream '?' mark accent bar on front face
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
            ],
          );
          final usedNode = Node(
            name: '${block.id}_used',
            mesh: Mesh(
              CuboidGeometry(vm.Vector3(block.width, block.height, block.depth)),
              _usedBlockMaterial,
            ),
          )..position = vm.Vector3(block.x, -120, block.z);
          _usedBlockNodes[block.id] = usedNode;
          scene.add(usedNode);
        case BlockKind.usedQuestion:
          node = Node(
            name: block.id,
            mesh: Mesh(
              CuboidGeometry(vm.Vector3(block.width, block.height, block.depth)),
              _usedBlockMaterial,
            ),
          );
        case BlockKind.pipe:
          final shaftH = block.height - 0.36;
          node = Node(
            name: block.id,
            children: [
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
                    bottomRadius: 0.66,
                    topRadius: 0.66,
                    height: 0.06,
                  ),
                  darkMat,
                ),
              )..position = vm.Vector3(0, block.height * 0.5 - 0.01, 0),
            ],
          );
        case BlockKind.stair:
          node = Node(
            name: block.id,
            mesh: Mesh(
              CuboidGeometry(vm.Vector3(block.width, block.height, block.depth)),
              stairMat,
            ),
          );
        case BlockKind.castle:
          node = Node(
            name: block.id,
            children: [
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
              Node(
                mesh: Mesh(
                  CuboidGeometry(vm.Vector3(1.2, 2.0, 0.25)),
                  darkMat,
                ),
              )..position = vm.Vector3(
                  0,
                  -block.height * 0.5 + 1.0,
                  block.depth * 0.5 + 0.05,
                ),
            ],
          );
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
      Node(
        name: 'flagpole',
        children: [
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(1.0, 0.8, 1.0)), baseMat),
          )..position = vm.Vector3(0, 0.4, 0),
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.09, topRadius: 0.09, height: 6.8),
              poleMat,
            ),
          )..position = vm.Vector3(0, 3.8, 0),
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.24), _coinMaterial),
          )..position = vm.Vector3(0, 7.25, 0),
        ],
      )..position = vm.Vector3(LarioWorld.flagpoleX, 0.0, 0.0),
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
      children: [],
    );
    // Tilt cylinder upright so it spins like a Mario coin.
    final wrapper = Node(
      name: '${coin.id}_wrap',
      children: [
        coinNode
          ..rotation =
              vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi * 0.5),
      ],
    )..position = vm.Vector3(coin.x, coin.y, coin.z);

    _coinNodes[coin.id] = wrapper;
    scene.add(wrapper);
    return wrapper;
  }

  void _buildEnemies(LarioWorld world) {
    final capMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.56, 0.28, 0.12, 1.0)
      ..roughnessFactor = 0.58;
    final bodyMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.92, 0.80, 0.62, 1.0)
      ..roughnessFactor = 0.72;
    final eyeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.08, 0.08, 0.08, 1.0)
      ..roughnessFactor = 0.3;

    for (final enemy in world.enemies) {
      final node = Node(
        name: enemy.id,
        children: [
          // Rounded mushroom cap
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.44), capMat),
          )
            ..position = vm.Vector3(0, 0.56, 0)
            ..scale = vm.Vector3(1.1, 0.82, 1.0),
          // Stem body
          Node(
            mesh: Mesh(
              CylinderGeometry(
                bottomRadius: 0.28,
                topRadius: 0.22,
                height: 0.42,
              ),
              bodyMat,
            ),
          )..position = vm.Vector3(0, 0.24, 0),
          // Angry eyes
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.06), eyeMat),
          )..position = vm.Vector3(-0.14, 0.56, 0.39),
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.06), eyeMat),
          )..position = vm.Vector3(0.14, 0.56, 0.39),
        ],
      )..position = vm.Vector3(enemy.x, enemy.y, enemy.z);

      _enemyNodes[enemy.id] = node;
      scene.add(node);
    }
  }

  void _buildPlayer() {
    final redMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.90, 0.12, 0.12, 1.0)
      ..roughnessFactor = 0.42;
    final blueMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.12, 0.32, 0.86, 1.0)
      ..roughnessFactor = 0.52;
    final skinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.78, 0.62, 1.0)
      ..roughnessFactor = 0.60;
    final gloveMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.98, 0.98, 0.98, 1.0)
      ..roughnessFactor = 0.45;
    final brownMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.32, 0.16, 0.06, 1.0)
      ..roughnessFactor = 0.65;
    final eyeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.06, 0.06, 0.08, 1.0)
      ..roughnessFactor = 0.25;

    _playerLeftArm = Node(
      name: 'lario_l_arm',
      children: [
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.08, topRadius: 0.09, height: 0.38),
            redMat,
          ),
        )..position = vm.Vector3(0, -0.18, 0),
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.11), gloveMat),
        )..position = vm.Vector3(0, -0.38, 0),
      ],
    )..position = vm.Vector3(-0.34, 0.84, 0);

    _playerRightArm = Node(
      name: 'lario_r_arm',
      children: [
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.08, topRadius: 0.09, height: 0.38),
            redMat,
          ),
        )..position = vm.Vector3(0, -0.18, 0),
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.11), gloveMat),
        )..position = vm.Vector3(0, -0.38, 0),
      ],
    )..position = vm.Vector3(0.34, 0.84, 0);

    _playerLeftLeg = Node(
      name: 'lario_l_leg',
      children: [
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.10, topRadius: 0.11, height: 0.34),
            blueMat,
          ),
        )..position = vm.Vector3(0, -0.16, 0),
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.22, 0.14, 0.30)), brownMat),
        )..position = vm.Vector3(0, -0.34, 0.05),
      ],
    )..position = vm.Vector3(-0.15, 0.42, 0);

    _playerRightLeg = Node(
      name: 'lario_r_leg',
      children: [
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.10, topRadius: 0.11, height: 0.34),
            blueMat,
          ),
        )..position = vm.Vector3(0, -0.16, 0),
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.22, 0.14, 0.30)), brownMat),
        )..position = vm.Vector3(0, -0.34, 0.05),
      ],
    )..position = vm.Vector3(0.15, 0.42, 0);

    _playerRoot = Node(
      name: 'lario',
      children: [
        // Overalls torso
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.48, 0.48, 0.36)), blueMat),
        )..position = vm.Vector3(0, 0.64, 0),
        // Red shirt chest
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.54, 0.18, 0.34)), redMat),
        )..position = vm.Vector3(0, 0.82, 0),
        // Gold overall buttons
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.045), _coinMaterial),
        )..position = vm.Vector3(-0.13, 0.72, 0.19),
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.045), _coinMaterial),
        )..position = vm.Vector3(0.13, 0.72, 0.19),
        // Head
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.25), skinMat),
        )..position = vm.Vector3(0, 1.12, 0),
        // Nose & Mustache
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.07), skinMat),
        )..position = vm.Vector3(0, 1.10, 0.25),
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.22, 0.06, 0.07)), brownMat),
        )..position = vm.Vector3(0, 1.04, 0.23),
        // Eyes
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.035), eyeMat),
        )..position = vm.Vector3(-0.09, 1.17, 0.22),
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.035), eyeMat),
        )..position = vm.Vector3(0.09, 1.17, 0.22),
        // Red Cap & Brim
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.27), redMat),
        )
          ..position = vm.Vector3(0, 1.24, -0.02)
          ..scale = vm.Vector3(1.05, 0.72, 1.05),
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.36, 0.06, 0.24)), redMat),
        )..position = vm.Vector3(0, 1.23, 0.20),
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.07), gloveMat),
        )..position = vm.Vector3(0, 1.32, 0.22),
        _playerLeftArm,
        _playerRightArm,
        _playerLeftLeg,
        _playerRightLeg,
      ],
    );

    scene.add(_playerRoot);
  }
}

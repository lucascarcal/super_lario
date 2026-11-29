import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

class TrailHeroParts {
  const TrailHeroParts({
    required this.root,
    required this.leftArm,
    required this.rightArm,
    required this.leftLeg,
    required this.rightLeg,
  });

  final Node root;
  final Node leftArm;
  final Node rightArm;
  final Node leftLeg;
  final Node rightLeg;
}

class TrailHeroModel {
  static TrailHeroParts build() {
    final skin = _material((0.69, 0.43, 0.29), roughness: 0.72);
    final shirt = _material((0.94, 0.93, 0.88), roughness: 0.9);
    final jacketTrim = _material((0.18, 0.39, 0.32), roughness: 0.78);
    final logoRed = _material((0.72, 0.035, 0.045), roughness: 0.82);
    final trousers = _material((0.12, 0.16, 0.18), roughness: 0.88);
    final hair = _material((0.055, 0.038, 0.028), roughness: 0.94);
    final leather = _material((0.22, 0.105, 0.045), roughness: 0.74);
    final scarf = _material((0.77, 0.34, 0.095), roughness: 0.8);
    final buckle = _material(
      (0.72, 0.49, 0.16),
      metallic: 0.62,
      roughness: 0.34,
    );
    final eyeWhite = _material((0.84, 0.80, 0.68), roughness: 0.48);
    final iris = _material((0.17, 0.095, 0.045), roughness: 0.36);
    final mouth = _material((0.22, 0.105, 0.075), roughness: 0.88);

    final leftArm = _buildArm('hero_left_arm', shirt, skin, leather);
    final rightArm = _buildArm('hero_right_arm', shirt, skin, leather);
    final leftLeg = _buildLeg('hero_left_leg', trousers, leather);
    final rightLeg = _buildLeg('hero_right_leg', trousers, leather);

    final root = _group('trail_hero', [
      Node(
          name: 'travel_pack',
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.30, 0.36, 0.16)), leather),
        )
        ..position = vm.Vector3(0, 0.91, -0.17)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.08),
      Node(
        name: 'pack_flap',
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.31, 0.10, 0.17)), jacketTrim),
      )..position = vm.Vector3(0, 1.08, -0.17),
      Node(name: 'white_tee', mesh: Mesh(_torsoGeometry(), shirt))
        ..position = vm.Vector3(0, 0.88, 0),
      Node(
        name: 'shirt_panel',
        mesh: Mesh(CapsuleGeometry(radius: 0.052, height: 0.20), shirt),
      )..position = vm.Vector3(0, 0.91, 0.126),
      Node(
        name: 'shirt_logo_l_stem',
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.026, 0.15, 0.018)), logoRed),
      )..position = vm.Vector3(-0.025, 0.945, 0.184),
      Node(
        name: 'shirt_logo_l_foot',
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.09, 0.026, 0.018)), logoRed),
      )..position = vm.Vector3(0.008, 0.879, 0.184),
      for (final side in [-1.0, 1.0])
        Node(
            name: 'pack_strap_${side < 0 ? 'l' : 'r'}',
            mesh: Mesh(CapsuleGeometry(radius: 0.022, height: 0.23), leather),
          )
          ..position = vm.Vector3(side * 0.19, 0.93, 0.112)
          ..rotation = vm.Quaternion.axisAngle(
            vm.Vector3(0, 0, 1),
            side * -0.13,
          ),
      Node(
        name: 'belt',
        mesh: Mesh(TorusGeometry(radius: 0.155, tubeRadius: 0.035), leather),
      )..position = vm.Vector3(0, 0.59, 0),
      Node(
        name: 'buckle',
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.09, 0.075, 0.035)), buckle),
      )..position = vm.Vector3(0, 0.59, 0.164),
      Node(
        name: 'scarf_collar',
        mesh: Mesh(TorusGeometry(radius: 0.105, tubeRadius: 0.042), scarf),
      )..position = vm.Vector3(0, 1.17, 0),
      Node(
          name: 'scarf_tail',
          mesh: Mesh(CapsuleGeometry(radius: 0.045, height: 0.19), scarf),
        )
        ..position = vm.Vector3(-0.09, 1.02, 0.15)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -0.20),
      Node(
        name: 'neck',
        mesh: Mesh(CapsuleGeometry(radius: 0.075, height: 0.10), skin),
      )..position = vm.Vector3(0, 1.18, 0),
      _buildHead(skin, hair, eyeWhite, iris, mouth),
      leftArm,
      rightArm,
      leftLeg,
      rightLeg,
    ]);

    return TrailHeroParts(
      root: root,
      leftArm: leftArm,
      rightArm: rightArm,
      leftLeg: leftLeg,
      rightLeg: rightLeg,
    );
  }

  static PhysicallyBasedMaterial _material(
    (double, double, double) color, {
    double metallic = 0,
    required double roughness,
  }) {
    return PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(color.$1, color.$2, color.$3, 1)
      ..metallicFactor = metallic
      ..roughnessFactor = roughness;
  }

  static Node _group(String name, List<Node> children) {
    final node = Node(name: name);
    node.addAll(children);
    return node;
  }

  static Node _buildArm(
    String name,
    PhysicallyBasedMaterial jacket,
    PhysicallyBasedMaterial skin,
    PhysicallyBasedMaterial leather,
  ) {
    return _group(name, [
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.082, height: 0.17), jacket))
          ..position = vm.Vector3(0, -0.16, 0),
        Node(mesh: Mesh(SphereGeometry(radius: 0.078), jacket))
          ..position = vm.Vector3(0, -0.34, 0),
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.064, height: 0.16), skin))
          ..position = vm.Vector3(0, -0.47, 0),
        Node(mesh: Mesh(SphereGeometry(radius: 0.075), skin))
          ..position = vm.Vector3(0, -0.62, 0.01),
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.115, 0.045, 0.12)), leather),
        )..position = vm.Vector3(0, -0.29, 0),
      ])
      ..position = vm.Vector3(
        name.endsWith('left_arm') ? -0.26 : 0.26,
        1.08,
        0,
      );
  }

  static Node _buildLeg(
    String name,
    PhysicallyBasedMaterial trousers,
    PhysicallyBasedMaterial leather,
  ) {
    return _group(name, [
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.09, height: 0.19), trousers))
          ..position = vm.Vector3(0, -0.13, 0),
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.075, height: 0.17), trousers))
          ..position = vm.Vector3(0, -0.38, 0),
        Node(mesh: Mesh(SphereGeometry(radius: 0.13), leather))
          ..position = vm.Vector3(0, -0.56, 0.055)
          ..scale = vm.Vector3(0.78, 0.58, 1.25),
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.14, 0.045, 0.18)), leather))
          ..position = vm.Vector3(0, -0.61, 0.07),
      ])
      ..position = vm.Vector3(
        name.endsWith('left_leg') ? -0.11 : 0.11,
        0.63,
        0,
      );
  }

  static Node _buildHead(
    PhysicallyBasedMaterial skin,
    PhysicallyBasedMaterial hair,
    PhysicallyBasedMaterial eyeWhite,
    PhysicallyBasedMaterial iris,
    PhysicallyBasedMaterial mouth,
  ) {
    return _group('hero_head', [
      Node(
          name: 'face',
          mesh: Mesh(
            SphereGeometry(radius: 0.16, segments: 40, rings: 24),
            skin,
          ),
        )
        ..position = vm.Vector3(0, 1.32, 0)
        ..scale = vm.Vector3(0.90, 1.0, 0.90),
      for (final side in [-1.0, 1.0])
        Node(
            name: 'ear_${side < 0 ? 'l' : 'r'}',
            mesh: Mesh(SphereGeometry(radius: 0.045), skin),
          )
          ..position = vm.Vector3(side * 0.14, 1.31, 0)
          ..scale = vm.Vector3(0.72, 1.0, 0.54),
      Node(
          name: 'hair',
          mesh: Mesh(
            SphereGeometry(radius: 0.16, segments: 32, rings: 20),
            hair,
          ),
        )
        ..position = vm.Vector3(0, 1.42, -0.02)
        ..scale = vm.Vector3(1.0, 0.53, 1.0),
      for (final side in [-1.0, 1.0])
        Node(
            name: 'hair_lock_${side < 0 ? 'l' : 'r'}',
            mesh: Mesh(SphereGeometry(radius: 0.068), hair),
          )
          ..position = vm.Vector3(side * 0.125, 1.37, -0.005)
          ..scale = vm.Vector3(0.75, 0.95, 0.8),
      for (final side in [-1.0, 1.0])
        Node(
          name: 'eye_white_${side < 0 ? 'l' : 'r'}',
          mesh: Mesh(SphereGeometry(radius: 0.030), eyeWhite),
        )..position = vm.Vector3(side * 0.052, 1.34, 0.135),
      for (final side in [-1.0, 1.0])
        Node(
          name: 'iris_${side < 0 ? 'l' : 'r'}',
          mesh: Mesh(SphereGeometry(radius: 0.015), iris),
        )..position = vm.Vector3(side * 0.052, 1.34, 0.16),
      for (final side in [-1.0, 1.0])
        Node(
            name: 'brow_${side < 0 ? 'l' : 'r'}',
            mesh: Mesh(CapsuleGeometry(radius: 0.012, height: 0.045), hair),
          )
          ..position = vm.Vector3(side * 0.055, 1.385, 0.126)
          ..rotation = vm.Quaternion.axisAngle(
            vm.Vector3(0, 0, 1),
            side * 0.15,
          ),
      Node(name: 'nose_bridge', mesh: Mesh(SphereGeometry(radius: 0.042), skin))
        ..position = vm.Vector3(0, 1.30, 0.145)
        ..scale = vm.Vector3(0.68, 1.1, 0.82),
      Node(name: 'nose_tip', mesh: Mesh(SphereGeometry(radius: 0.035), skin))
        ..position = vm.Vector3(0, 1.285, 0.168),
      Node(
          name: 'mouth',
          mesh: Mesh(CapsuleGeometry(radius: 0.008, height: 0.045), mouth),
        )
        ..position = vm.Vector3(0, 1.245, 0.137)
        ..rotation = vm.Quaternion.axisAngle(
          vm.Vector3(0, 0, 1),
          math.pi * 0.5,
        ),
    ]);
  }

  static MeshGeometry _torsoGeometry() {
    const profile = <(double, double, double)>[
      (-0.34, 0.15, 0.105),
      (-0.28, 0.175, 0.118),
      (-0.14, 0.18, 0.12),
      (0.02, 0.22, 0.135),
      (0.17, 0.245, 0.135),
      (0.28, 0.215, 0.118),
      (0.34, 0.135, 0.09),
    ];
    const segments = 24;
    final builder = GeometryBuilder();
    final rings = <List<int>>[];

    for (final (y, radiusX, radiusZ) in profile) {
      final ring = <int>[];
      for (var segment = 0; segment <= segments; segment++) {
        final angle = segment == segments
            ? 0.0
            : segment / segments * math.pi * 2;
        ring.add(
          builder.addVertex(
            vm.Vector3(math.cos(angle) * radiusX, y, math.sin(angle) * radiusZ),
          ),
        );
      }
      rings.add(ring);
    }

    for (var row = 0; row < rings.length - 1; row++) {
      for (var segment = 0; segment < segments; segment++) {
        final lowerA = rings[row][segment];
        final lowerB = rings[row][segment + 1];
        final upperA = rings[row + 1][segment];
        final upperB = rings[row + 1][segment + 1];
        builder
          ..addTriangle(lowerA, upperA, lowerB)
          ..addTriangle(lowerB, upperA, upperB);
      }
    }

    return builder.build();
  }
}

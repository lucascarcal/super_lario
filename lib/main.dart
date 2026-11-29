import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Material;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';

import 'game/lario_scene_builder.dart';
import 'game/lario_world.dart';
import 'ui/game_hud.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SuperLarioApp());
}

class SuperLarioApp extends StatelessWidget {
  const SuperLarioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Super Lario 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE52521),
          brightness: Brightness.dark,
        ),
      ),
      home: const SuperLarioScreen(),
    );
  }
}

class SuperLarioScreen extends StatefulWidget {
  const SuperLarioScreen({super.key});

  @override
  State<SuperLarioScreen> createState() => _SuperLarioScreenState();
}

class _SuperLarioScreenState extends State<SuperLarioScreen>
    with SingleTickerProviderStateMixin {
  final LarioWorld _world = LarioWorld();
  final LarioSceneController _sceneController = LarioSceneController();
  final FocusNode _focusNode = FocusNode();

  late final ValueNotifier<HudSnapshot> _hudNotifier;
  late final Ticker _ticker;

  bool _sceneReady = false;
  Duration _lastElapsed = Duration.zero;
  late bool _showTouchControls;

  // Keyboard & touch input states
  final Set<LogicalKeyboardKey> _pressedKeys = <LogicalKeyboardKey>{};
  bool _touchLeft = false;
  bool _touchRight = false;
  bool _touchUp = false;
  bool _touchDown = false;
  bool _touchJump = false;
  bool _touchRun = false;
  bool _jumpEdgePending = false;

  @override
  void initState() {
    super.initState();
    _hudNotifier = ValueNotifier(HudSnapshot.fromWorld(_world));
    _showTouchControls = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;

    _ticker = createTicker(_onTick);
    _initScene();
  }

  Future<void> _initScene() async {
    await Scene.initializeStaticResources();
    _sceneController.build(_world);
    if (!mounted) return;
    setState(() {
      _sceneReady = true;
    });
    _ticker.start();
    _focusNode.requestFocus();
  }

  void _onTick(Duration elapsed) {
    if (!_sceneReady) return;
    final dt = _lastElapsed == Duration.zero
        ? 1 / 60
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;

    final input = _collectInput();
    _world.step(dt, input);
    _sceneController.sync(_world, dt: dt);

    final nextHud = HudSnapshot.fromWorld(_world);
    if (_hudNotifier.value != nextHud) {
      _hudNotifier.value = nextHud;
    }
  }

  PlayerInput _collectInput() {
    double mx = 0;
    double mz = 0;

    if (_pressedKeys.contains(LogicalKeyboardKey.arrowLeft) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyA) ||
        _touchLeft) {
      mx -= 1;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.arrowRight) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyD) ||
        _touchRight) {
      mx += 1;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.arrowUp) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyW) ||
        _touchUp) {
      mz -= 1;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.arrowDown) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyS) ||
        _touchDown) {
      mz += 1;
    }

    final jumpHeld = _pressedKeys.contains(LogicalKeyboardKey.space) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyK) ||
        _touchJump;
    final runHeld = _pressedKeys.contains(LogicalKeyboardKey.shiftLeft) ||
        _pressedKeys.contains(LogicalKeyboardKey.shiftRight) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyJ) ||
        _touchRun;

    final justPressed = _jumpEdgePending;
    _jumpEdgePending = false;

    return PlayerInput(
      moveX: mx,
      moveZ: mz,
      jumpHeld: jumpHeld,
      jumpJustPressed: justPressed,
      runHeld: runHeld,
    );
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyK) {
        _jumpEdgePending = true;
        if (_world.status != GameStatus.playing) {
          _startOrRetry();
        }
      } else if (key == LogicalKeyboardKey.keyR) {
        _resetAndPlay();
      } else if (key == LogicalKeyboardKey.enter &&
          _world.status != GameStatus.playing) {
        _startOrRetry();
      }
      _pressedKeys.add(key);
    } else if (event is KeyUpEvent) {
      _pressedKeys.remove(key);
    }
    return KeyEventResult.handled;
  }

  void _startOrRetry() {
    if (_world.status == GameStatus.won ||
        _world.status == GameStatus.gameOver) {
      _resetAndPlay();
      return;
    }
    _world.start();
    _hudNotifier.value = HudSnapshot.fromWorld(_world);
    _focusNode.requestFocus();
  }

  void _resetAndPlay() {
    _world.reset();
    _world.start();
    _sceneController.resetWorldNodes(_world);
    _hudNotifier.value = HudSnapshot.fromWorld(_world);
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _hudNotifier.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF4B84F5),
                Color(0xFF7CB2FF),
                Color(0xFFBFE0FF),
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_sceneReady)
                SceneView(
                  _sceneController.scene,
                  cameraBuilder: (_) => _sceneController.buildCamera(),
                )
              else
                const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 12),
                      Text(
                        'Cargando escena 3D...',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ValueListenableBuilder<HudSnapshot>(
                valueListenable: _hudNotifier,
                builder: (context, snapshot, _) {
                  return GameHud(
                    snapshot: snapshot,
                    showTouchControls: _showTouchControls,
                    onToggleTouchControls: () {
                      setState(() {
                        _showTouchControls = !_showTouchControls;
                      });
                    },
                    onStartOrRetry: _startOrRetry,
                    onMoveLeft: (v) => _touchLeft = v,
                    onMoveRight: (v) => _touchRight = v,
                    onMoveUp: (v) => _touchUp = v,
                    onMoveDown: (v) => _touchDown = v,
                    onJumpChanged: (v) {
                      if (v && !_touchJump) {
                        _jumpEdgePending = true;
                      }
                      _touchJump = v;
                    },
                    onRunChanged: (v) => _touchRun = v,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

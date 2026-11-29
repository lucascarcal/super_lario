import 'package:material_ui/material_ui.dart';

import '../game/lario_world.dart';

class HudSnapshot {
  const HudSnapshot({
    required this.status,
    required this.score,
    required this.coins,
    required this.lives,
    required this.timeLeft,
  });

  factory HudSnapshot.fromWorld(LarioWorld world) {
    return HudSnapshot(
      status: world.status,
      score: world.score,
      coins: world.coinCount,
      lives: world.lives,
      timeLeft: world.timeLeft.ceil(),
    );
  }

  final GameStatus status;
  final int score;
  final int coins;
  final int lives;
  final int timeLeft;

  @override
  bool operator ==(Object other) =>
      other is HudSnapshot &&
      other.status == status &&
      other.score == score &&
      other.coins == coins &&
      other.lives == lives &&
      other.timeLeft == timeLeft;

  @override
  int get hashCode => Object.hash(status, score, coins, lives, timeLeft);
}

class GameHud extends StatelessWidget {
  const GameHud({
    super.key,
    required this.snapshot,
    required this.showTouchControls,
    required this.onToggleTouchControls,
    required this.onStartOrRetry,
    required this.onMoveLeft,
    required this.onMoveRight,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onJumpChanged,
    required this.onRunChanged,
  });

  final HudSnapshot snapshot;
  final bool showTouchControls;
  final VoidCallback onToggleTouchControls;
  final VoidCallback onStartOrRetry;
  final ValueChanged<bool> onMoveLeft;
  final ValueChanged<bool> onMoveRight;
  final ValueChanged<bool> onMoveUp;
  final ValueChanged<bool> onMoveDown;
  final ValueChanged<bool> onJumpChanged;
  final ValueChanged<bool> onRunChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          // Top retro Super Mario status bar
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _HudColumn(
                  label: 'LARIO',
                  value: snapshot.score.toString().padLeft(6, '0'),
                ),
                _HudColumn(
                  label: 'COINS',
                  value: 'x${snapshot.coins.toString().padLeft(2, '0')}',
                  accent: const Color(0xFFFFD54F),
                ),
                const _HudColumn(
                  label: 'WORLD',
                  value: '1-1',
                ),
                _HudColumn(
                  label: 'TIME',
                  value: snapshot.timeLeft.toString().padLeft(3, '0'),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HudColumn(
                      label: 'LIVES',
                      value: '♥ ${snapshot.lives}',
                      accent: const Color(0xFFFF6E6E),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Controles táctiles',
                      onPressed: onToggleTouchControls,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.35),
                        foregroundColor: Colors.white,
                      ),
                      icon: Icon(
                        showTouchControls
                            ? Icons.gamepad
                            : Icons.gamepad_outlined,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Touch controls (mobile/tablet or toggled on desktop)
          if (showTouchControls && snapshot.status == GameStatus.playing)
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _TouchPad(
                    onLeft: onMoveLeft,
                    onRight: onMoveRight,
                    onUp: onMoveUp,
                    onDown: onMoveDown,
                  ),
                  Row(
                    children: [
                      _ActionButton(
                        label: 'RUN',
                        color: const Color(0xFFF59E0B),
                        size: 62,
                        onHoldChanged: onRunChanged,
                      ),
                      const SizedBox(width: 14),
                      _ActionButton(
                        label: 'JUMP',
                        color: const Color(0xFFE52521),
                        size: 78,
                        onHoldChanged: onJumpChanged,
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Start / Win / Game Over Overlay
          if (snapshot.status != GameStatus.playing)
            Center(
              child: _StatusOverlay(
                snapshot: snapshot,
                onStartOrRetry: onStartOrRetry,
              ),
            ),
        ],
      ),
    );
  }
}

class _HudColumn extends StatelessWidget {
  const _HudColumn({
    required this.label,
    required this.value,
    this.accent = Colors.white,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusOverlay extends StatelessWidget {
  const _StatusOverlay({
    required this.snapshot,
    required this.onStartOrRetry,
  });

  final HudSnapshot snapshot;
  final VoidCallback onStartOrRetry;

  @override
  Widget build(BuildContext context) {
    final isWin = snapshot.status == GameStatus.won;
    final isGameOver = snapshot.status == GameStatus.gameOver;

    final title = isWin
        ? 'COURSE CLEAR!'
        : isGameOver
            ? 'GAME OVER'
            : 'SUPER LARIO 3D';

    final subtitle = isWin
        ? 'Puntos: ${snapshot.score}  •  Monedas: ${snapshot.coins}'
        : isGameOver
            ? 'Puntuación final: ${snapshot.score}'
            : 'Estilo Super Mario con Flutter Scene';

    final buttonText = (isWin || isGameOver) ? 'JUGAR DE NUEVO' : 'EMPEZAR';

    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1F36).withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isWin
              ? const Color(0xFFFFD54F)
              : isGameOver
                  ? const Color(0xFFE52521)
                  : const Color(0xFF43B047),
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isWin ? const Color(0xFFFFD54F) : Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Mover: WASD / Flechas  •  Saltar: Espacio  •  Correr: Shift',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white60,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onStartOrRetry,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE52521),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(buttonText),
          ),
        ],
      ),
    );
  }
}

class _TouchPad extends StatelessWidget {
  const _TouchPad({
    required this.onLeft,
    required this.onRight,
    required this.onUp,
    required this.onDown,
  });

  final ValueChanged<bool> onLeft;
  final ValueChanged<bool> onRight;
  final ValueChanged<bool> onUp;
  final ValueChanged<bool> onDown;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 156,
      height: 156,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: _PadKey(icon: Icons.arrow_drop_up, onHoldChanged: onUp),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: _PadKey(icon: Icons.arrow_drop_down, onHoldChanged: onDown),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: _PadKey(icon: Icons.arrow_left, onHoldChanged: onLeft),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _PadKey(icon: Icons.arrow_right, onHoldChanged: onRight),
          ),
        ],
      ),
    );
  }
}

class _PadKey extends StatefulWidget {
  const _PadKey({
    required this.icon,
    required this.onHoldChanged,
  });

  final IconData icon;
  final ValueChanged<bool> onHoldChanged;

  @override
  State<_PadKey> createState() => _PadKeyState();
}

class _PadKeyState extends State<_PadKey> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next) return;
    setState(() => _pressed = next);
    widget.onHoldChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: _pressed
              ? Colors.white.withValues(alpha: 0.45)
              : Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Icon(widget.icon, color: Colors.white, size: 30),
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.label,
    required this.color,
    required this.size,
    required this.onHoldChanged,
  });

  final String label;
  final Color color;
  final double size;
  final ValueChanged<bool> onHoldChanged;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next) return;
    setState(() => _pressed = next);
    widget.onHoldChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: _pressed ? 0.95 : 0.72),
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          widget.label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 13,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }
}

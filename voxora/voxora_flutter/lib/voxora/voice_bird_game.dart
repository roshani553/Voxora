import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'theme.dart';
import 'voice_game_session.dart';
import 'voice_game_widgets.dart';

class BirdObstacle {
  BirdObstacle({required this.x, required this.gapCenter});

  double x;
  final double gapCenter;
  bool scored = false;
}

class VoiceBirdModel {
  static const birdX = 0.23;
  static const birdRadius = 0.035;
  static const obstacleWidth = 0.09;
  static const gapHeight = 0.39;

  double birdY = 0.5;
  int score = 0;
  int revision = 0;
  bool gameOver = false;
  int _nextGap = 0;
  final List<BirdObstacle> obstacles = [];

  VoiceBirdModel() {
    reset();
  }

  void reset() {
    birdY = 0.5;
    score = 0;
    revision++;
    gameOver = false;
    _nextGap = 0;
    obstacles
      ..clear()
      ..add(BirdObstacle(x: 0.82, gapCenter: 0.5));
  }

  bool step(double seconds, double? pitchDeltaSemitones) {
    if (gameOver || pitchDeltaSemitones == null) return gameOver;
    final dt = seconds.clamp(0.0, 0.05).toDouble();
    if (dt == 0) return false;

    final control = (pitchDeltaSemitones / 4).clamp(-1.0, 1.0).toDouble();
    birdY -= control * 0.42 * dt;
    for (final obstacle in obstacles) {
      obstacle.x -= 0.38 * dt;
    }

    if (obstacles.last.x < 0.6) {
      const gaps = [0.34, 0.66, 0.48, 0.58];
      obstacles.add(
        BirdObstacle(
          x: 1.12,
          gapCenter: gaps[_nextGap++ % gaps.length],
        ),
      );
    }

    for (final obstacle in obstacles) {
      final overlapsBird =
          obstacle.x < birdX + birdRadius &&
          obstacle.x + obstacleWidth > birdX - birdRadius;
      final gapTop = obstacle.gapCenter - gapHeight / 2;
      final gapBottom = obstacle.gapCenter + gapHeight / 2;
      if (overlapsBird &&
          (birdY - birdRadius < gapTop || birdY + birdRadius > gapBottom)) {
        gameOver = true;
        break;
      }
      if (!obstacle.scored && obstacle.x + obstacleWidth < birdX) {
        obstacle.scored = true;
        score++;
      }
    }
    if (birdY < 0.055 || birdY > 0.945) gameOver = true;
    obstacles.removeWhere((obstacle) => obstacle.x + obstacleWidth < 0);
    revision++;
    return gameOver;
  }
}

class VoiceBirdGame extends StatefulWidget {
  const VoiceBirdGame({
    super.key,
    required this.session,
    required this.onExit,
  });

  final VoicePitchSession session;
  final VoidCallback onExit;

  @override
  State<VoiceBirdGame> createState() => _VoiceBirdGameState();
}

class _VoiceBirdGameState extends State<VoiceBirdGame>
    with TickerProviderStateMixin {
  final VoiceBirdModel _model = VoiceBirdModel();
  late final Ticker _ticker;
  Duration? _previousTick;
  double _animationTime = 0;
  bool _gameStarted = false;
  bool _paused = false;
  bool _busy = false;
  bool _exiting = false;
  int _operation = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    widget.session.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (!mounted) return;
    if (widget.session.isReady && !_gameStarted && !_model.gameOver) {
      _gameStarted = true;
      _paused = false;
    } else if (_gameStarted &&
        !widget.session.isRecording &&
        !widget.session.isStarting &&
        !_model.gameOver &&
        !_paused) {
      _paused = true;
    }

    final shouldRun =
        _gameStarted &&
        !_paused &&
        !_model.gameOver &&
        widget.session.voiceDetected;
    if (shouldRun && !_ticker.isActive) {
      _previousTick = null;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _previousTick = null;
    }
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final previous = _previousTick;
    _previousTick = elapsed;
    final dt = previous == null
        ? 1 / 60
        : ((elapsed - previous).inMicroseconds / 1000000)
              .clamp(0.0, 0.05)
              .toDouble();
    _animationTime += dt;
    final gameOver = _model.step(dt, widget.session.pitchSemitones);
    if (gameOver) {
      _ticker.stop();
      _previousTick = null;
      _gameStarted = false;
      _paused = false;
      unawaited(widget.session.stop(clearBaseline: false));
    }
    if (mounted) setState(() {});
  }

  Future<void> _startGame() async {
    if (_busy) return;
    final operation = ++_operation;
    _busy = true;
    _model.reset();
    _gameStarted = false;
    _paused = false;
    _animationTime = 0;
    setState(() {});
    await widget.session.start();
    if (!mounted || operation != _operation) return;
    _busy = false;
    setState(() {});
  }

  Future<void> _pauseGame() async {
    if (_busy) return;
    final operation = ++_operation;
    _busy = true;
    _paused = true;
    _ticker.stop();
    _previousTick = null;
    setState(() {});
    await widget.session.stop(clearBaseline: false);
    if (!mounted || operation != _operation) return;
    _busy = false;
    setState(() {});
  }

  Future<void> _resumeGame() async {
    if (_busy || widget.session.baselineHz == null) return;
    final operation = ++_operation;
    _busy = true;
    _paused = false;
    setState(() {});
    final resumed = await widget.session.start(calibrate: false);
    if (!mounted || operation != _operation) return;
    if (!resumed) _paused = true;
    _busy = false;
    setState(() {});
  }

  Future<void> _restartGame() async {
    if (_busy) return;
    final operation = ++_operation;
    _ticker.stop();
    _previousTick = null;
    _busy = true;
    _gameStarted = false;
    _paused = false;
    _model.reset();
    _animationTime = 0;
    setState(() {});
    await widget.session.stop();
    if (!mounted || operation != _operation) return;
    await widget.session.start();
    if (!mounted || operation != _operation) return;
    _busy = false;
    setState(() {});
  }

  Future<void> _exitGame() async {
    if (_exiting) return;
    _exiting = true;
    ++_operation;
    _busy = true;
    _ticker.stop();
    _previousTick = null;
    await widget.session.stop();
    if (mounted) widget.onExit();
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isGameOver = _model.gameOver;
    final controlLabel = widget.session.isCalibrating
        ? 'Calibrating…'
        : widget.session.error != null
        ? 'Try calibration again'
        : 'Start Game';
    return VxPage(
      children: [
        VoiceGameTopBar(
          title: 'Voice Bird',
          subtitle:
              'Fly higher with a higher pitch; lower your pitch to descend.',
          onExit: _exitGame,
        ),
        VoiceGameStatus(session: widget.session),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 1.65,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _VoiceBirdPainter(_model, _animationTime),
                    ),
                    Positioned(
                      top: 14,
                      left: 16,
                      child: _scorePill('Score  ${_model.score}'),
                    ),
                    if (!_gameStarted || _paused || isGameOver)
                      _gameOverlay(
                        isGameOver
                            ? 'Game over'
                            : _paused
                            ? 'Game paused'
                            : 'Ready to fly?',
                        isGameOver
                            ? 'Score: ${_model.score}'
                            : _paused
                            ? 'Resume when you are ready.'
                            : 'Calibrate with your comfortable speaking pitch.',
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        GlassCard(
          child: Text(
            'Speak at your normal pitch to move through the sky. Raise your '
            'pitch to fly up and lower it to move down. Silence pauses the '
            'course until your voice returns.',
            textAlign: TextAlign.center,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            if (!_gameStarted && !widget.session.isCalibrating)
              GradientButton(
                controlLabel,
                kind: ButtonKind.play,
                icon: Icons.play_arrow_rounded,
                onTap: _startGame,
              ),
            if (_gameStarted && !_paused)
              GradientButton(
                'Pause Game',
                icon: Icons.pause_rounded,
                onTap: _pauseGame,
              ),
            if (_paused && widget.session.baselineHz != null)
              GradientButton(
                'Resume Game',
                icon: Icons.play_arrow_rounded,
                onTap: _resumeGame,
              ),
            GradientButton(
              'Restart Game',
              icon: Icons.restart_alt_rounded,
              kind: ButtonKind.secondary,
              onTap: _restartGame,
            ),
            GradientButton(
              'Exit Game',
              icon: Icons.close_rounded,
              kind: ButtonKind.secondary,
              onTap: _exitGame,
            ),
          ],
        ),
      ],
    );
  }

  Widget _scorePill(String text) => DecoratedBox(
    decoration: BoxDecoration(
      color: Vx.surface.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Vx.cyan.withValues(alpha: 0.6)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  Widget _gameOverlay(String title, String subtitle) => ColoredBox(
    color: Colors.black.withValues(alpha: 0.32),
    child: Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: Vx.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Vx.cyan.withValues(alpha: 0.55)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(subtitle, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class _VoiceBirdPainter extends CustomPainter {
  const _VoiceBirdPainter(this.model, this.time);

  final VoiceBirdModel model;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, 0),
          Offset(0, size.height),
          const [Color(0xFF8BE4FF), Color(0xFFD7F7FF), Color(0xFF8AD6B0)],
          [0, 0.72, 1],
        ),
    );
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.2),
      size.shortestSide * 0.07,
      Paint()..color = const Color(0xFFFFE48A),
    );

    for (var i = 0; i < 4; i++) {
      final x = ((i * 0.34 + time * 0.025) % 1.35 - 0.18) * size.width;
      _drawCloud(canvas, Offset(x, size.height * (0.18 + (i % 2) * 0.13)));
    }

    for (final obstacle in model.obstacles) {
      final x = obstacle.x * size.width;
      final width = VoiceBirdModel.obstacleWidth * size.width;
      final gapTop =
          (obstacle.gapCenter - VoiceBirdModel.gapHeight / 2) * size.height;
      final gapBottom =
          (obstacle.gapCenter + VoiceBirdModel.gapHeight / 2) * size.height;
      final pillarPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(x, 0),
          Offset(x + width, 0),
          const [Color(0xFF25C78B), Color(0xFF168B71)],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 0, width, gapTop),
          const Radius.circular(12),
        ),
        pillarPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, gapBottom, width, size.height - gapBottom),
          const Radius.circular(12),
        ),
        pillarPaint,
      );
      final capPaint = Paint()..color = const Color(0xFF0F765F);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 5, gapTop - 14, width + 10, 14),
          const Radius.circular(7),
        ),
        capPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 5, gapBottom, width + 10, 14),
          const Radius.circular(7),
        ),
        capPaint,
      );
    }

    final birdCenter = Offset(
      VoiceBirdModel.birdX * size.width,
      model.birdY * size.height,
    );
    final birdRadius = size.shortestSide * VoiceBirdModel.birdRadius;
    final wingOffset = math.sin(time * 14) * birdRadius * 0.28;
    canvas.drawOval(
      Rect.fromCenter(
        center: birdCenter.translate(-birdRadius * 0.15, wingOffset),
        width: birdRadius * 1.25,
        height: birdRadius * 0.62,
      ),
      Paint()..color = const Color(0xFFFF9E42),
    );
    canvas.drawCircle(
      birdCenter,
      birdRadius,
      Paint()..color = const Color(0xFFFFC857),
    );
    final beak = Path()
      ..moveTo(birdCenter.dx + birdRadius * 0.68, birdCenter.dy)
      ..lineTo(birdCenter.dx + birdRadius * 1.45, birdCenter.dy + 2)
      ..lineTo(
        birdCenter.dx + birdRadius * 0.68,
        birdCenter.dy + birdRadius * 0.3,
      )
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFFF794D));
    canvas.drawCircle(
      birdCenter.translate(birdRadius * 0.32, -birdRadius * 0.32),
      birdRadius * 0.12,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      birdCenter.translate(birdRadius * 0.36, -birdRadius * 0.32),
      birdRadius * 0.055,
      Paint()..color = const Color(0xFF18334B),
    );

    final hill = Path()
      ..moveTo(0, size.height * 0.92)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.78,
        size.width,
        size.height * 0.9,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF52B995));
  }

  void _drawCloud(Canvas canvas, Offset center) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.72);
    canvas
      ..drawCircle(center, 15, paint)
      ..drawCircle(center.translate(18, -7), 19, paint)
      ..drawCircle(center.translate(39, 1), 14, paint)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(center.dx - 2, center.dy, 42, 14),
          const Radius.circular(8),
        ),
        paint,
      );
  }

  @override
  bool shouldRepaint(_VoiceBirdPainter old) =>
      old.model.revision != model.revision || old.time != time;
}

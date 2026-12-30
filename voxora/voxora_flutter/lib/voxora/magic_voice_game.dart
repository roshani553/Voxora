import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'theme.dart';
import 'voice_game_session.dart';
import 'voice_game_widgets.dart';

class MagicProjectile {
  MagicProjectile(this.band, this.hits);

  final VoicePitchBand band;
  final bool hits;
  double progress = 0;
}

class MagicVoiceModel {
  static const targetSequence = [
    VoicePitchBand.low,
    VoicePitchBand.medium,
    VoicePitchBand.high,
  ];
  static const maxScore = 8;
  static const maxMisses = 3;

  int score = 0;
  int misses = 0;
  int targetIndex = 0;
  int revision = 0;
  bool complete = false;
  bool? lastHit;
  double feedbackRemaining = 0;
  MagicProjectile? projectile;

  VoicePitchBand get targetBand =>
      targetSequence[targetIndex % targetSequence.length];

  void reset() {
    score = 0;
    misses = 0;
    targetIndex = 0;
    revision++;
    complete = false;
    lastHit = null;
    feedbackRemaining = 0;
    projectile = null;
  }

  bool cast(VoicePitchBand band) {
    if (complete || projectile != null) return false;
    projectile = MagicProjectile(band, band == targetBand);
    revision++;
    return true;
  }

  bool step(double seconds) {
    if (complete) return true;
    final activeProjectile = projectile;
    if (activeProjectile != null) {
      activeProjectile.progress += seconds.clamp(0.0, 0.05) / 0.58;
      if (activeProjectile.progress >= 1) {
        lastHit = activeProjectile.hits;
        feedbackRemaining = 0.45;
        if (activeProjectile.hits) {
          score++;
        } else {
          misses++;
        }
        targetIndex++;
        projectile = null;
        complete = score >= maxScore || misses >= maxMisses;
      }
      revision++;
      return complete;
    }

    if (feedbackRemaining > 0) {
      feedbackRemaining = math
          .max(0.0, feedbackRemaining - seconds.clamp(0.0, 0.05))
          .toDouble();
      revision++;
    }
    return false;
  }
}

class MagicVoiceGame extends StatefulWidget {
  const MagicVoiceGame({
    super.key,
    required this.session,
    required this.onExit,
  });

  final VoicePitchSession session;
  final VoidCallback onExit;

  @override
  State<MagicVoiceGame> createState() => _MagicVoiceGameState();
}

class _MagicVoiceGameState extends State<MagicVoiceGame>
    with TickerProviderStateMixin {
  final MagicVoiceModel _model = MagicVoiceModel();
  late final Ticker _ticker;
  Duration? _previousTick;
  double _animationTime = 0;
  VoicePitchBand? _lastCastBand;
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
    if (widget.session.isReady && !_gameStarted && !_model.complete) {
      _gameStarted = true;
      _paused = false;
    } else if (_gameStarted &&
        !widget.session.isRecording &&
        !widget.session.isStarting &&
        !_model.complete &&
        !_paused) {
      _paused = true;
    }

    final band = widget.session.pitchBand;
    if (!widget.session.voiceDetected) {
      _lastCastBand = null;
    } else if (_gameStarted &&
        !_paused &&
        band != null &&
        band != _lastCastBand &&
        _model.cast(band)) {
      _lastCastBand = band;
    }

    final shouldRun = _gameStarted && !_paused && !_model.complete;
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
    if (_model.step(dt)) {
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
    _lastCastBand = null;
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
    _lastCastBand = null;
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
    final controlLabel = widget.session.isCalibrating
        ? 'Calibrating…'
        : widget.session.error != null
        ? 'Try calibration again'
        : 'Start Game';
    final targetBand = _model.targetBand;
    final pitch = widget.session.pitchBand;
    final hint = pitch == null
        ? 'Use a brief silence between repeated spells.'
        : pitch == targetBand
        ? 'Matching pitch — spell is on target!'
        : 'Voice detected — target needs ${pitchBandLabel(targetBand)}.';

    return VxPage(
      children: [
        VoiceGameTopBar(
          title: 'Magic Voice',
          subtitle: 'Cast blue, purple and golden spells with your pitch.',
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
                      painter: _MagicVoicePainter(
                        _model,
                        _animationTime,
                      ),
                    ),
                    Positioned(
                      top: 14,
                      left: 16,
                      child: _scorePill('Score  ${_model.score}'),
                    ),
                    Positioned(
                      top: 14,
                      right: 16,
                      child: _scorePill('Misses  ${_model.misses}'),
                    ),
                    Positioned(
                      bottom: 14,
                      left: 12,
                      right: 12,
                      child: Center(
                        child: _targetPill(
                          targetBand,
                          'TARGET: ${pitchBandLabel(targetBand)}',
                        ),
                      ),
                    ),
                    if (!_gameStarted || _paused || _model.complete)
                      _gameOverlay(
                        _model.complete
                            ? (_model.score >= MagicVoiceModel.maxScore
                                  ? 'Quest complete!'
                                  : 'Quest over')
                            : _paused
                            ? 'Spellcasting paused'
                            : 'Ready to cast?',
                        _model.complete
                            ? 'Score: ${_model.score}  ·  Misses: ${_model.misses}'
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
          child: Column(
            children: [
              Text(
                hint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: pitch == targetBand ? Vx.cyan : Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'LOW = blue  ·  MEDIUM = purple  ·  HIGH = gold. '
                'Match the target pitch category to score.',
                textAlign: TextAlign.center,
              ),
            ],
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
                icon: Icons.auto_awesome_rounded,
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
      color: Vx.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Vx.violet.withValues(alpha: 0.65)),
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

  Widget _targetPill(VoicePitchBand band, String label) => DecoratedBox(
    decoration: BoxDecoration(
      color: Vx.surface.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: pitchBandColor(band).withValues(alpha: 0.8)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        label,
        style: TextStyle(
          color: pitchBandColor(band),
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
    ),
  );

  Widget _gameOverlay(String title, String subtitle) => ColoredBox(
    color: Colors.black.withValues(alpha: 0.42),
    child: Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: Vx.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Vx.violet.withValues(alpha: 0.6)),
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

class _MagicVoicePainter extends CustomPainter {
  const _MagicVoicePainter(this.model, this.time);

  final MagicVoiceModel model;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          const [Color(0xFF17224B), Color(0xFF32265E), Color(0xFF111A36)],
          [0, 0.58, 1],
        ),
    );

    for (var i = 0; i < 34; i++) {
      final x = (i * 67.0 + (i % 4) * 11) % size.width;
      final y = (i * 37.0 + (i % 3) * 9) % (size.height * 0.75);
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(time * 2 + i));
      canvas.drawCircle(
        Offset(x, y),
        1.1 + (i % 3) * 0.45,
        Paint()..color = const Color(0xFFC9C7FF).withValues(alpha: twinkle),
      );
    }

    final ground = Path()
      ..moveTo(0, size.height * 0.88)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.76,
        size.width,
        size.height * 0.88,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(ground, Paint()..color = const Color(0xFF202B50));

    _drawWizard(canvas, size);
    _drawTarget(canvas, size);
    _drawProjectile(canvas, size);
  }

  void _drawWizard(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    final center = Offset(size.width * 0.22, size.height * 0.63);
    final robe = Path()
      ..moveTo(center.dx - unit * 0.09, center.dy + unit * 0.15)
      ..lineTo(center.dx, center.dy - unit * 0.08)
      ..lineTo(center.dx + unit * 0.1, center.dy + unit * 0.15)
      ..close();
    canvas.drawPath(
      robe,
      Paint()
        ..shader = ui.Gradient.linear(
          center.translate(-unit * 0.08, 0),
          center.translate(unit * 0.1, 0),
          const [Color(0xFF5864C9), Color(0xFF292D76)],
        ),
    );
    canvas.drawCircle(
      center.translate(0, -unit * 0.09),
      unit * 0.052,
      Paint()..color = const Color(0xFFFFD6B0),
    );

    final hat = Path()
      ..moveTo(center.dx - unit * 0.09, center.dy - unit * 0.12)
      ..lineTo(center.dx + unit * 0.02, center.dy - unit * 0.31)
      ..lineTo(center.dx + unit * 0.1, center.dy - unit * 0.12)
      ..close();
    canvas.drawPath(hat, Paint()..color = const Color(0xFF7B5CE1));
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(unit * 0.005, -unit * 0.12),
        width: unit * 0.23,
        height: unit * 0.045,
      ),
      Paint()..color = const Color(0xFFB99BFF),
    );
    canvas.drawCircle(
      center.translate(unit * 0.025, -unit * 0.23),
      unit * 0.018,
      Paint()
        ..color = const Color(0xFFFFD166)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    final staffTop = center.translate(unit * 0.15, -unit * 0.21);
    final staffBottom = center.translate(unit * 0.19, unit * 0.19);
    canvas.drawLine(
      staffTop,
      staffBottom,
      Paint()
        ..color = const Color(0xFFD7B77A)
        ..strokeWidth = unit * 0.018
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      staffTop,
      unit * 0.035,
      Paint()
        ..color = const Color(0xFFB99BFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      staffTop,
      unit * 0.018,
      Paint()..color = const Color(0xFFEDE2FF),
    );
    final bob = math.sin(time * 3) * unit * 0.008;
    canvas.drawCircle(
      center.translate(-unit * 0.1, unit * 0.03 + bob),
      unit * 0.012,
      Paint()..color = const Color(0xFFC9C7FF).withValues(alpha: 0.75),
    );
  }

  void _drawTarget(Canvas canvas, Size size) {
    final center = Offset(
      size.width * 0.77,
      size.height * (0.36 + (model.targetIndex % 3) * 0.13),
    );
    final radius = size.shortestSide * 0.09;
    final color = pitchBandColor(model.targetBand);
    canvas.drawCircle(
      center,
      radius * (1.15 + math.sin(time * 2.5) * 0.04),
      Paint()
        ..color = color.withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = color,
    );
    canvas.drawCircle(
      center,
      radius * 0.68,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color.withValues(alpha: 0.76),
    );
    canvas.drawCircle(
      center,
      radius * 0.25,
      Paint()..color = color.withValues(alpha: 0.85),
    );

    final feedback = model.feedbackRemaining > 0;
    final feedbackColor = model.lastHit == true ? Vx.cyan : Vx.pink;
    if (feedback) {
      canvas.drawCircle(
        center,
        radius * (1.35 + (0.45 - model.feedbackRemaining) * 0.8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = feedbackColor.withValues(
            alpha: model.feedbackRemaining / 0.45,
          ),
      );
    }
  }

  void _drawProjectile(Canvas canvas, Size size) {
    final projectile = model.projectile;
    if (projectile == null) return;
    final start = Offset(size.width * 0.34, size.height * 0.57);
    final target = Offset(
      size.width * 0.77,
      size.height * (0.36 + (model.targetIndex % 3) * 0.13),
    );
    final progress = Curves.easeOutCubic.transform(
      projectile.progress.clamp(0.0, 1.0),
    );
    final point = Offset.lerp(start, target, progress)!;
    final color = projectile.hits
        ? pitchBandColor(projectile.band)
        : const Color(0xFFFF668A);
    canvas.drawLine(
      start,
      point,
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      point,
      size.shortestSide * 0.027,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );
    canvas.drawCircle(
      point,
      size.shortestSide * 0.012,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_MagicVoicePainter old) =>
      old.model.revision != model.revision || old.time != time;
}

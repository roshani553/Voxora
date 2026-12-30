import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'magic_voice_game.dart';
import 'theme.dart';
import 'voice_bird_game.dart';
import 'voice_game_session.dart';

enum _GameKind { bird, magic }

class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  final VoicePitchSession _session = VoicePitchSession();
  _GameKind? _selectedGame;
  bool? _tabActive;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    if (_tabActive == true && !active) {
      _selectedGame = null;
      unawaited(_session.stop());
    }
    _tabActive = active;
  }

  void _exitGame() {
    if (!mounted) return;
    setState(() => _selectedGame = null);
  }

  @override
  void dispose() {
    unawaited(_session.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedGame;
    if (selected == _GameKind.bird) {
      return VoiceBirdGame(session: _session, onExit: _exitGame);
    }
    if (selected == _GameKind.magic) {
      return MagicVoiceGame(session: _session, onExit: _exitGame);
    }

    return VxPage(
      children: [
        const PageHeader(
          'Voice Games',
          'Choose a game and play using the pitch of your real voice.',
          centered: true,
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = constraints.maxWidth < 600
                ? constraints.maxWidth
                : math.min(440.0, (constraints.maxWidth - 20) / 2);
            return Wrap(
              alignment: WrapAlignment.center,
              spacing: 20,
              runSpacing: 20,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _GameCard(
                    title: 'Voice Bird 🐦',
                    description:
                        'Control a flying bird using your voice pitch. '
                        'Fly high, move low and avoid obstacles!',
                    icon: Icons.flutter_dash_rounded,
                    colors: const [Color(0xFF6DDAFF), Color(0xFF35A7B8)],
                    kind: _GameKind.bird,
                    onTap: () => setState(() => _selectedGame = _GameKind.bird),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _GameCard(
                    title: 'Magic Voice ✨',
                    description:
                        'Become a wizard and cast magical spells using '
                        'different voice pitches!',
                    icon: Icons.auto_awesome_rounded,
                    colors: const [Color(0xFF9A78FF), Color(0xFF593CBA)],
                    kind: _GameKind.magic,
                    onTap: () =>
                        setState(() => _selectedGame = _GameKind.magic),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _GameCard extends StatefulWidget {
  const _GameCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.colors,
    required this.kind,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final List<Color> colors;
  final _GameKind kind;
  final VoidCallback onTap;

  @override
  State<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<_GameCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedScale(
      scale: _hovered ? 1.015 : 1,
      duration: motion(context, 150),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Vx.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: widget.colors.first.withValues(alpha: 0.55),
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.colors.last.withValues(
                    alpha: _hovered ? 0.3 : 0.16,
                  ),
                  blurRadius: _hovered ? 28 : 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 180,
                  child: CustomPaint(
                    painter: _GamePreviewPainter(
                      widget.kind,
                      widget.colors,
                    ),
                    child: Center(
                      child: Icon(
                        widget.icon,
                        size: 78,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: widget.colors.first.withValues(alpha: 0.9),
                            blurRadius: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.description,
                        style: const TextStyle(height: 1.45),
                      ),
                      const SizedBox(height: 18),
                      GradientButton(
                        'Play Now',
                        icon: Icons.play_arrow_rounded,
                        onTap: widget.onTap,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _GamePreviewPainter extends CustomPainter {
  const _GamePreviewPainter(this.kind, this.colors);

  final _GameKind kind;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          colors,
        ),
    );
    if (kind == _GameKind.bird) {
      canvas.drawCircle(
        Offset(size.width * 0.8, size.height * 0.25),
        25,
        Paint()..color = const Color(0xFFFFE48A).withValues(alpha: 0.85),
      );
      for (var i = 0; i < 3; i++) {
        final x = size.width * (0.14 + i * 0.33);
        final y = size.height * (0.25 + (i % 2) * 0.2);
        final cloud = Paint()..color = Colors.white.withValues(alpha: 0.42);
        canvas
          ..drawCircle(Offset(x, y), 12, cloud)
          ..drawCircle(Offset(x + 15, y - 4), 15, cloud)
          ..drawCircle(Offset(x + 31, y), 11, cloud);
      }
      final hill = Path()
        ..moveTo(0, size.height * 0.83)
        ..quadraticBezierTo(
          size.width * 0.5,
          size.height * 0.62,
          size.width,
          size.height * 0.8,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(hill, Paint()..color = const Color(0xFF278F87));
    } else {
      for (var i = 0; i < 18; i++) {
        final x = (i * 37.0) % size.width;
        final y = (i * 23.0) % size.height;
        canvas.drawCircle(
          Offset(x, y),
          1.5 + i % 2,
          Paint()..color = Colors.white.withValues(alpha: 0.55),
        );
      }
      canvas.drawCircle(
        Offset(size.width * 0.78, size.height * 0.5),
        35,
        Paint()
          ..color = const Color(0xFFFFD166).withValues(alpha: 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
  }

  @override
  bool shouldRepaint(_GamePreviewPainter old) =>
      old.kind != kind || old.colors != colors;
}

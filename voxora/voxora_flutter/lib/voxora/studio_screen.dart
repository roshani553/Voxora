import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:voxora_engine/pitch_tracker.dart' as audio;
import 'png_download_stub.dart'
    if (dart.library.html) 'png_download_web.dart' as png_download;
import 'theme.dart';

enum Brush { wave, glow, pulse }

class Dab {
  Dab(this.pos, this.size, this.color, this.brush);
  final Offset pos; // 0..1 of canvas
  final double size;
  final Color color;
  final Brush brush;
}

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, this.onExport});
  final Future<void> Function(Uint8List png)? onExport;
  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final boundary = GlobalKey();
  final dabs = <Dab>[];
  final audio.PitchTracker _tracker = audio.PitchTracker();
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _audioSubscription;
  bool _starting = false;
  bool _stopping = false;
  bool _exporting = false;
  Brush brush = Brush.wave;
  Color color = Vx.cyan;
  audio.VoiceFrame frame = const audio.VoiceFrame(
    pitchHz: null,
    normalizedPitch: 0,
    volume: 0,
    steadiness: 0,
    confidence: 0,
  );
  int _dabCount = 0;
  int _artRevision = 0;

  Future<void> toggle() async {
    if (_starting || _stopping) return;
    if (_recorder != null) {
      await _stopRecording();
      return;
    }

    setState(() => _starting = true);
    final recorder = AudioRecorder();
    var recorderStarted = false;
    var keepRecorder = false;
    try {
      if (!await recorder.hasPermission()) {
        _showMessage('Microphone permission was denied.');
        return;
      }

      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          noiseSuppress: true,
        ),
      );
      recorderStarted = true;
      if (!mounted) return;

      _tracker.reset();
      _recorder = recorder;
      _audioSubscription = stream.listen(
        (samples) {
          if (identical(_recorder, recorder)) _processAudio(samples);
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Voice audio stream failed: $error');
          if (identical(_recorder, recorder)) {
            _showMessage('Microphone audio could not be processed.');
            unawaited(_stopRecording());
          }
        },
        onDone: () {
          if (identical(_recorder, recorder)) {
            unawaited(_stopRecording());
          }
        },
        cancelOnError: true,
      );
      keepRecorder = true;
      setState(() {});
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Could not start microphone capture: $error\n$stackTrace');
      _showMessage('Could not start the microphone.');
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not start microphone capture: $error\n$stackTrace');
      _showMessage('Could not start the microphone.');
    } finally {
      if (!keepRecorder) {
        await _releaseRecorder(recorder, stopFirst: recorderStarted);
      }
      if (mounted) setState(() => _starting = false);
    }
  }

  void _processAudio(Uint8List samples) {
    final next = _tracker.push(samples);
    setState(() {
      frame = next;
      if (next.pitchHz != null) {
        dabs.add(
          Dab(
            Offset((_dabCount++ % 200) / 200, 1 - next.normalizedPitch),
            3 + next.volume * 14,
            color,
            brush,
          ),
        );
        _artRevision++;
        if (dabs.length > 1500) dabs.removeAt(0);
      }
    });
  }

  Future<void> _stopRecording() async {
    final recorder = _recorder;
    if (recorder == null || _stopping) return;

    _stopping = true;
    _recorder = null;
    final subscription = _audioSubscription;
    _audioSubscription = null;
    _tracker.reset();
    if (mounted) {
      setState(() {
        frame = const audio.VoiceFrame(
          pitchHz: null,
          normalizedPitch: 0,
          volume: 0,
          steadiness: 0,
          confidence: 0,
        );
      });
    }

    try {
      await subscription?.cancel();
    } finally {
      try {
        await _releaseRecorder(recorder, stopFirst: true);
      } finally {
        _stopping = false;
        if (mounted) setState(() {});
      }
    }
  }

  Future<void> _releaseRecorder(
    AudioRecorder recorder, {
    required bool stopFirst,
  }) async {
    if (stopFirst) {
      try {
        await recorder.stop();
      } on PlatformException catch (error, stackTrace) {
        debugPrint('Could not stop microphone capture: $error\n$stackTrace');
      }
    }
    try {
      await recorder.dispose();
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Could not release microphone capture: $error\n$stackTrace');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> export() async {
    if (_exporting) return;
    if (dabs.isEmpty) {
      _showMessage('Canvas is empty. Paint something before exporting.');
      return;
    }

    _exporting = true;
    ui.Image? image;
    try {
      final render = boundary.currentContext?.findRenderObject();
      if (render is! RenderRepaintBoundary) {
        throw Exception('The artwork canvas is not available.');
      }
      image = await render.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null || data.lengthInBytes == 0) {
        throw Exception('Could not encode the artwork as a PNG.');
      }
      final png = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      if (widget.onExport != null) {
        await widget.onExport!(png);
      } else {
        await png_download.downloadPng(png, 'voxora-voice-artwork.png');
      }
      _showMessage('PNG exported');
    } on UnsupportedError catch (error, stackTrace) {
      debugPrint('PNG download is unavailable on this platform: $error\n$stackTrace');
      _showMessage('PNG download is only available in a browser.');
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not export artwork: $error\n$stackTrace');
      _showMessage('Could not export the PNG. Please try again.');
    } finally {
      try {
        image?.dispose();
      } finally {
        _exporting = false;
      }
    }
  }

  @override
  void dispose() {
    final subscription = _audioSubscription;
    _audioSubscription = null;
    final recorder = _recorder;
    _recorder = null;
    unawaited(() async {
      try {
        await subscription?.cancel();
      } finally {
        if (recorder != null) {
          await _releaseRecorder(recorder, stopFirst: true);
        }
      }
    }());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recording = _recorder != null;
    return VxPage(children: [
        const PageHeader('Voice Painting Studio', 'Paint with your voice. Demo audio only.'),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration:
              BoxDecoration(borderRadius: BorderRadius.circular(20)),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Vx.violet.withOpacity(0.3)),
          ),
          child: RepaintBoundary(
            key: boundary,
            child: Container(
              height: MediaQuery.of(context).size.width < 600 ? 300 : 380,
              color: Vx.surface,
              child: ClipRect(child: CustomPaint(painter: _Art(dabs, _artRevision))),
            ),
          ),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in Brush.values)
            ChoiceChip(
              label: Text('${b.name} brush'),
              selected: brush == b,
              onSelected: (_) => setState(() => brush = b),
            ),
          for (final c in const [Vx.cyan, Vx.blue, Vx.violet, Vx.pink])
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() => color = c),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: CircleAvatar(
                  backgroundColor: c,
                  child: color == c
                      ? const Icon(Icons.check_rounded, color: Vx.bg)
                      : null,
                ),
              ),
            ),
        ]),
        EvenGrid(minWidth: 96, children: [
          Metric('Pitch', '${(frame.normalizedPitch * 100).round()}%'),
          Metric('Volume', '${(frame.volume * 100).round()}%'),
          Metric('Steadiness', '${(frame.steadiness * 100).round()}%'),
        ]),
        GradientButton(recording ? 'Stop' : 'Start demo',
            icon: recording ? Icons.stop_rounded : Icons.mic_rounded,
            onTap: toggle),
        Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
          GradientButton('Clear',
              icon: Icons.delete_outline_rounded,
              kind: ButtonKind.secondary,
              onTap: () => setState(() {
                dabs.clear();
                _artRevision++;
              })),
          GradientButton('Export PNG',
              icon: Icons.download_rounded,
              kind: ButtonKind.secondary,
              onTap: export),
        ]),
      ]);
  }
}

class _Art extends CustomPainter {
  _Art(this.dabs, this.revision);
  final List<Dab> dabs;
  final int revision;
  @override
  void paint(Canvas canvas, Size s) {
    Offset at(Dab d) => Offset(d.pos.dx * s.width, d.pos.dy * s.height);
    for (var i = 0; i < dabs.length; i++) {
      final d = dabs[i];
      final p = Paint()..color = d.color;
      if (d.brush == Brush.wave) {
        if (i > 0 && dabs[i - 1].pos.dx < d.pos.dx) {
          canvas.drawLine(at(dabs[i - 1]), at(d),
              p..strokeWidth = d.size / 2..strokeCap = StrokeCap.round);
        }
      } else if (d.brush == Brush.glow) {
        p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
        canvas.drawCircle(at(d), d.size, p..color = d.color.withOpacity(0.5));
      } else if (i % 4 == 0) {
        canvas.drawCircle(at(d), d.size * 1.5,
            p..style = PaintingStyle.stroke..strokeWidth = 2);
      }
    }
  }

  @override
  bool shouldRepaint(_Art old) => old.revision != revision;
}

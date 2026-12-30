import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:voxora_engine/pitch_tracker.dart' as audio;

enum VoicePitchBand { low, medium, high }

double? pitchDeltaSemitones(double? pitchHz, double? baselineHz) {
  if (pitchHz == null ||
      baselineHz == null ||
      pitchHz <= 0 ||
      baselineHz <= 0) {
    return null;
  }
  return 12 * math.log(pitchHz / baselineHz) / math.ln2;
}

VoicePitchBand? voicePitchBand(double? semitoneDelta) {
  if (semitoneDelta == null) return null;
  if (semitoneDelta <= -2) return VoicePitchBand.low;
  if (semitoneDelta >= 2) return VoicePitchBand.high;
  return VoicePitchBand.medium;
}

class VoicePitchSession extends ChangeNotifier {
  static const _sampleRate = 16000;
  static const _calibrationDuration = Duration(seconds: 3);
  static const _minimumCalibrationSamples = 6;

  final audio.PitchTracker _tracker = audio.PitchTracker(
    sampleRate: _sampleRate,
  );
  final List<double> _calibrationSamples = [];

  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _subscription;
  Timer? _calibrationTimer;
  Future<void>? _stopFuture;
  bool _disposed = false;
  bool _starting = false;
  bool _stopping = false;
  bool _recording = false;
  bool _calibrating = false;
  bool _voiceDetected = false;
  int _generation = 0;
  double? _pitchHz;
  double? _baselineHz;
  String? _error;

  bool get isStarting => _starting;
  bool get isRecording => _recording;
  bool get isCalibrating => _calibrating;
  bool get voiceDetected => _voiceDetected;
  double? get pitchHz => _pitchHz;
  double? get baselineHz => _baselineHz;
  String? get error => _error;
  bool get isReady => _recording && !_calibrating && _baselineHz != null;

  double? get pitchSemitones => isReady && _voiceDetected
      ? pitchDeltaSemitones(_pitchHz, _baselineHz)
      : null;

  VoicePitchBand? get pitchBand => voicePitchBand(pitchSemitones);

  Future<bool> start({bool calibrate = true}) async {
    if (_disposed || _starting || _recording || _stopping) return false;

    final generation = ++_generation;
    _starting = true;
    _error = null;
    _pitchHz = null;
    _voiceDetected = false;
    if (calibrate || _baselineHz == null) {
      _baselineHz = null;
      _calibrationSamples.clear();
    }
    _notify();

    final recorder = AudioRecorder();
    _recorder = recorder;
    var streamStarted = false;
    try {
      if (!await recorder.hasPermission()) {
        _error = 'Microphone permission was denied.';
        return false;
      }
      if (generation != _generation || _disposed) return false;

      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
          noiseSuppress: true,
        ),
      );
      streamStarted = true;
      if (generation != _generation || _disposed) return false;

      _tracker.reset();
      _subscription = stream.listen(
        _onSamples,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Voice game audio stream failed: $error\n$stackTrace');
          _error = 'Microphone audio could not be processed.';
          unawaited(stop(clearBaseline: false));
        },
        onDone: () {
          if (_recording) {
            _error = 'Microphone audio stream stopped.';
            unawaited(stop(clearBaseline: false));
          }
        },
        cancelOnError: true,
      );
      _recording = true;
      _calibrating = _baselineHz == null;
      if (_calibrating) {
        _calibrationTimer = Timer(
          _calibrationDuration,
          _finishCalibration,
        );
      }
      _notify();
      return true;
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Could not start voice game microphone: $error\n$stackTrace');
      _error = 'Could not start the microphone.';
      return false;
    } on Exception catch (error, stackTrace) {
      debugPrint('Could not start voice game microphone: $error\n$stackTrace');
      _error = 'Could not start the microphone.';
      return false;
    } finally {
      _starting = false;
      if (!_recording && identical(_recorder, recorder)) {
        _recorder = null;
        await _releaseRecorder(recorder, stopFirst: streamStarted);
      }
      _notify();
    }
  }

  void _onSamples(Uint8List samples) {
    if (!_recording) return;
    final frame = _tracker.push(samples);
    _pitchHz = frame.pitchHz;
    _voiceDetected = frame.pitchHz != null;
    if (_calibrating && frame.pitchHz != null) {
      _calibrationSamples.add(frame.pitchHz!);
    }
    _notify();
  }

  void _finishCalibration() {
    if (!_calibrating || !_recording) return;
    _calibrationTimer = null;
    if (_calibrationSamples.length < _minimumCalibrationSamples) {
      _calibrating = false;
      _error = 'No clear voice detected. Try calibration again.';
      _notify();
      unawaited(stop(clearBaseline: false));
      return;
    }

    final sorted = [..._calibrationSamples]..sort();
    final middle = sorted.length ~/ 2;
    _baselineHz = sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
    _calibrating = false;
    _pitchHz = null;
    _voiceDetected = false;
    _tracker.reset();
    _notify();
  }

  Future<void> stop({bool clearBaseline = true}) {
    final stopInProgress = _stopFuture;
    if (stopInProgress != null) {
      if (clearBaseline && _baselineHz != null) {
        _baselineHz = null;
        _notify();
      }
      return stopInProgress;
    }

    _stopping = true;
    ++_generation;
    _calibrationTimer?.cancel();
    _calibrationTimer = null;
    _calibrating = false;
    _recording = false;
    _voiceDetected = false;
    _pitchHz = null;
    _tracker.reset();
    if (clearBaseline) _baselineHz = null;

    final subscription = _subscription;
    _subscription = null;
    final recorder = _recorder;
    _recorder = null;
    final completion = _finishStop(subscription, recorder);
    _stopFuture = completion;
    _notify();
    return completion;
  }

  Future<void> _finishStop(
    StreamSubscription<Uint8List>? subscription,
    AudioRecorder? recorder,
  ) async {
    try {
      await subscription?.cancel();
    } finally {
      try {
        if (recorder != null) {
          await _releaseRecorder(recorder, stopFirst: true);
        }
      } finally {
        _stopping = false;
        _stopFuture = null;
        _notify();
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
        debugPrint('Could not stop voice game microphone: $error\n$stackTrace');
      } on Exception catch (error, stackTrace) {
        debugPrint('Could not stop voice game microphone: $error\n$stackTrace');
      }
    }
    try {
      await recorder.dispose();
    } on PlatformException catch (error, stackTrace) {
      debugPrint(
        'Could not release voice game microphone: $error\n$stackTrace',
      );
    } on Exception catch (error, stackTrace) {
      debugPrint(
        'Could not release voice game microphone: $error\n$stackTrace',
      );
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> close() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    super.dispose();
  }
}

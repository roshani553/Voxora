import 'package:flutter_test/flutter_test.dart';
import 'package:voxora/voxora/magic_voice_game.dart';
import 'package:voxora/voxora/voice_bird_game.dart';
import 'package:voxora/voxora/voice_game_session.dart';

void main() {
  group('voice pitch mapping', () {
    test('maps pitch changes relative to the calibrated baseline', () {
      expect(pitchDeltaSemitones(400, 200), closeTo(12, 0.001));
      expect(pitchDeltaSemitones(100, 200), closeTo(-12, 0.001));
      expect(pitchDeltaSemitones(null, 200), isNull);
    });

    test('classifies pitch into low, medium and high ranges', () {
      expect(voicePitchBand(-2), VoicePitchBand.low);
      expect(voicePitchBand(0), VoicePitchBand.medium);
      expect(voicePitchBand(2), VoicePitchBand.high);
      expect(voicePitchBand(null), isNull);
    });
  });

  group('Voice Bird', () {
    test('higher pitch moves up, lower pitch moves down, silence holds', () {
      final higher = VoiceBirdModel()..step(0.05, 4);
      final lower = VoiceBirdModel()..step(0.05, -4);
      final silent = VoiceBirdModel();
      final initialY = silent.birdY;
      final initialObstacleX = silent.obstacles.first.x;
      silent.step(0.05, null);

      expect(higher.birdY, lessThan(0.5));
      expect(lower.birdY, greaterThan(0.5));
      expect(silent.birdY, initialY);
      expect(silent.obstacles.first.x, initialObstacleX);
    });

    test('scores a passed obstacle and ends on collision with a boundary', () {
      final scoring = VoiceBirdModel();
      for (var i = 0; i < 40; i++) {
        scoring.step(0.05, 0);
      }
      expect(scoring.score, 1);

      final collision = VoiceBirdModel();
      var gameOver = false;
      for (var i = 0; i < 100 && !gameOver; i++) {
        gameOver = collision.step(0.05, 4);
      }
      expect(gameOver, isTrue);

      final obstacleCollision = VoiceBirdModel()..birdY = 0.1;
      gameOver = false;
      for (var i = 0; i < 50 && !gameOver; i++) {
        gameOver = obstacleCollision.step(0.05, 0);
      }
      expect(gameOver, isTrue);
    });
  });

  group('Magic Voice', () {
    test('scores a matching spell but not a mismatched spell', () {
      final game = MagicVoiceModel();
      expect(game.cast(VoicePitchBand.low), isTrue);
      for (var i = 0; i < 13; i++) {
        game.step(0.05);
      }
      expect(game.score, 1);
      expect(game.misses, 0);

      expect(game.targetBand, VoicePitchBand.medium);
      expect(game.cast(VoicePitchBand.high), isTrue);
      for (var i = 0; i < 13; i++) {
        game.step(0.05);
      }
      expect(game.score, 1);
      expect(game.misses, 1);

      game.reset();
      expect(game.score, 0);
      expect(game.misses, 0);
      expect(game.projectile, isNull);
    });
  });
}

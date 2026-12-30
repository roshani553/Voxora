import 'package:flutter/material.dart';
import 'theme.dart';
import 'voice_game_session.dart';

class VoiceGameStatus extends StatelessWidget {
  const VoiceGameStatus({super.key, required this.session});

  final VoicePitchSession session;

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    final String status;
    if (session.isStarting) {
      statusColor = Vx.blue;
      status = 'Requesting microphone access…';
    } else if (session.isCalibrating) {
      statusColor = Vx.violet;
      status = 'Calibrating — speak comfortably for a few seconds';
    } else if (session.error != null) {
      statusColor = Vx.pink;
      status = session.error!;
    } else if (session.isRecording && session.voiceDetected) {
      statusColor = Vx.cyan;
      status = 'Voice detected · ${session.pitchHz!.round()} Hz';
    } else if (session.isRecording) {
      statusColor = Vx.pink;
      status = 'Microphone active · no clear voice detected';
    } else if (session.baselineHz != null) {
      statusColor = Vx.violet;
      status = 'Microphone paused · baseline ${session.baselineHz!.round()} Hz';
    } else {
      statusColor = Colors.white54;
      status = 'Microphone off · start a game to calibrate';
    }

    return GlassCard(
      child: Row(
        children: [
          Icon(
            session.isRecording ? Icons.mic_rounded : Icons.mic_off_rounded,
            color: statusColor,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(status)),
        ],
      ),
    );
  }
}

class VoiceGameTopBar extends StatelessWidget {
  const VoiceGameTopBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onExit,
  });

  final String title;
  final String subtitle;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IconButton(
        tooltip: 'Back to games',
        onPressed: onExit,
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
      ),
      const SizedBox(width: 4),
      Expanded(child: PageHeader(title, subtitle)),
    ],
  );
}

Color pitchBandColor(VoicePitchBand band) => switch (band) {
  VoicePitchBand.low => Vx.cyan,
  VoicePitchBand.medium => Vx.violet,
  VoicePitchBand.high => const Color(0xFFFFD166),
};

String pitchBandLabel(VoicePitchBand band) => switch (band) {
  VoicePitchBand.low => 'LOW',
  VoicePitchBand.medium => 'MEDIUM',
  VoicePitchBand.high => 'HIGH',
};

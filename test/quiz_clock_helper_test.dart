import 'package:edu_flow/features/quizzes/data/models/quiz_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuizClockHelper server-authoritative countdown', () {
    test('adjusts remaining seconds when device clock is 5 minutes behind server', () {
      final serverNow = DateTime.utc(2026, 12, 28, 12, 0, 0);
      final localClockBehind = DateTime.utc(2026, 12, 28, 11, 55, 0);
      final expiresAt = DateTime.utc(2026, 12, 28, 12, 10, 0);

      final offsetMs = QuizClockHelper.computeClockOffsetMs(
        serverTime: serverNow,
        localNow: localClockBehind,
      );

      final remaining = QuizClockHelper.remainingSeconds(
        expiresAt: expiresAt,
        clockOffsetMs: offsetMs,
        localNow: localClockBehind,
      );

      expect(remaining, 600); // Exactly 10 minutes, unaffected by 5m clock drift
    });

    test('clamps remaining seconds to 0 after expiry', () {
      final expiresAt = DateTime.utc(2026, 12, 28, 12, 0, 0);
      final afterExpiry = DateTime.utc(2026, 12, 28, 12, 1, 30);

      final remaining = QuizClockHelper.remainingSeconds(
        expiresAt: expiresAt,
        clockOffsetMs: 0,
        localNow: afterExpiry,
      );

      expect(remaining, 0);
    });
  });
}

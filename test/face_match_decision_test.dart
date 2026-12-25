import 'package:flutter_test/flutter_test.dart';
import 'package:parent_verification_app/services/face_match_decision.dart';

void main() {
  group('isConfidentFaceMatch', () {
    test('accepts a threshold-clearing score when there is no second face', () {
      expect(isConfidentFaceMatch(bestScore: 0.8, secondBestScore: -1), isTrue);
    });

    test('rejects a score below the match threshold', () {
      expect(
        isConfidentFaceMatch(bestScore: 0.70, secondBestScore: -1),
        isFalse,
      );
    });

    test(
      'rejects a close result when another registered face scores similarly',
      () {
        expect(
          isConfidentFaceMatch(bestScore: 0.82, secondBestScore: 0.79),
          isFalse,
        );
      },
    );

    test('accepts a clear lead over the next registered face', () {
      expect(
        isConfidentFaceMatch(bestScore: 0.82, secondBestScore: 0.7),
        isTrue,
      );
    });
  });
}

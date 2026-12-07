import 'package:flutter_test/flutter_test.dart';
import 'package:mathmentor/core/chapter_guard.dart';

void main() {
  group('flags a question from another unit', () {
    const Map<String, (int, int)> cases = <String, (int, int)>{
      // question: (chosen unit, expected suggestion)
      'Find the inverse of the matrix [[1, 2], [3, 4]]': (1, 2),
      'Evaluate the determinant of A': (3, 2),
      'Find the dot product of 2i + 3j - k and i - j + k': (1, 3),
      'Simplify (3 + 4i)(2 - i)': (3, 1),
      'Show the number on an Argand diagram': (2, 1),
      'Find the 10th term of the arithmetic progression 2, 5, 8': (1, 4),
      'In how many ways can 5 boys sit in a row?': (3, 6),
      'Find the value of 10C3': (2, 6),
      'A die is thrown. What is the probability of a six?': (1, 6),
      'Prove by mathematical induction that 1 + 2 + ... + n = n(n+1)/2': (2, 7),
      'Find the middle term in the expansion of (x + 1/x)^10': (3, 7),
      'Maximise z = 3x + 2y subject to the constraints x + y <= 4': (1, 9),
      'Find the domain of f(x) = sqrt(x - 2)': (1, 8),
      'Using the law of cosines solve the triangle a = 3, b = 4, c = 5': (
        2,
        11,
      ),
      'Find the principal value of sin^-1(1/2)': (3, 12),
      'Find the sum of the series by the method of differences': (1, 5),
    };
    for (final MapEntry<String, (int, int)> c in cases.entries) {
      test(c.key, () {
        expect(ChapterGuard.suggestOtherUnit(c.key, c.value.$1), c.value.$2);
      });
    }
  });

  group('lets these through', () {
    const Map<String, int> cases = <String, int>{
      // Right chapter.
      'Find the inverse of the matrix [[1, 2], [3, 4]]': 2,
      'Simplify (3 + 4i)(2 - i)': 1,
      'In how many ways can 5 boys sit in a row?': 6,
      // Too little evidence to say.
      'Solve x^2 - 5x + 6 = 0': 1,
      'Find x if 2x + 3 = 7': 9,
      'x ki value nikalo: 3x - 7 = 11': 4,
      '': 3,
      // Urdu script: no keywords, the server decides.
      'میٹرکس کا معکوس معلوم کریں': 1,
      // Related units never block each other.
      'Solve sin(x + 30) = 1/2': 12,
      'Prove that sin(A + B) sin(A - B) = sin^2 A - sin^2 B': 11,
      'Find the coefficient of x^3 in (1 + x)^7 using 7C3': 6,
      'Find the sum of the geometric series 1 + 1/2 + 1/4 + ...': 5,
      'Draw the graph of y = sin x and find its domain and range': 12,
      // Mixed topics that still mention the chosen unit.
      'Find the determinant of the matrix with complex entries 1 + i': 2,
      'Find the vector product and the area of the triangle': 3,
    };
    for (final MapEntry<String, int> c in cases.entries) {
      test('"${c.key}" in unit ${c.value}', () {
        expect(ChapterGuard.suggestOtherUnit(c.key, c.value), isNull);
      });
    }
  });

  test('two equally likely other units: no guess', () {
    // One strong sign each for matrices and vectors.
    expect(ChapterGuard.suggestOtherUnit('matrix and vector', 9), isNull);
  });

  test('one weak sign is not enough', () {
    expect(ChapterGuard.suggestOtherUnit('Toss a coin', 3), isNull);
    expect(
      ChapterGuard.suggestOtherUnit('Toss a coin and roll a die', 3),
      isNull,
    );
    expect(
      ChapterGuard.suggestOtherUnit('Toss a coin: find the probability', 3),
      6,
    );
  });
}

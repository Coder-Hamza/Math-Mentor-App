/// Instant, offline check that a solver question fits the chosen chapter.
///
/// Each HSC-I unit has tell-tale words and notation. A question is flagged only on
/// strong evidence: NOTHING points to the chosen unit, while another unit scores at
/// least [_threshold] (one strong sign such as "matrix" or "nCr", or two weaker ones).
/// Anything unclear passes; the server's AI check is the second line of defence.
class ChapterGuard {
  ChapterGuard._();

  static const int _threshold = 2;

  /// Units whose topics overlap in real questions; they never block each other
  /// (e.g. "solve sin(x + 30°) = 1/2" is unit 12 but looks like unit 10).
  static const List<Set<int>> _families = <Set<int>>[
    <int>{4, 5}, // sequences / series
    <int>{6, 7}, // counting / binomial coefficients
    <int>{8, 12}, // functions / graphs of trig functions
    <int>{10, 11, 12}, // trigonometry
  ];

  static bool _related(int a, int b) =>
      _families.any((Set<int> f) => f.contains(a) && f.contains(b));

  /// The unit number the question seems to belong to instead of [chosenUnit], or
  /// null when it fits (or there is not enough evidence to say).
  static int? suggestOtherUnit(String question, int chosenUnit) {
    final String text = _normalize(question);
    if (text.isEmpty) {
      return null;
    }
    final Map<int, int> scores = <int, int>{
      for (final MapEntry<int, List<_Sign>> unit in _signs.entries)
        unit.key: _score(text, unit.value),
    };
    if ((scores[chosenUnit] ?? 0) > 0) {
      return null;
    }
    int? best;
    int bestScore = 0;
    bool tie = false;
    for (final MapEntry<int, int> entry in scores.entries) {
      if (entry.value > bestScore) {
        best = entry.key;
        bestScore = entry.value;
        tie = false;
      } else if (entry.value == bestScore && entry.value > 0) {
        tie = true;
      }
    }
    // Two other units equally likely: say nothing rather than guess wrong.
    if (best == null ||
        bestScore < _threshold ||
        tie ||
        _related(best, chosenUnit)) {
      return null;
    }
    return best;
  }

  static String _normalize(String question) => question
      .toLowerCase()
      .replaceAll('×', 'x')
      .replaceAll('·', '.')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static int _score(String text, List<_Sign> signs) {
    int score = 0;
    for (final _Sign sign in signs) {
      if (sign.pattern.hasMatch(text)) {
        score += sign.weight;
      }
    }
    return score;
  }

  /// Unit number -> its signs. Words match whole words (with an optional plural).
  static final Map<int, List<_Sign>> _signs = <int, List<_Sign>>{
    1: <_Sign>[
      _Sign.strong(r'complex numbers?'),
      _Sign.strong(r'imaginary'),
      _Sign.strong(r'argand'),
      _Sign.strong(r'iota'),
      _Sign.words(<String>['conjugate', 'polar form', 'de moivre']),
      // 3 + 4i, 2 - i, i^2
      _Sign.strong(r'\d\s*[+-]\s*\d*\s*i\b(?!\s*[+-]\s*\d*\s*[jk]\b)'),
      _Sign.strong(r'\bi\s*\^\s*\d'),
    ],
    2: <_Sign>[
      _Sign.strong(r'matri(x|ces)'),
      _Sign.strong(r'determinants?'),
      _Sign.strong(r'adjoint'),
      _Sign.strong(r"cramer'?s?"),
      _Sign.words(<String>['transpose', 'singular', 'non-singular', 'echelon']),
      _Sign.strong(r'\[\s*\[|\]\s*\]'), // [[1, 2], [3, 4]]
    ],
    3: <_Sign>[
      _Sign.strong(r'vectors?'),
      _Sign.strong(r'dot product|cross product|scalar product|vector product'),
      _Sign.strong(r'direction (cosines?|ratios?)'),
      _Sign.strong(r'triple product'),
      // 2i + 3j - k
      _Sign.strong(r'\d*\s*i\s*[+-]\s*\d*\s*j\b|\bj\s*[+-]\s*\d*\s*k\b'),
      _Sign.words(<String>['collinear', 'coplanar', 'position vector']),
    ],
    4: <_Sign>[
      _Sign.strong(
        r'(arithmetic|geometric|harmonic) (progressions?|sequences?|series)',
      ),
      _Sign.strong(r'\b[agh]\.\s?p\b\.?'),
      _Sign.strong(r'(arithmetic|geometric|harmonic) means?'),
      _Sign.strong(r'common (difference|ratio)'),
      _Sign.words(<String>['nth term', 'n-th term', 'infinite geometric']),
    ],
    5: <_Sign>[
      _Sign.strong(r'sigma|Σ|∑'),
      _Sign.strong(r'method of differences?'),
      _Sign.strong(r'arithmetico[- ]geometric'),
      _Sign.words(<String>[
        'sum of the series',
        'sum to n terms',
        'sum of squares',
        'sum of cubes',
      ]),
    ],
    6: <_Sign>[
      _Sign.strong(r'permutations?'),
      _Sign.strong(r'combinations?'),
      _Sign.strong(r'probability'),
      _Sign.strong(r'\b(\d+|n)\s*[pc]\s*(\d+|r)\b'), // 5C2, nPr, 10 c 3
      _Sign.strong(r'how many (different )?ways'),
      _Sign.words(<String>[
        'factorial',
        'arrange',
        'arrangements',
        'dice',
        'die',
        'coin',
        'cards',
        'committee',
        'selected',
      ]),
    ],
    7: <_Sign>[
      _Sign.strong(r'induction'),
      _Sign.strong(r'binomial'),
      _Sign.strong(r'middle terms?'),
      _Sign.strong(r'general term'),
      _Sign.words(<String>['expansion', 'expand', 'coefficient of']),
    ],
    8: <_Sign>[
      _Sign.strong(r'domain'),
      _Sign.strong(r'composite|composition'),
      _Sign.strong(r'inverse (of the )?function'),
      _Sign.strong(r'\bf\s*o\s*g\b|\bg\s*o\s*f\b|f\s*\(\s*g\s*\('),
      _Sign.words(<String>[
        'function',
        'functions',
        'range',
        'one-one',
        'one-to-one',
        'onto',
        'bijective',
        'f(x)',
      ]),
    ],
    9: <_Sign>[
      _Sign.strong(r'linear programming'),
      _Sign.strong(r'feasible'),
      _Sign.strong(r'objective function'),
      _Sign.strong(r'corner[- ]points?'),
      _Sign.strong(r'(maxim|minim)i[sz]e|subject to'),
      _Sign.words(<String>['constraints', 'inequalities', 'optimal']),
    ],
    10: <_Sign>[
      _Sign.strong(r'(sin|cos|tan)\s*\(\s*\w+\s*[+-]\s*\w+\s*\)'),
      _Sign.strong(r'(double|half)[- ]angle'),
      _Sign.strong(r'product[- ]to[- ]sum|sum[- ]to[- ]product'),
      _Sign.strong(r'sum and difference'),
      _Sign.words(<String>['identity', 'identities']),
    ],
    11: <_Sign>[
      _Sign.strong(r'law of (sines|cosines|tangents)'),
      _Sign.strong(r'(sine|cosine|tangent) (rule|law)'),
      _Sign.strong(r'oblique'),
      _Sign.strong(
        r'circum(radius|circle|scribed)|in-?radius|escribed|in-?circle',
      ),
      _Sign.strong(r'angles? of (elevation|depression)'),
      _Sign.strong(r'solve the triangle'),
      _Sign.words(<String>['triangle', "hero's", 'heron']),
    ],
    12: <_Sign>[
      _Sign.strong(r'principal values?'),
      _Sign.strong(
        r'(sin|cos|tan|cot|sec|cosec)\s*\^?\s*-\s*1|arc(sin|cos|tan)',
      ),
      _Sign.strong(r'inverse trigonometric'),
      _Sign.strong(r'general solution'),
      _Sign.strong(r'trigonometric equations?'),
      _Sign.words(<String>[
        'period',
        'periodic',
        'graph of sin',
        'graph of cos',
      ]),
    ],
  };
}

class _Sign {
  /// One match is enough on its own (weight 2).
  _Sign.strong(String pattern)
    : pattern = RegExp(pattern, caseSensitive: false, unicode: true),
      weight = 2;

  /// Weaker hints (weight 1 each, as one sign however many words match).
  _Sign.words(List<String> words)
    : pattern = RegExp(
        '(^|[^a-z])(${words.map(RegExp.escape).join('|')})s?(?=[^a-z]|\$)',
        caseSensitive: false,
      ),
      weight = 1;

  final RegExp pattern;
  final int weight;
}

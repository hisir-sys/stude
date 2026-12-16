/// Works out which classes (8-12) a CBSE circular is about, from its title.
/// An empty result means "general": show it to everyone.
class NoticeClassifier {
  const NoticeClassifier._();

  static const _num = r'(?:viii|xii|xi|ix|x|\d{1,2}(?:st|nd|rd|th)?)';

  /// "Class XII", "Classes X & XII", "Class IX to XII", "class 10th".
  static final _classList = RegExp(
    r'\bclass(?:es)?\b[\s:.\-]*(' +
        _num +
        r'(?:\s*(?:,|&|and|to|-|–|/)\s*' +
        _num +
        r')*)(?![a-z0-9])',
  );

  /// Roman numerals that are rarely anything else, even without the word "class".
  static final _bareRoman = RegExp(r'\b(viii|xii|xi|ix)\b');
  static final _bareOrdinal = RegExp(r'\b(8|9|10|11|12)th\b');

  /// "X" on its own is too ambiguous, so it only counts when joined to another numeral.
  static final _xNextToRoman = RegExp(
    r'\bx\b\s*(?:&|and|,|/|to|-|–)\s*(?:xii|xi|ix|viii)\b'
    r'|\b(?:xii|xi|ix|viii)\b\s*(?:&|and|,|/|to|-|–)\s*x\b',
  );

  static Set<int> classesFor(String title) {
    final t = title.toLowerCase();
    final found = <int>{};

    for (final m in _classList.allMatches(t)) {
      found.addAll(_parseList(m.group(1)!));
    }
    for (final m in _bareRoman.allMatches(t)) {
      found.add(_value(m.group(1)!));
    }
    for (final m in _bareOrdinal.allMatches(t)) {
      found.add(int.parse(m.group(1)!));
    }
    if (_xNextToRoman.hasMatch(t)) found.add(10);

    // Board names. Longer phrases are removed once matched so that
    // "senior secondary" is not also read as plain "secondary".
    var rest = t;
    void take(List<String> phrases, Set<int> classes) {
      var hit = false;
      for (final p in phrases) {
        if (rest.contains(p)) {
          hit = true;
          rest = rest.replaceAll(p, ' ');
        }
      }
      if (hit) found.addAll(classes);
    }

    take(const ['senior secondary', 'sr. secondary', 'sr secondary'], const {11, 12});
    take(const ['aissce', 'senior school certificate'], const {12});
    take(const ['aisse', 'secondary school examination'], const {10});
    if (RegExp(r'\bsecondary\b').hasMatch(rest)) found.addAll(const {9, 10});

    return found.where((c) => c >= 8 && c <= 12).toSet();
  }

  static Set<int> _parseList(String list) {
    final out = <int>{};
    int? prev;
    var range = false;
    final tokens = RegExp('($_num)|(\\bto\\b|-|–)');
    for (final m in tokens.allMatches(list)) {
      if (m.group(1) != null) {
        final v = _value(m.group(1)!);
        if (range && prev != null) {
          final lo = prev < v ? prev : v;
          final hi = prev < v ? v : prev;
          for (var c = lo; c <= hi; c++) {
            out.add(c);
          }
        } else {
          out.add(v);
        }
        prev = v;
        range = false;
      } else {
        range = true;
      }
    }
    return out;
  }

  static int _value(String token) {
    const roman = {'viii': 8, 'ix': 9, 'x': 10, 'xi': 11, 'xii': 12};
    final r = roman[token];
    if (r != null) return r;
    return int.parse(token.replaceAll(RegExp(r'[^0-9]'), ''));
  }
}

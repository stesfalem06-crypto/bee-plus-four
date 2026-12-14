// Awet (Four 2.0): on-device step-by-step solver for Grade 9–12 Mathematics and Physics.
//
// Pure Dart, no network, no packages: test/awet_solver_test.dart covers every topic. The Tutor page asks
// [AwetSolver.solve] first; when it returns null the question goes to the notes/exam search as before.
// Topics: arithmetic & trig values, linear / quadratic / cubic / exponential / basic trig equations, 2x2 linear
// systems, polynomial derivatives and integrals, statistics, counting & probability, matrices (2x2 / 3x3), vectors,
// Pythagoras, sequences, and physics (kinematics, forces & momentum, energy, work & power, waves, electricity,
// heat, density & pressure) by chaining formulas from the quantities found in the question.
import 'dart:math' as math;

/// One solved problem.
class AwetSolution {
  AwetSolution(this.topic, this.title, this.steps, this.answer);

  /// e.g. "Algebra", "Physics · Kinematics"
  final String topic;
  final String title;
  final List<String> steps;
  final String answer;

  @override
  String toString() => '$topic: $title\n${steps.join('\n')}\n=> $answer';
}

String fmt(double x) {
  if (x.isNaN) return 'undefined';
  if (x.isInfinite) return x > 0 ? '∞' : '-∞';
  if ((x - x.roundToDouble()).abs() < 1e-9) {
    final r = x.roundToDouble();
    return (r == 0 ? 0.0 : r).toStringAsFixed(0);
  }
  final a = x.abs();
  String s;
  if (a >= 1e6 || a < 1e-4) {
    s = x.toStringAsExponential(3);
  } else {
    s = x.toStringAsFixed(a >= 100 ? 2 : 4);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

abstract class _Node {
  double eval(double x);
  Map<int, double>? poly();
}

class _Num extends _Node {
  _Num(this.v);
  final double v;
  @override
  double eval(double x) => v;
  @override
  Map<int, double>? poly() => {0: v};
}

class _Var extends _Node {
  @override
  double eval(double x) => x;
  @override
  Map<int, double>? poly() => {1: 1};
}

class _Neg extends _Node {
  _Neg(this.a);
  final _Node a;
  @override
  double eval(double x) => -a.eval(x);
  @override
  Map<int, double>? poly() => _pScale(a.poly(), -1);
}

class _Bin extends _Node {
  _Bin(this.op, this.a, this.b);
  final String op;
  final _Node a, b;
  @override
  double eval(double x) {
    final p = a.eval(x), q = b.eval(x);
    switch (op) {
      case '+':
        return p + q;
      case '-':
        return p - q;
      case '*':
        return p * q;
      case '/':
        return p / q;
      default:
        return math.pow(p, q).toDouble();
    }
  }

  @override
  Map<int, double>? poly() {
    final p = a.poly(), q = b.poly();
    if (p == null || q == null) return null;
    switch (op) {
      case '+':
        return _pAdd(p, q);
      case '-':
        return _pAdd(p, _pScale(q, -1)!);
      case '*':
        final out = <int, double>{};
        p.forEach((i, x) => q.forEach((j, y) => out[i + j] = (out[i + j] ?? 0) + x * y));
        return _pClean(out);
      case '/':
        if (_pDeg(q) != 0) return null;
        final c = q[0] ?? 0;
        if (c == 0) return null;
        return _pScale(p, 1 / c);
      default:
        if (_pDeg(q) != 0) return null;
        final e = q[0] ?? 0;
        if (e < 0 || e != e.roundToDouble() || e > 6) return null;
        var r = <int, double>{0: 1};
        for (var k = 0; k < e.toInt(); k++) {
          final out = <int, double>{};
          r.forEach((i, x) => p.forEach((j, y) => out[i + j] = (out[i + j] ?? 0) + x * y));
          r = out;
        }
        return _pClean(r);
    }
  }
}

class _Fn extends _Node {
  _Fn(this.name, this.a);
  final String name;
  final _Node a;
  static const _deg = math.pi / 180;
  @override
  double eval(double x) {
    final v = a.eval(x);
    switch (name) {
      case 'sin':
        return _snap(math.sin(v * _deg));
      case 'cos':
        return _snap(math.cos(v * _deg));
      case 'tan':
        return _snap(math.tan(v * _deg));
      case 'asin':
        return math.asin(v) / _deg;
      case 'acos':
        return math.acos(v) / _deg;
      case 'atan':
        return math.atan(v) / _deg;
      case 'sqrt':
        return math.sqrt(v);
      case 'ln':
        return math.log(v);
      case 'log':
        return math.log(v) / math.ln10;
      case 'abs':
        return v.abs();
      default:
        return double.nan;
    }
  }

  @override
  Map<int, double>? poly() {
    final p = a.poly();
    if (p == null || _pDeg(p) != 0) return null;
    return {0: eval(0)};
  }
}

double _snap(double v) => (v - v.roundToDouble()).abs() < 1e-12 ? v.roundToDouble() : v;

Map<int, double>? _pScale(Map<int, double>? p, double k) => p == null ? null : _pClean({for (final e in p.entries) e.key: e.value * k});
Map<int, double> _pAdd(Map<int, double> p, Map<int, double> q) {
  final out = Map<int, double>.of(p);
  q.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
  return _pClean(out);
}

Map<int, double> _pClean(Map<int, double> p) => {for (final e in p.entries) if (e.value.abs() > 1e-12) e.key: e.value};
int _pDeg(Map<int, double> p) => p.isEmpty ? 0 : p.keys.reduce(math.max);

/// Polynomial as text, highest power first: 3x² - 2x + 1
String polyText(Map<int, double> p, {String v = 'x'}) {
  final ks = p.keys.toList()..sort((a, b) => b.compareTo(a));
  if (ks.isEmpty) return '0';
  final b = StringBuffer();
  for (final k in ks) {
    final c = p[k]!;
    final neg = c < 0;
    final a = c.abs();
    if (b.isEmpty) {
      if (neg) b.write('-');
    } else {
      b.write(neg ? ' - ' : ' + ');
    }
    final coef = (a == 1 && k != 0) ? '' : fmt(a);
    b.write(coef);
    if (k >= 1) b.write(v);
    if (k >= 2) b.write(_sup(k));
  }
  return b.toString();
}

String _sup(int k) {
  const m = {'0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹'};
  return k.toString().split('').map((c) => m[c]!).join();
}

/// Normalises what students type (², ×, ÷, −, √, π, "x squared" …).
String normalize(String s) {
  var t = s.toLowerCase();
  t = t
      .replaceAll('²', '^2')
      .replaceAll('³', '^3')
      .replaceAll('×', '*')
      .replaceAll('·', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll('–', '-')
      .replaceAll('π', 'pi')
      .replaceAll('√', 'sqrt')
      .replaceAll(' squared', '^2')
      .replaceAll(' cubed', '^3')
      .replaceAll('°', '');
  return t;
}

class _Parser {
  _Parser(String src) : toks = _tokens(src);
  final List<String> toks;
  int i = 0;

  static final _fns = {'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sqrt', 'ln', 'log', 'abs'};
  static bool _isNum(String t) => RegExp(r'^[\d.]').hasMatch(t);

  static List<String> _tokens(String s) {
    final out = <String>[];
    final re = RegExp(r'\d+(?:\.\d+)?|\.\d+|[a-z]+|[+\-*/^()]');
    for (final m in re.allMatches(s.replaceAll(' ', ''))) {
      final t = m.group(0)!;
      if (RegExp(r'^[a-z]+$').hasMatch(t) && !_fns.contains(t) && t != 'pi' && t != 'e') {
        out.addAll(t.split(''));
        continue;
      }
      out.add(t);
    }
    final res = <String>[];
    for (var k = 0; k < out.length; k++) {
      if (k > 0) {
        final p = out[k - 1], c = out[k];
        final pEnd = _isNum(p) || p == ')' || p == 'x' || p == 'pi' || p == 'e';
        final cStart = _isNum(c) || c == '(' || c == 'x' || c == 'pi' || c == 'e' || _fns.contains(c);
        if (pEnd && cStart && !(_isNum(p) && _isNum(c))) res.add('*');
      }
      res.add(out[k]);
    }
    return res;
  }

  _Node? parse() {
    try {
      final n = _expr();
      return i == toks.length ? n : null;
    } catch (_) {
      return null;
    }
  }

  String? get _peek => i < toks.length ? toks[i] : null;

  _Node _expr() {
    var n = _term();
    while (_peek == '+' || _peek == '-') {
      final op = toks[i++];
      n = _Bin(op, n, _term());
    }
    return n;
  }

  _Node _term() {
    var n = _unary();
    while (_peek == '*' || _peek == '/') {
      final op = toks[i++];
      n = _Bin(op, n, _unary());
    }
    return n;
  }

  _Node _unary() {
    if (_peek == '-') {
      i++;
      return _Neg(_unary());
    }
    if (_peek == '+') {
      i++;
      return _unary();
    }
    return _power();
  }

  _Node _power() {
    final b = _atom();
    if (_peek == '^') {
      i++;
      return _Bin('^', b, _unary());
    }
    return b;
  }

  _Node _atom() {
    final t = _peek;
    if (t == null) throw const FormatException('end');
    i++;
    if (t == '(') {
      final n = _expr();
      if (_peek != ')') throw const FormatException(')');
      i++;
      return n;
    }
    if (_isNum(t)) return _Num(double.parse(t));
    if (t == 'x') return _Var();
    if (t == 'pi') return _Num(math.pi);
    if (t == 'e') return _Num(math.e);
    if (_fns.contains(t)) {
      if (_peek == '(') return _Fn(t, _atom());
      if (_peek == '-') {
        i++;
        return _Fn(t, _Neg(_power()));
      }
      return _Fn(t, _power());
    }
    throw FormatException('token $t');
  }
}

_Node? parseExpr(String s) => _Parser(s).parse();

// ───────────────────────────────────────────────────────────── solver

abstract final class AwetSolver {
  /// Solves [question] step by step, or returns null when it is not a calculation Awet recognises.
  static AwetSolution? solve(String question) {
    final q = normalize(question.trim());
    if (q.isEmpty) return null;
    for (final f in <AwetSolution? Function(String)>[
      AwetPhysics.solve,
      _stats,
      _counting,
      _matrix,
      _vector,
      _pythagoras,
      _sequence,
      _calculus,
      _system,
      _trigEquation,
      _expEquation,
      _equation,
      _arithmetic,
    ]) {
      try {
        final r = f(q);
        if (r != null) return r;
      } catch (_) {}
    }
    return null;
  }

  static final _num = RegExp(r'-?\d+(?:\.\d+)?');
  static List<double> nums(String s) => [for (final m in _num.allMatches(s)) double.parse(m.group(0)!)];

  static String _stripLead(String q) => q
      .replaceFirst(RegExp(r"^(please\s+)?(solve|find|calculate|compute|evaluate|simplify|what is|what's|work out)\s*(for\s+x\s*)?[:,]?\s*"), '')
      .replaceAll(RegExp(r'\s*\?+\s*$'), '')
      .trim();

  static String _pretty(String e) => e.replaceAll('*', '×').replaceAll('sqrt', '√').replaceAll('pi', 'π');
  static String _signed(double v) => v < 0 ? '- ${fmt(-v)}' : '+ ${fmt(v)}';

  // ── arithmetic / trig values ────────────────────────────────────────────
  static AwetSolution? _arithmetic(String q) {
    final e = _stripLead(q);
    if (e.contains('x') || !RegExp(r'\d').hasMatch(e)) return null;
    if (RegExp(r'[a-z]').hasMatch(e.replaceAll(RegExp(r'sqrt|asin|acos|atan|sin|cos|tan|log|ln|pi|abs'), ''))) return null;
    final n = parseExpr(e);
    if (n == null) return null;
    final v = n.eval(0);
    if (v.isNaN) return null;
    final steps = <String>[];
    for (final m in RegExp(r'(sin|cos|tan)\s*\(?\s*(-?\d+(?:\.\d+)?)\s*\)?').allMatches(e)) {
      final a = double.parse(m.group(2)!);
      steps.add('${m.group(1)} ${fmt(a)}° = ${fmt(_Fn(m.group(1)!, _Num(a)).eval(0))}  (angles in degrees)');
    }
    for (final m in RegExp(r'sqrt\s*\(?\s*(\d+(?:\.\d+)?)\s*\)?').allMatches(e)) {
      final a = double.parse(m.group(1)!);
      steps.add('√${fmt(a)} = ${fmt(math.sqrt(a))}');
    }
    for (final m in RegExp(r'log\s*\(?\s*(\d+(?:\.\d+)?)\s*\)?').allMatches(e)) {
      final a = double.parse(m.group(1)!);
      steps.add('log ${fmt(a)} = ${fmt(math.log(a) / math.ln10)}  (base 10)');
    }
    steps.add('Order of operations: brackets, powers, × and ÷, then + and −.');
    steps.add('${_pretty(e)} = ${fmt(v)}');
    return AwetSolution('Arithmetic', 'Evaluate ${_pretty(e)}', steps, fmt(v));
  }

  // ── linear / quadratic / cubic equations ────────────────────────────────
  static AwetSolution? _equation(String q) {
    final e = _stripLead(q).replaceAll(RegExp(r'\s*(for x|,?\s*find x)\s*'), ' ').trim();
    String l, r;
    if (e.contains('=')) {
      final parts = e.split('=');
      if (parts.length != 2) return null;
      l = parts[0];
      r = parts[1];
    } else if (RegExp(r'\b(roots?|zeros?)\b').hasMatch(q) && e.contains('x')) {
      l = e.replaceAll(RegExp(r'^.*?(roots?|zeros?)\s*(of)?\s*'), '');
      r = '0';
    } else {
      return null;
    }
    if (!(l + r).contains('x')) return null;
    final pl = parseExpr(l)?.poly(), pr = parseExpr(r)?.poly();
    if (pl == null || pr == null) return null;
    return solvePoly(_pAdd(pl, _pScale(pr, -1)!));
  }

  static AwetSolution? solvePoly(Map<int, double> p) {
    final d = _pDeg(p);
    final steps = <String>['Bring every term to one side: ${polyText(p)} = 0'];
    final a = p[d] ?? 0;
    if (d == 1) {
      final b = p[0] ?? 0;
      steps.add('Move the constant: ${fmt(a)}x = ${fmt(-b)}');
      steps.add('Divide both sides by ${fmt(a)}: x = ${fmt(-b)} ÷ ${fmt(a)}');
      final x = -b / a;
      steps.add('Check: put x = ${fmt(x)} back in; both sides are equal.');
      return AwetSolution('Algebra', 'Linear equation', steps, 'x = ${fmt(x)}');
    }
    if (d == 2) {
      final b = p[1] ?? 0, c = p[0] ?? 0;
      steps.add('Quadratic: a = ${fmt(a)}, b = ${fmt(b)}, c = ${fmt(c)}');
      final disc = b * b - 4 * a * c;
      steps.add('Discriminant Δ = b² − 4ac = (${fmt(b)})² − 4(${fmt(a)})(${fmt(c)}) = ${fmt(disc)}');
      if (disc < -1e-12) {
        steps.add('Δ < 0, so there is no real root.');
        final re = -b / (2 * a), im = math.sqrt(-disc) / (2 * a).abs();
        return AwetSolution('Algebra', 'Quadratic equation', steps, 'No real roots (x = ${fmt(re)} ± ${fmt(im)}i)');
      }
      steps.add('Formula: x = (−b ± √Δ) ÷ 2a = (${fmt(-b)} ± √${fmt(disc)}) ÷ ${fmt(2 * a)}');
      if (disc.abs() < 1e-12) {
        steps.add('Δ = 0, so there is one repeated root.');
        return AwetSolution('Algebra', 'Quadratic equation', steps, 'x = ${fmt(-b / (2 * a))} (repeated)');
      }
      final s = math.sqrt(disc);
      final x1 = (-b + s) / (2 * a), x2 = (-b - s) / (2 * a);
      final lo = math.min(x1, x2), hi = math.max(x1, x2);
      if (a == 1 && lo == lo.roundToDouble() && hi == hi.roundToDouble()) {
        steps.add('Factorised: (x ${_signed(-lo)})(x ${_signed(-hi)}) = 0');
      }
      return AwetSolution('Algebra', 'Quadratic equation', steps, 'x = ${fmt(lo)} or x = ${fmt(hi)}');
    }
    if (d == 3) {
      if (!p.values.every((v) => v == v.roundToDouble())) return null;
      final c0 = (p[0] ?? 0).abs().toInt();
      final cands = <double>[0];
      for (var k = 1; k <= math.max(1, c0); k++) {
        if (c0 == 0 || c0 % k == 0) cands.addAll([k.toDouble(), -k.toDouble(), k / a, -k / a]);
      }
      double f(double x) => p.entries.fold(0.0, (s, t) => s + t.value * math.pow(x, t.key));
      final root = cands.where((x) => f(x).abs() < 1e-9).firstOrNull;
      if (root == null) return null;
      steps.add('Try factors of the constant term: f(${fmt(root)}) = 0, so (x ${_signed(-root)}) is a factor.');
      final co = [for (var k = 3; k >= 0; k--) p[k] ?? 0];
      final qd = <double>[co[0]];
      for (var k = 1; k < 3; k++) {
        qd.add(co[k] + qd.last * root);
      }
      final qp = _pClean({2: qd[0], 1: qd[1], 0: qd[2]});
      steps.add('Divide: ${polyText(p)} = (x ${_signed(-root)})(${polyText(qp)})');
      final roots = <String>['x = ${fmt(root)}'];
      final rest = solvePoly(qp);
      if (rest != null) {
        steps.addAll(rest.steps.skip(1).map((s) => '  $s'));
        if (!rest.answer.startsWith('No real')) roots.add(rest.answer);
      }
      return AwetSolution('Algebra', 'Cubic equation', steps, roots.join('; '));
    }
    return null;
  }

  // ── a^x = b ─────────────────────────────────────────────────────────────
  static AwetSolution? _expEquation(String q) {
    final m = RegExp(r'(\d+(?:\.\d+)?)\s*\^\s*\(?x\)?\s*=\s*(\d+(?:\.\d+)?)').firstMatch(q);
    if (m == null) return null;
    final a = double.parse(m.group(1)!), b = double.parse(m.group(2)!);
    final x = math.log(b) / math.log(a);
    return AwetSolution('Exponents & logs', 'Exponential equation', [
      'Take logarithms of both sides: log(${fmt(a)}ˣ) = log ${fmt(b)}',
      'Power rule of logs: x · log ${fmt(a)} = log ${fmt(b)}',
      'x = log ${fmt(b)} ÷ log ${fmt(a)} = ${fmt(math.log(b) / math.ln10)} ÷ ${fmt(math.log(a) / math.ln10)}',
    ], 'x = ${fmt(x)}');
  }

  // ── sin x = k (0° ≤ x < 360°) ───────────────────────────────────────────
  static AwetSolution? _trigEquation(String q) {
    final m = RegExp(r'(sin|cos|tan)\s*\(?x\)?\s*=\s*(-?\d+(?:\.\d+)?(?:\s*/\s*\d+)?|sqrt\(?\d+\)?\s*/\s*\d+)').firstMatch(q);
    if (m == null) return null;
    final f = m.group(1)!;
    final k = parseExpr(m.group(2)!.replaceAll(' ', ''))!.eval(0);
    final steps = <String>[];
    final sols = <double>[];
    if (f == 'tan') {
      final base = math.atan(k) * 180 / math.pi;
      steps.add('Reference angle: x = tan⁻¹(${fmt(k)}) = ${fmt(base)}°');
      steps.add('tan repeats every 180°, so add 180°.');
      final b = base < 0 ? base + 180 : base;
      sols.addAll([b, b + 180]);
    } else {
      if (k.abs() > 1) {
        return AwetSolution('Trigonometry', 'Trig equation', ['$f x is always between −1 and 1, but ${fmt(k)} is outside that range.'], 'No solution');
      }
      if (f == 'sin') {
        final base = math.asin(k) * 180 / math.pi;
        steps.add('Reference angle: x = sin⁻¹(${fmt(k)}) = ${fmt(base)}°');
        steps.add('sin x = sin(180° − x), so the second answer is 180° − x.');
        for (final v in [base, 180 - base]) {
          sols.add((v % 360 + 360) % 360);
        }
      } else {
        final base = math.acos(k) * 180 / math.pi;
        steps.add('Reference angle: x = cos⁻¹(${fmt(k)}) = ${fmt(base)}°');
        steps.add('cos x = cos(360° − x), so the second answer is 360° − x.');
        for (final v in [base, 360 - base]) {
          sols.add((v % 360 + 360) % 360);
        }
      }
    }
    final uniq = sols.map((v) => double.parse(v.toStringAsFixed(6))).toSet().toList()..sort();
    steps.add('Answers between 0° and 360°: ${uniq.map((v) => '${fmt(v)}°').join(', ')}');
    return AwetSolution('Trigonometry', 'Trig equation', steps, uniq.map((v) => 'x = ${fmt(v)}°').join(' or '));
  }

  // ── 2×2 linear system ───────────────────────────────────────────────────
  static List<double> _lin(String eq) {
    final sides = eq.replaceAll(' ', '').split('=');
    double co(String s, String v) {
      var sum = 0.0;
      for (final x in RegExp('([+-]?\\d*\\.?\\d*)$v').allMatches(s)) {
        final g = x.group(1)!;
        sum += g == '' || g == '+' ? 1 : g == '-' ? -1 : double.parse(g);
      }
      return sum;
    }

    double k(String s) {
      final t = s.replaceAll(RegExp(r'[+-]?\d*\.?\d*[xy]'), '');
      return nums(t.replaceAll('+', ' +').replaceAll('-', ' -')).fold(0.0, (a, b) => a + b);
    }

    final l = sides[0], r = sides[1];
    return [co(l, 'x') - co(r, 'x'), co(l, 'y') - co(r, 'y'), k(r) - k(l)];
  }

  static AwetSolution? _system(String q) {
    if (!q.contains('y') || '='.allMatches(q).length != 2) return null;
    final body = _stripLead(q).replaceAll(RegExp(r'\b(and|simultaneously|the system)\b'), ',');
    final eqs = body.split(RegExp(r'[,;\n]')).map((s) => s.trim()).where((s) => s.contains('=')).toList();
    if (eqs.length != 2) return null;
    final e1 = _lin(eqs[0]), e2 = _lin(eqs[1]);
    final a1 = e1[0], b1 = e1[1], c1 = e1[2], a2 = e2[0], b2 = e2[1], c2 = e2[2];
    final det = a1 * b2 - a2 * b1;
    final steps = <String>[
      'Write both as ax + by = c:',
      '  (1) ${fmt(a1)}x ${_signed(b1)}y = ${fmt(c1)}',
      '  (2) ${fmt(a2)}x ${_signed(b2)}y = ${fmt(c2)}',
      'D = a₁b₂ − a₂b₁ = (${fmt(a1)})(${fmt(b2)}) − (${fmt(a2)})(${fmt(b1)}) = ${fmt(det)}',
    ];
    if (det.abs() < 1e-12) {
      steps.add('D = 0: the lines are parallel or the same line.');
      return AwetSolution('Algebra', 'Simultaneous equations', steps, 'No unique solution');
    }
    final dx = c1 * b2 - c2 * b1, dy = a1 * c2 - a2 * c1;
    steps.add('Dx = c₁b₂ − c₂b₁ = ${fmt(dx)},  Dy = a₁c₂ − a₂c₁ = ${fmt(dy)}');
    steps.add("Cramer's rule: x = Dx ÷ D,  y = Dy ÷ D");
    return AwetSolution('Algebra', 'Simultaneous equations', steps, 'x = ${fmt(dx / det)}, y = ${fmt(dy / det)}');
  }

  // ── polynomial calculus ─────────────────────────────────────────────────
  static AwetSolution? _calculus(String q) {
    final diff = RegExp(r"(derivative|differentiate|d/dx|dy/dx|f'\(x\)|gradient function)").hasMatch(q);
    final integ = RegExp(r'(integrate|integral|antiderivative|∫)').hasMatch(q);
    if (!diff && !integ) return null;
    final range = RegExp(r'from\s+(-?\d+(?:\.\d+)?)\s+to\s+(-?\d+(?:\.\d+)?)').firstMatch(q);
    final at = RegExp(r'at\s+x\s*=\s*(-?\d+(?:\.\d+)?)').firstMatch(q);
    var e = q
        .replaceAll(RegExp(r'from\s+-?\d+(?:\.\d+)?\s+to\s+-?\d+(?:\.\d+)?'), ' ')
        .replaceAll(RegExp(r'at\s+x\s*=\s*-?\d+(?:\.\d+)?'), ' ')
        .replaceAll(RegExp(r"(find|the|of|derivative|differentiate|d/dx|dy/dx|f'\(x\)|gradient function|integrate|integral|antiderivative|with respect to x|wrt x|y\s*=|f\(x\)\s*=|:|∫)"), ' ')
        .replaceAll(RegExp(r'\bdx\b'), ' ')
        .trim();
    final p = parseExpr(e)?.poly();
    if (p == null) return null;
    final steps = <String>['f(x) = ${polyText(p)}'];
    double ev(Map<int, double> f, double x) => f.entries.fold(0.0, (s, t) => s + t.value * math.pow(x, t.key));
    if (diff) {
      steps.add('Power rule: d/dx (axⁿ) = n·a·xⁿ⁻¹; a constant gives 0.');
      for (final t in (p.entries.toList()..sort((a, b) => b.key.compareTo(a.key)))) {
        if (t.key == 0) continue;
        steps.add('  d/dx (${polyText({t.key: t.value})}) = ${polyText({t.key - 1: t.value * t.key})}');
      }
      final d = _pClean({for (final t in p.entries) if (t.key > 0) t.key - 1: t.value * t.key});
      steps.add("f'(x) = ${polyText(d)}");
      if (at != null) {
        final x = double.parse(at.group(1)!);
        steps.add("f'(${fmt(x)}) = ${fmt(ev(d, x))}  (gradient of the curve at x = ${fmt(x)})");
        return AwetSolution('Calculus', 'Derivative', steps, "f'(${fmt(x)}) = ${fmt(ev(d, x))}");
      }
      return AwetSolution('Calculus', 'Derivative', steps, "f'(x) = ${polyText(d)}");
    }
    steps.add('Power rule: ∫ axⁿ dx = a·xⁿ⁺¹ ÷ (n + 1) + C');
    final big = _pClean({for (final t in p.entries) t.key + 1: t.value / (t.key + 1)});
    steps.add('F(x) = ${polyText(big)} + C');
    if (range != null) {
      final a = double.parse(range.group(1)!), b = double.parse(range.group(2)!);
      steps.add('Definite integral = F(${fmt(b)}) − F(${fmt(a)}) = ${fmt(ev(big, b))} − ${fmt(ev(big, a))}');
      return AwetSolution('Calculus', 'Definite integral', steps, fmt(ev(big, b) - ev(big, a)));
    }
    return AwetSolution('Calculus', 'Integral', steps, '${polyText(big)} + C');
  }

  // ── statistics ──────────────────────────────────────────────────────────
  static AwetSolution? _stats(String q) {
    final kinds = [for (final k in ['mean', 'average', 'median', 'mode', 'range', 'variance', 'standard deviation']) if (q.contains(k)) k];
    if (kinds.isEmpty || RegExp(r'm/s|km/h|speed|velocity').hasMatch(q)) return null;
    final xs = nums(q);
    if (xs.length < 2) return null;
    final n = xs.length;
    final sorted = [...xs]..sort();
    final sum = xs.fold(0.0, (a, b) => a + b);
    final mean = sum / n;
    final steps = <String>['Data ($n values) in order: ${sorted.map(fmt).join(', ')}'];
    final ans = <String>[];
    if (kinds.contains('mean') || kinds.contains('average')) {
      steps.add('Mean = sum ÷ count = ${fmt(sum)} ÷ $n = ${fmt(mean)}');
      ans.add('mean = ${fmt(mean)}');
    }
    if (kinds.contains('median')) {
      final med = n.isOdd ? sorted[n ~/ 2] : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
      steps.add(n.isOdd
          ? 'Median = middle value (position ${(n + 1) ~/ 2}) = ${fmt(med)}'
          : 'Median = average of the two middle values = (${fmt(sorted[n ~/ 2 - 1])} + ${fmt(sorted[n ~/ 2])}) ÷ 2 = ${fmt(med)}');
      ans.add('median = ${fmt(med)}');
    }
    if (kinds.contains('mode')) {
      final c = <double, int>{};
      for (final x in xs) {
        c[x] = (c[x] ?? 0) + 1;
      }
      final top = c.values.reduce(math.max);
      final modes = c.entries.where((e) => e.value == top).map((e) => e.key).toList()..sort();
      steps.add(top == 1 ? 'Every value appears once: there is no mode.' : 'Mode = most frequent value (appears $top times) = ${modes.map(fmt).join(', ')}');
      ans.add(top == 1 ? 'no mode' : 'mode = ${modes.map(fmt).join(', ')}');
    }
    if (kinds.contains('range')) {
      steps.add('Range = largest − smallest = ${fmt(sorted.last)} − ${fmt(sorted.first)} = ${fmt(sorted.last - sorted.first)}');
      ans.add('range = ${fmt(sorted.last - sorted.first)}');
    }
    if (kinds.contains('variance') || kinds.contains('standard deviation')) {
      final ss = xs.fold(0.0, (a, x) => a + (x - mean) * (x - mean));
      final v = ss / n;
      steps.add('Mean = ${fmt(mean)}; Σ(x − mean)² = ${fmt(ss)}');
      steps.add('Variance σ² = Σ(x − mean)² ÷ n = ${fmt(ss)} ÷ $n = ${fmt(v)}');
      if (kinds.contains('variance')) ans.add('variance = ${fmt(v)}');
      if (kinds.contains('standard deviation')) {
        steps.add('Standard deviation σ = √variance = ${fmt(math.sqrt(v))}');
        ans.add('σ = ${fmt(math.sqrt(v))}');
      }
    }
    return AwetSolution('Statistics', 'Statistics of a data set', steps, ans.join(', '));
  }

  // ── counting & probability ──────────────────────────────────────────────
  static double _fact(int n) {
    var r = 1.0;
    for (var k = 2; k <= n; k++) {
      r *= k;
    }
    return r;
  }

  static AwetSolution? _counting(String q) {
    final m = RegExp(r'\b(\d+)\s*([cp])\s*(\d+)\b').firstMatch(q);
    if (m != null) return _nCr(int.parse(m.group(1)!), int.parse(m.group(3)!), perm: m.group(2) == 'p');
    final fn = RegExp(r'\b(ncr|npr)\s*\(?\s*(\d+)\s*,\s*(\d+)\s*\)?').firstMatch(q);
    if (fn != null) return _nCr(int.parse(fn.group(2)!), int.parse(fn.group(3)!), perm: fn.group(1) == 'npr');
    final ch = RegExp(r'(?:choose|select|pick|form)\s+(?:a\s+(?:team|group|committee)\s+of\s+)?(\d+)\s+(?:[a-z]+\s+)*?from\s+(\d+)').firstMatch(q);
    if (ch != null) {
      final arrange = RegExp(r'arrange|order matters|in order|president|first, second').hasMatch(q);
      return _nCr(int.parse(ch.group(2)!), int.parse(ch.group(1)!), perm: arrange);
    }
    final arr = RegExp(r'(?:arrange|ways to arrange|line up)\s+(\d+)').firstMatch(q);
    if (arr != null) {
      final n = int.parse(arr.group(1)!);
      return AwetSolution('Counting', 'Arrangements', ['$n different objects in a row: $n choices, then ${n - 1}, … down to 1.', 'Number of ways = $n!'], '$n! = ${fmt(_fact(n))}');
    }
    final f = RegExp(r'\b(\d+)\s*!').firstMatch(q) ?? RegExp(r'factorial\s+(?:of\s+)?(\d+)').firstMatch(q);
    if (f != null) {
      final n = int.parse(f.group(1)!);
      if (n > 170) return null;
      final chain = n <= 8 ? [for (var k = n; k >= 1; k--) k].join(' × ') : '$n × ${n - 1} × … × 1';
      return AwetSolution('Counting', 'Factorial', ['$n! = $chain'], '$n! = ${fmt(_fact(n))}');
    }
    return _probability(q);
  }

  static AwetSolution? _nCr(int n, int r, {required bool perm}) {
    if (r > n || n > 170) return null;
    if (perm) {
      final v = _fact(n) / _fact(n - r);
      return AwetSolution('Counting', 'Permutation (order matters)', ['ⁿPᵣ = n! ÷ (n − r)!', '${n}P$r = $n! ÷ ${n - r}! = ${fmt(_fact(n))} ÷ ${fmt(_fact(n - r))}'], '${n}P$r = ${fmt(v)}');
    }
    final v = (_fact(n) / (_fact(r) * _fact(n - r))).roundToDouble();
    return AwetSolution('Counting', 'Combination (order does not matter)', ['ⁿCᵣ = n! ÷ (r!(n − r)!)', '${n}C$r = $n! ÷ ($r! × ${n - r}!) = ${fmt(_fact(n))} ÷ (${fmt(_fact(r))} × ${fmt(_fact(n - r))})'], '${n}C$r = ${fmt(v)}');
  }

  static int _gcd(int a, int b) => b == 0 ? a.abs() : _gcd(b, a % b);

  static AwetSolution? _probability(String q) {
    if (!q.contains('probab')) return null;
    if (RegExp(r'\b(die|dice)\b').hasMatch(q)) {
      if (q.contains('even') || q.contains('odd')) {
        return AwetSolution('Probability', 'One die', ['A die has 6 equally likely outcomes: 1, 2, 3, 4, 5, 6', 'Favourable: ${q.contains('even') ? '2, 4, 6' : '1, 3, 5'} → 3 outcomes', 'P = favourable ÷ total = 3 ÷ 6'], 'P = 1/2 = 0.5');
      }
      final g = RegExp(r'(?:a|an|getting|rolling|of)\s+([1-6])\b').firstMatch(q);
      if (g != null) {
        return AwetSolution('Probability', 'One die', ['A die has 6 equally likely outcomes.', 'Favourable: 1 outcome (a ${g.group(1)})', 'P = 1 ÷ 6'], 'P = 1/6 ≈ ${fmt(1 / 6)}');
      }
    }
    if (q.contains('coin')) {
      final n = RegExp(r'(\d+)\s+coins?').firstMatch(q);
      final k = n == null ? 1 : int.parse(n.group(1)!);
      final total = math.pow(2, k).toInt();
      return AwetSolution('Probability', 'Coins', ['Each coin has 2 equally likely outcomes.', 'Outcomes for $k coin(s): 2^$k = $total', 'Only 1 outcome is the one asked for.'], 'P = 1/$total = ${fmt(1 / total)}');
    }
    final parts = RegExp(r'(\d+)\s+([a-z]+)').allMatches(q).map((m) => (int.parse(m.group(1)!), m.group(2)!)).toList();
    final colours = parts.where((p) => !RegExp(r'^(balls?|marbles?|coins?|cards?|students?|times?|pens?)$').hasMatch(p.$2)).toList();
    if (colours.length >= 2) {
      final total = colours.fold(0, (a, p) => a + p.$1);
      final tail = q.split('probab').last;
      final want = colours.where((p) => tail.contains(p.$2)).firstOrNull ?? colours.first;
      final g = _gcd(want.$1, total);
      return AwetSolution('Probability', 'Equally likely outcomes', [
        'Total = ${colours.map((p) => '${p.$1} ${p.$2}').join(' + ')} = $total',
        'Favourable (${want.$2}) = ${want.$1}',
        'P(${want.$2}) = favourable ÷ total = ${want.$1}/$total',
      ], 'P = ${want.$1 ~/ g}/${total ~/ g} ≈ ${fmt(want.$1 / total)}');
    }
    return null;
  }

  // ── matrices ────────────────────────────────────────────────────────────
  static List<List<double>>? _readMatrix(String s) {
    final m = RegExp(r'\[\s*\[(.+?)\]\s*\]').firstMatch(s);
    if (m == null) return null;
    final rows = m.group(1)!.split(RegExp(r'\]\s*,?\s*\[')).map(nums).toList();
    if (rows.isEmpty || rows.any((r) => r.length != rows.length)) return null;
    return rows;
  }

  static double _det(List<List<double>> a) {
    if (a.length == 1) return a[0][0];
    if (a.length == 2) return a[0][0] * a[1][1] - a[0][1] * a[1][0];
    var d = 0.0;
    for (var j = 0; j < a.length; j++) {
      final minor = [for (var i = 1; i < a.length; i++) [for (var k = 0; k < a.length; k++) if (k != j) a[i][k]]];
      d += (j.isEven ? 1 : -1) * a[0][j] * _det(minor);
    }
    return d;
  }

  static String _mText(List<List<double>> a) => '[${a.map((r) => '[${r.map(fmt).join(', ')}]').join(', ')}]';

  static AwetSolution? _matrix(String q) {
    final a = _readMatrix(q);
    if (a == null || a.length < 2 || a.length > 3) return null;
    final n = a.length;
    final d = _det(a);
    final steps = <String>['A = ${_mText(a)}'];
    if (n == 2) {
      steps.add('det A = ad − bc = (${fmt(a[0][0])})(${fmt(a[1][1])}) − (${fmt(a[0][1])})(${fmt(a[1][0])}) = ${fmt(d)}');
    } else {
      steps.add('Expand along row 1: det A = a(ei − fh) − b(di − fg) + c(dh − eg)');
      steps.add('= ${fmt(a[0][0])}(${fmt(a[1][1] * a[2][2] - a[1][2] * a[2][1])}) − ${fmt(a[0][1])}(${fmt(a[1][0] * a[2][2] - a[1][2] * a[2][0])}) + ${fmt(a[0][2])}(${fmt(a[1][0] * a[2][1] - a[1][1] * a[2][0])}) = ${fmt(d)}');
    }
    if (q.contains('inverse')) {
      if (d.abs() < 1e-12) {
        steps.add('det A = 0, so A is singular.');
        return AwetSolution('Matrices', 'Inverse', steps, 'A has no inverse');
      }
      if (n == 3) {
        final inv = List.generate(3, (i) => List.generate(3, (j) {
              final minor = [for (var r = 0; r < 3; r++) if (r != j) [for (var c = 0; c < 3; c++) if (c != i) a[r][c]]];
              return ((i + j).isEven ? 1 : -1) * _det(minor) / d;
            }));
        steps.add('A⁻¹ = (1 ÷ det A) × adj A (transpose of the cofactor matrix)');
        return AwetSolution('Matrices', 'Inverse', steps, 'A⁻¹ = ${_mText(inv)}');
      }
      steps.add('For [[a, b], [c, d]]: A⁻¹ = (1 ÷ det A) [[d, −b], [−c, a]]');
      final inv = [
        [a[1][1] / d, -a[0][1] / d],
        [-a[1][0] / d, a[0][0] / d],
      ];
      return AwetSolution('Matrices', 'Inverse', steps, 'A⁻¹ = ${_mText(inv)}');
    }
    if (q.contains('transpose')) {
      final t = List.generate(n, (i) => List.generate(n, (j) => a[j][i]));
      return AwetSolution('Matrices', 'Transpose', ['Swap rows and columns: row i becomes column i.'], 'Aᵀ = ${_mText(t)}');
    }
    return AwetSolution('Matrices', 'Determinant', steps, 'det A = ${fmt(d)}');
  }

  // ── vectors ─────────────────────────────────────────────────────────────
  static List<List<double>> _vecs(String q) => [
        for (final m in RegExp(r'[(<]\s*(-?\d+(?:\.\d+)?(?:\s*,\s*-?\d+(?:\.\d+)?){1,2})\s*[)>]').allMatches(q)) nums(m.group(1)!),
      ];

  static AwetSolution? _vector(String q) {
    if (!RegExp(r'vector|dot|cross|magnitude|modulus|unit vector|angle between|length of').hasMatch(q)) return null;
    final v = _vecs(q);
    if (v.isEmpty) return null;
    double mag(List<double> a) => math.sqrt(a.fold(0.0, (s, x) => s + x * x));
    String vt(List<double> a) => '(${a.map(fmt).join(', ')})';
    if (v.length == 1) {
      final a = v.first, m = mag(a);
      final steps = ['|a| = √(${a.map((x) => '${fmt(x)}²').join(' + ')}) = √${fmt(m * m)} = ${fmt(m)}'];
      if (q.contains('unit')) {
        steps.add('Unit vector = a ÷ |a|');
        return AwetSolution('Vectors', 'Unit vector', steps, vt([for (final x in a) x / m]));
      }
      return AwetSolution('Vectors', 'Magnitude', steps, '|a| = ${fmt(m)}');
    }
    final a = v[0], b = v[1];
    if (a.length != b.length) return null;
    final dot = [for (var i = 0; i < a.length; i++) a[i] * b[i]].fold(0.0, (s, x) => s + x);
    if (q.contains('cross')) {
      if (a.length != 3) return null;
      final c = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
      return AwetSolution('Vectors', 'Cross product', [
        'a × b = (a₂b₃ − a₃b₂, a₃b₁ − a₁b₃, a₁b₂ − a₂b₁)',
        '= (${fmt(a[1])}·${fmt(b[2])} − ${fmt(a[2])}·${fmt(b[1])}, ${fmt(a[2])}·${fmt(b[0])} − ${fmt(a[0])}·${fmt(b[2])}, ${fmt(a[0])}·${fmt(b[1])} − ${fmt(a[1])}·${fmt(b[0])})',
      ], 'a × b = ${vt(c)}');
    }
    if (q.contains('add') || q.contains('sum') || q.contains('resultant')) {
      return AwetSolution('Vectors', 'Vector sum', ['Add matching components.'], 'a + b = ${vt([for (var i = 0; i < a.length; i++) a[i] + b[i]])}');
    }
    final steps = ['a · b = ${[for (var i = 0; i < a.length; i++) '(${fmt(a[i])})(${fmt(b[i])})'].join(' + ')} = ${fmt(dot)}'];
    if (q.contains('angle')) {
      final c = dot / (mag(a) * mag(b));
      final ang = math.acos(c.clamp(-1.0, 1.0)) * 180 / math.pi;
      steps.add('|a| = ${fmt(mag(a))}, |b| = ${fmt(mag(b))}');
      steps.add('cos θ = a·b ÷ (|a||b|) = ${fmt(dot)} ÷ ${fmt(mag(a) * mag(b))} = ${fmt(c)}');
      return AwetSolution('Vectors', 'Angle between vectors', steps, 'θ = ${fmt(ang)}°');
    }
    if (dot.abs() < 1e-12) steps.add('The dot product is 0, so the vectors are perpendicular.');
    return AwetSolution('Vectors', 'Dot product', steps, 'a · b = ${fmt(dot)}');
  }

  // ── Pythagoras ──────────────────────────────────────────────────────────
  static AwetSolution? _pythagoras(String q) {
    if (!RegExp(r'hypotenuse|right[- ]angled? triangle|pythagoras').hasMatch(q)) return null;
    final xs = nums(q.replaceAll(RegExp(r'\b90\b'), ''));
    if (xs.length < 2) return null;
    final hypGiven = RegExp(r'hypotenuse\s*(is|of|=)?\s*\d').hasMatch(q) && !RegExp(r'find (the )?(length of the )?hypotenuse').hasMatch(q);
    if (hypGiven) {
      final c = xs.reduce(math.max), a = xs.firstWhere((x) => x != c, orElse: () => xs.first);
      final b2 = c * c - a * a;
      return AwetSolution('Geometry', 'Pythagoras (missing side)', ['c² = a² + b², so b² = c² − a²', 'b² = ${fmt(c)}² − ${fmt(a)}² = ${fmt(c * c)} − ${fmt(a * a)} = ${fmt(b2)}', 'b = √${fmt(b2)}'], 'b = ${fmt(math.sqrt(b2))}');
    }
    final a = xs[0], b = xs[1];
    return AwetSolution('Geometry', 'Pythagoras (hypotenuse)', ['c² = a² + b²', 'c² = ${fmt(a)}² + ${fmt(b)}² = ${fmt(a * a)} + ${fmt(b * b)} = ${fmt(a * a + b * b)}', 'c = √${fmt(a * a + b * b)}'], 'c = ${fmt(math.sqrt(a * a + b * b))}');
  }

  // ── sequences ───────────────────────────────────────────────────────────
  static AwetSolution? _sequence(String q) {
    final arith = q.contains('arithmetic'), geo = q.contains('geometric');
    if (!arith && !geo) return null;
    double? val(String name) {
      final m = RegExp('\\b$name\\s*=\\s*(-?\\d+(?:\\.\\d+)?)').firstMatch(q);
      return m == null ? null : double.parse(m.group(1)!);
    }

    double? first = val('a1') ?? val('a'), diff = val('d'), ratio = val('r');
    final steps = <String>[];
    final listed = RegExp(r'(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)').firstMatch(q);
    if (listed != null) {
      final t = [for (var k = 1; k <= 3; k++) double.parse(listed.group(k)!)];
      first ??= t[0];
      if (arith) {
        diff ??= t[1] - t[0];
        steps.add('Common difference d = ${fmt(t[1])} − ${fmt(t[0])} = ${fmt(diff)}');
      } else {
        ratio ??= t[1] / t[0];
        steps.add('Common ratio r = ${fmt(t[1])} ÷ ${fmt(t[0])} = ${fmt(ratio)}');
      }
    }
    var nn = val('n');
    final nm = RegExp(r'(\d+)(?:st|nd|rd|th) term').firstMatch(q) ?? RegExp(r'first (\d+) terms').firstMatch(q);
    nn ??= nm == null ? null : double.parse(nm.group(1)!);
    if (first == null || nn == null || (arith && diff == null) || (geo && ratio == null)) return null;
    final wantSum = RegExp(r'\bsum\b|first \d+ terms').hasMatch(q);
    if (arith) {
      if (wantSum) {
        final s = nn / 2 * (2 * first + (nn - 1) * diff!);
        steps.add('Sₙ = n/2 × (2a + (n − 1)d) = ${fmt(nn)}/2 × (2·${fmt(first)} + ${fmt(nn - 1)}·${fmt(diff)})');
        return AwetSolution('Sequences', 'Arithmetic series', steps, 'S${fmt(nn)} = ${fmt(s)}');
      }
      steps.add('aₙ = a + (n − 1)d = ${fmt(first)} + (${fmt(nn)} − 1)(${fmt(diff!)})');
      return AwetSolution('Sequences', 'Arithmetic sequence', steps, 'a${fmt(nn)} = ${fmt(first + (nn - 1) * diff)}');
    }
    final r = ratio!;
    if (wantSum) {
      final s = r == 1 ? first * nn : first * (math.pow(r, nn) - 1) / (r - 1);
      steps.add('Sₙ = a(rⁿ − 1) ÷ (r − 1) = ${fmt(first)}(${fmt(r)}^${fmt(nn)} − 1) ÷ (${fmt(r)} − 1)');
      return AwetSolution('Sequences', 'Geometric series', steps, 'S${fmt(nn)} = ${fmt(s.toDouble())}');
    }
    steps.add('aₙ = a·rⁿ⁻¹ = ${fmt(first)} × ${fmt(r)}^${fmt(nn - 1)}');
    return AwetSolution('Sequences', 'Geometric sequence', steps, 'a${fmt(nn)} = ${fmt((first * math.pow(r, nn - 1)).toDouble())}');
  }
}

/// A physics formula that can be solved for any one of its variables.
class _Law {
  const _Law(this.name, this.text, this.vars, this.solveFor);
  final String name, text;
  final List<String> vars;
  final double? Function(String target, Map<String, double> k) solveFor;
}

abstract final class AwetPhysics {
  static const g = 9.8;

  static const names = <String, String>{
    'u': 'initial velocity u', 'v': 'final velocity v', 'a': 'acceleration a', 't': 'time t', 's': 'displacement s',
    'vavg': 'average speed', 'm': 'mass m', 'F': 'force F', 'Wt': 'weight W', 'p': 'momentum p', 'KE': 'kinetic energy',
    'PE': 'potential energy', 'h': 'height h', 'W': 'work done W', 'P': 'power P', 'V': 'voltage V', 'I': 'current I',
    'R': 'resistance R', 'q': 'charge Q', 'f': 'frequency f', 'lam': 'wavelength λ', 'T': 'period T', 'wv': 'wave speed v',
    'Q': 'heat energy Q', 'c': 'specific heat capacity c', 'dT': 'temperature change ΔT', 'rho': 'density ρ', 'vol': 'volume V',
    'pr': 'pressure P', 'A': 'area A', 'd': 'distance d',
  };

  static const units = <String, String>{
    'u': 'm/s', 'v': 'm/s', 'a': 'm/s²', 't': 's', 's': 'm', 'vavg': 'm/s', 'm': 'kg', 'F': 'N', 'Wt': 'N', 'p': 'kg·m/s',
    'KE': 'J', 'PE': 'J', 'h': 'm', 'W': 'J', 'P': 'W', 'V': 'V', 'I': 'A', 'R': 'Ω', 'q': 'C', 'f': 'Hz', 'lam': 'm', 'T': 's',
    'wv': 'm/s', 'Q': 'J', 'c': 'J/kg°C', 'dT': '°C', 'rho': 'kg/m³', 'vol': 'm³', 'pr': 'Pa', 'A': 'm²', 'd': 'm',
  };

  static double? _sqrtPos(double x) => x < -1e-9 ? null : math.sqrt(math.max(0, x));

  static final laws = <_Law>[
    _Law('First equation of motion', 'v = u + at', ['v', 'u', 'a', 't'], (x, k) => switch (x) {
          'v' => k['u']! + k['a']! * k['t']!,
          'u' => k['v']! - k['a']! * k['t']!,
          'a' => (k['v']! - k['u']!) / k['t']!,
          _ => (k['v']! - k['u']!) / k['a']!,
        }),
    _Law('Second equation of motion', 's = ut + ½at²', ['s', 'u', 't', 'a'], (x, k) {
      switch (x) {
        case 's':
          return k['u']! * k['t']! + .5 * k['a']! * k['t']! * k['t']!;
        case 'u':
          return (k['s']! - .5 * k['a']! * k['t']! * k['t']!) / k['t']!;
        case 'a':
          return 2 * (k['s']! - k['u']! * k['t']!) / (k['t']! * k['t']!);
        default:
          final a = k['a']!, u = k['u']!, s = k['s']!;
          if (a.abs() < 1e-12) return s / u;
          final r = _sqrtPos(u * u + 2 * a * s);
          if (r == null) return null;
          final ok = [(-u + r) / a, (-u - r) / a].where((t) => t > 1e-9).toList()..sort();
          return ok.isEmpty ? null : ok.first;
      }
    }),
    _Law('Third equation of motion', 'v² = u² + 2as', ['v', 'u', 'a', 's'], (x, k) => switch (x) {
          'v' => _sqrtPos(k['u']! * k['u']! + 2 * k['a']! * k['s']!),
          'u' => _sqrtPos(k['v']! * k['v']! - 2 * k['a']! * k['s']!),
          'a' => (k['v']! * k['v']! - k['u']! * k['u']!) / (2 * k['s']!),
          _ => (k['v']! * k['v']! - k['u']! * k['u']!) / (2 * k['a']!),
        }),
    _Law('Average-velocity equation', 's = ½(u + v)t', ['s', 'u', 'v', 't'], (x, k) => switch (x) {
          's' => .5 * (k['u']! + k['v']!) * k['t']!,
          't' => 2 * k['s']! / (k['u']! + k['v']!),
          'u' => 2 * k['s']! / k['t']! - k['v']!,
          _ => 2 * k['s']! / k['t']! - k['u']!,
        }),
    _Law('Speed', 'speed = distance ÷ time', ['vavg', 'd', 't'], (x, k) => switch (x) { 'vavg' => k['d']! / k['t']!, 'd' => k['vavg']! * k['t']!, _ => k['d']! / k['vavg']! }),
    _Law("Newton's second law", 'F = ma', ['F', 'm', 'a'], (x, k) => switch (x) { 'F' => k['m']! * k['a']!, 'm' => k['F']! / k['a']!, _ => k['F']! / k['m']! }),
    _Law('Weight', 'W = mg  (g = 9.8 m/s²)', ['Wt', 'm'], (x, k) => x == 'Wt' ? k['m']! * g : k['Wt']! / g),
    _Law('Momentum', 'p = mv', ['p', 'm', 'v'], (x, k) => switch (x) { 'p' => k['m']! * k['v']!, 'm' => k['p']! / k['v']!, _ => k['p']! / k['m']! }),
    _Law('Kinetic energy', 'KE = ½mv²', ['KE', 'm', 'v'], (x, k) => switch (x) { 'KE' => .5 * k['m']! * k['v']! * k['v']!, 'm' => 2 * k['KE']! / (k['v']! * k['v']!), _ => _sqrtPos(2 * k['KE']! / k['m']!) }),
    _Law('Potential energy', 'PE = mgh  (g = 9.8 m/s²)', ['PE', 'm', 'h'], (x, k) => switch (x) { 'PE' => k['m']! * g * k['h']!, 'm' => k['PE']! / (g * k['h']!), _ => k['PE']! / (k['m']! * g) }),
    _Law('Work', 'W = Fd', ['W', 'F', 'd'], (x, k) => switch (x) { 'W' => k['F']! * k['d']!, 'F' => k['W']! / k['d']!, _ => k['W']! / k['F']! }),
    _Law('Power', 'P = W ÷ t', ['P', 'W', 't'], (x, k) => switch (x) { 'P' => k['W']! / k['t']!, 'W' => k['P']! * k['t']!, _ => k['W']! / k['P']! }),
    _Law("Ohm's law", 'V = IR', ['V', 'I', 'R'], (x, k) => switch (x) { 'V' => k['I']! * k['R']!, 'I' => k['V']! / k['R']!, _ => k['V']! / k['I']! }),
    _Law('Electric power', 'P = VI', ['P', 'V', 'I'], (x, k) => switch (x) { 'P' => k['V']! * k['I']!, 'V' => k['P']! / k['I']!, _ => k['P']! / k['V']! }),
    _Law('Charge', 'Q = It', ['q', 'I', 't'], (x, k) => switch (x) { 'q' => k['I']! * k['t']!, 'I' => k['q']! / k['t']!, _ => k['q']! / k['I']! }),
    _Law('Wave equation', 'v = fλ', ['wv', 'f', 'lam'], (x, k) => switch (x) { 'wv' => k['f']! * k['lam']!, 'f' => k['wv']! / k['lam']!, _ => k['wv']! / k['f']! }),
    _Law('Period', 'T = 1 ÷ f', ['T', 'f'], (x, k) => x == 'T' ? 1 / k['f']! : 1 / k['T']!),
    _Law('Heat', 'Q = mcΔT', ['Q', 'm', 'c', 'dT'], (x, k) => switch (x) {
          'Q' => k['m']! * k['c']! * k['dT']!,
          'm' => k['Q']! / (k['c']! * k['dT']!),
          'c' => k['Q']! / (k['m']! * k['dT']!),
          _ => k['Q']! / (k['m']! * k['c']!),
        }),
    _Law('Density', 'ρ = m ÷ V', ['rho', 'm', 'vol'], (x, k) => switch (x) { 'rho' => k['m']! / k['vol']!, 'm' => k['rho']! * k['vol']!, _ => k['m']! / k['rho']! }),
    _Law('Pressure', 'P = F ÷ A', ['pr', 'F', 'A'], (x, k) => switch (x) { 'pr' => k['F']! / k['A']!, 'F' => k['pr']! * k['A']!, _ => k['F']! / k['pr']! }),
  ];

  static const _n = r'(-?\d+(?:\.\d+)?(?:\s*[x*]\s*10\s*\^\s*-?\d+)?)';

  static double _num(String s) {
    final m = RegExp(r'(-?\d+(?:\.\d+)?)\s*[x*]\s*10\s*\^\s*(-?\d+)').firstMatch(s);
    if (m != null) return double.parse(m.group(1)!) * math.pow(10, int.parse(m.group(2)!));
    return double.parse(s.trim());
  }

  static final _unitRe = RegExp(_n +
      r'\s*(m/s\s*\^\s*2|m/s2|ms-2|m/s|ms-1|km/h|kmh|j/kg\s*(?:°c|c|k)|j/\(kg\s*(?:°c|c|k)\)|kg/m\s*\^?\s*3|g/cm\s*\^?\s*3|kg|kj|mj|j|kw|mw|w|kv|v|ma|a|kΩ|kω|kohm|Ω|ω|ohms?|khz|hz|cm\s*\^\s*2|m\s*\^\s*2|m2|cm\s*\^\s*3|m\s*\^\s*3|m3|cm|mm|km|kpa|pa|kn|n|ms|minutes?|mins?|hours?|hrs?|seconds?|secs?|s|°c|c|k|g|m|h)(?![a-z0-9])');

  /// Last clause before [at] (the words that describe the number found there).
  static String _clause(String q, int at) {
    final b = q.substring(math.max(0, at - 50), at);
    final parts = b.split(RegExp(r'[.;]|,\s|\band\b'));
    return parts.last;
  }

  /// Reads the known quantities from the question (units + key words, or "u = 0, a = 2" style).
  static Map<String, double> knowns(String q) {
    final k = <String, double>{};
    void put(String key, double val) => k.putIfAbsent(key, () => val);
    for (final mm in RegExp('\\b(u|v|a|t|s|m|r|i|h|d|f)\\s*=\\s*$_n').allMatches(q)) {
      final key = const {'r': 'R', 'i': 'I', 'f': 'F'}[mm.group(1)] ?? mm.group(1)!;
      put(key, _num(mm.group(2)!));
      if (key == 's') put('d', _num(mm.group(2)!));
      if (key == 'd') put('s', _num(mm.group(2)!));
    }
    final temps = <double>[];
    for (final mm in _unitRe.allMatches(q)) {
      final v = _num(mm.group(1)!);
      final u = mm.group(2)!.replaceAll(' ', '');
      final c = _clause(q, mm.start);
      final wide = q.substring(math.max(0, mm.start - 50), mm.start);
      if (u == 'm/s^2' || u == 'm/s2' || u == 'ms-2') {
        put('a', RegExp(r'decelerat|retard|slows').hasMatch(wide) ? -v.abs() : v);
      } else if (u == 'm/s' || u == 'ms-1' || u == 'km/h' || u == 'kmh') {
        final val = u.startsWith('km') ? v / 3.6 : v;
        if (RegExp(r'frequen|wavelength').hasMatch(q) && !RegExp(r'accelerat').hasMatch(q)) {
          put('wv', val);
        } else if (RegExp(r'initial|from|starts?|start with|moving at|travell?ing at|was|leaves|thrown|launched|projected').hasMatch(c) &&
            !RegExp(r'\bto\s*$').hasMatch(c)) {
          put('u', val);
        } else if (RegExp(r'final|to|reach|reaches|increases to|becomes|until|after').hasMatch(c)) {
          put('v', val);
        } else if (RegExp(r'average speed|speed of|constant speed|at a speed').hasMatch(wide)) {
          put('vavg', val);
          put('v', val);
        } else {
          put(k.containsKey('u') ? 'v' : 'u', val);
        }
      } else if (u.startsWith('j/kg') || u.startsWith('j/(kg')) {
        put('c', v);
      } else if (u.startsWith('kg/m') || u.startsWith('g/cm')) {
        put('rho', u.startsWith('g/cm') ? v * 1000 : v);
      } else if (u == 'kg' || u == 'g') {
        put('m', u == 'g' ? v / 1000 : v);
      } else if (u == 'kj' || u == 'j' || u == 'mj') {
        final val = u == 'kj' ? v * 1000 : u == 'mj' ? v * 1e6 : v;
        if (wide.contains('kinetic')) {
          put('KE', val);
        } else if (wide.contains('potential')) {
          put('PE', val);
        } else if (RegExp(r'heat|absorb|supplied').hasMatch(wide) || q.contains('specific heat') || q.contains('temperature')) {
          put('Q', val);
        } else {
          put('W', val);
        }
      } else if (u == 'kw' || u == 'w' || u == 'mw') {
        put('P', u == 'kw' ? v * 1000 : u == 'mw' ? v * 1e6 : v);
      } else if (u == 'kv' || u == 'v') {
        put('V', u == 'kv' ? v * 1000 : v);
      } else if (u == 'ma' || u == 'a') {
        put('I', u == 'ma' ? v / 1000 : v);
      } else if (u == 'kΩ' || u == 'kω' || u == 'kohm' || u == 'Ω' || u == 'ω' || u.startsWith('ohm')) {
        put('R', u.startsWith('k') ? v * 1000 : v);
      } else if (u == 'khz' || u == 'hz') {
        put('f', u == 'khz' ? v * 1000 : v);
      } else if (u.startsWith('cm^2') || u.startsWith('m^2') || u == 'm2') {
        put('A', u.startsWith('cm') ? v / 1e4 : v);
      } else if (u.startsWith('cm^3') || u.startsWith('m^3') || u == 'm3') {
        put('vol', u.startsWith('cm') ? v / 1e6 : v);
      } else if (u == 'kpa' || u == 'pa') {
        put('pr', u == 'kpa' ? v * 1000 : v);
      } else if (u == 'kn' || u == 'n') {
        put(RegExp(r'weigh').hasMatch(c) ? 'Wt' : 'F', u == 'kn' ? v * 1000 : v);
      } else if (u == 'c' && RegExp(r'charge|coulomb').hasMatch(c)) {
        put('q', v);
      } else if (u == '°c' || u == 'c' || (u == 'k' && q.contains('temperat'))) {
        if (RegExp(r'\bby\s*$|change of\s*$|rise of\s*$|increase of\s*$|δt\s*=\s*$').hasMatch(c)) {
          put('dT', v);
        } else {
          temps.add(v);
        }
      } else if (u == 'cm' || u == 'mm' || u == 'km' || u == 'm') {
        final val = u == 'cm' ? v / 100 : u == 'mm' ? v / 1000 : u == 'km' ? v * 1000 : v;
        if (c.contains('wavelength')) {
          put('lam', val);
        } else if (RegExp(r'height|high|tall|raised|lifted|above|drop|fall|cliff|tower').hasMatch(c)) {
          put('h', val);
          put('d', val);
          put('s', val);
        } else {
          put('s', val);
          put('d', val);
        }
      } else if (u == 'ms') {
        put('t', v / 1000);
      } else if (u.startsWith('min')) {
        put('t', v * 60);
      } else if (u.startsWith('hour') || u.startsWith('hr') || u == 'h') {
        put('t', v * 3600);
      } else if (u.startsWith('s')) {
        put(c.contains('period') ? 'T' : 't', v);
      }
    }
    if (temps.length >= 2) put('dT', (temps[1] - temps[0]).abs());
    if (RegExp(r'(starts?|starting|released|dropped|begins?) (from )?rest|from rest|\bdropped\b|released from').hasMatch(q)) put('u', 0);
    if (RegExp(r'comes to (a )?(rest|stop)|stops|brought to rest|to rest').hasMatch(q)) put('v', 0);
    if (RegExp(r'free(ly)? fall|dropped|falls? from|released from').hasMatch(q)) put('a', g);
    // moving at a steady speed (no acceleration given): that speed is v as well
    if (!k.containsKey('a') && k.containsKey('u') && !k.containsKey('v')) put('v', k['u']!);
    return k;
  }

  /// What the question asks for.
  static String? target(String q) {
    final ask = RegExp(r"(find|calculate|determine|what is|what's|how (much|long|far|fast|high)|compute|work out)(.*)$").firstMatch(q)?.group(0);
    final sym = RegExp(r'\b(u|v|a|t|s)\s*=\s*\?').firstMatch(q) ?? RegExp(r'(?:find|calculate|determine)\s+(u|v|a|t|s)\s*[.?]?$').firstMatch(q);
    if (sym != null) return sym.group(1);
    if (ask == null) return null;
    final table = <(RegExp, String)>[
      (RegExp(r'initial (velocity|speed)'), 'u'),
      (RegExp(r'average speed'), 'vavg'),
      (RegExp(r'kinetic'), 'KE'),
      (RegExp(r'potential energy|gravitational energy'), 'PE'),
      (RegExp(r'momentum'), 'p'),
      (RegExp(r'specific heat'), 'c'),
      (RegExp(r'temperature (change|rise)|change in temperature|rise in temperature'), 'dT'),
      (RegExp(r'heat|energy (needed|required|supplied)'), 'Q'),
      (RegExp(r'wavelength'), 'lam'),
      (RegExp(r'frequency'), 'f'),
      (RegExp(r'period'), 'T'),
      (RegExp(r'wave ?speed|speed of the wave|speed of (the )?(sound|wave)'), 'wv'),
      (RegExp(r'resistance'), 'R'),
      (RegExp(r'current'), 'I'),
      (RegExp(r'voltage|potential difference|p\.d\.|emf'), 'V'),
      (RegExp(r'charge'), 'q'),
      (RegExp(r'power'), 'P'),
      (RegExp(r'work'), 'W'),
      (RegExp(r'weight'), 'Wt'),
      (RegExp(r'density'), 'rho'),
      (RegExp(r'pressure'), 'pr'),
      (RegExp(r'accelerat|decelerat'), 'a'),
      (RegExp(r'force'), 'F'),
      (RegExp(r'\bmass'), 'm'),
      (RegExp(r'height|how high'), 'h'),
      (RegExp(r'distance|displacement|how far'), 's'),
      (RegExp(r'\btime\b|how long'), 't'),
      (RegExp(r'final (velocity|speed)|velocity|speed|how fast'), 'v'),
    ];
    // the quantity named FIRST after "find / calculate …" is the one asked for
    String? best;
    var bestAt = 1 << 30;
    for (final (re, key) in table) {
      final m = re.firstMatch(ask);
      if (m != null && m.start < bestAt) {
        best = key;
        bestAt = m.start;
      }
    }
    return best;
  }

  static AwetSolution? solve(String q) {
    final want = target(q);
    if (want == null) return null;
    final k = knowns(q);
    if (k.isEmpty) return null;
    var tgt = want;
    if (tgt == 'v' && !k.containsKey('a') && !k.containsKey('u') && k.containsKey('d') && k.containsKey('t')) tgt = 'vavg';
    if (tgt == 's' && k.containsKey('vavg') && !k.containsKey('a')) tgt = 'd';
    if (tgt == 's' && (k.containsKey('F') || k.containsKey('W')) && !k.containsKey('a')) tgt = 'd';
    if (tgt == 'v' && k.containsKey('f') && k.containsKey('lam')) tgt = 'wv';
    if (tgt == 'h' && k.containsKey('u') && k.containsKey('a') && !k.containsKey('m')) tgt = 's';
    final known = Map<String, double>.of(k);
    final shown = k.entries.where((e) => names.containsKey(e.key) && !(e.key == 'd' && k.containsKey('s') && k['s'] == e.value) && !(e.key == 'h' && k.containsKey('s')));
    final steps = <String>[
      'Given: ${shown.map((e) => '${_sym(e.key)} = ${fmt(e.value)} ${units[e.key]}').join(', ')}',
      'Find: ${names[tgt] ?? tgt}',
    ];
    final used = <String>{};
    String? topic;
    for (var round = 0; round < 6 && !known.containsKey(tgt); round++) {
      _Law? pick;
      String? x;
      // 1) a law that gives the target directly; 2) otherwise a law that gives a helper which then unlocks the target
      for (final law in laws) {
        if (used.contains(law.name) || !law.vars.contains(tgt)) continue;
        final missing = law.vars.where((v) => !known.containsKey(v)).toList();
        if (missing.length == 1) {
          pick = law;
          x = tgt;
          break;
        }
      }
      if (pick == null) {
        for (final law in laws) {
          if (used.contains(law.name)) continue;
          final missing = law.vars.where((v) => !known.containsKey(v)).toList();
          if (missing.length != 1) continue;
          final h = missing.single;
          final helps = laws.any((l2) => l2 != law && l2.vars.contains(tgt) && l2.vars.contains(h) && l2.vars.where((v) => v != h && v != tgt).every(known.containsKey));
          if (helps) {
            pick = law;
            x = h;
            break;
          }
        }
      }
      if (pick == null || x == null) break;
      final val = pick.solveFor(x, known);
      if (val == null || val.isNaN || val.isInfinite) {
        used.add(pick.name);
        continue;
      }
      known[x] = val;
      used.add(pick.name);
      topic ??= _topicOf(pick.name);
      final sub = pick.vars.where((v) => v != x).map((v) => '${_sym(v)} = ${fmt(known[v]!)}').join(', ');
      steps.add('${pick.name}: ${pick.text}');
      steps.add('Put in $sub → ${_sym(x)} = ${fmt(val)} ${units[x]}');
    }
    final v = known[tgt];
    if (v == null) return null;
    if (tgt == 'a' && v < 0) steps.add('The minus sign means the body is slowing down (deceleration).');
    return AwetSolution('Physics · ${topic ?? 'Mechanics'}', 'Find the ${names[tgt] ?? tgt}', steps, '${_sym(tgt)} = ${fmt(v)} ${units[tgt]}');
  }

  static String _sym(String k) => const {'vavg': 'speed', 'Wt': 'W', 'lam': 'λ', 'wv': 'v', 'dT': 'ΔT', 'rho': 'ρ', 'vol': 'V', 'pr': 'P', 'q': 'Q'}[k] ?? k;

  static String _topicOf(String law) {
    if (law.contains('motion') || law.contains('Speed')) return 'Kinematics';
    if (law.contains('Newton') || law.contains('Weight') || law.contains('Momentum') || law.contains('Pressure') || law.contains('Density')) return 'Forces & matter';
    if (law.contains('energy') || law.contains('Work') || law == 'Power') return 'Energy & power';
    if (law.contains('Ohm') || law.contains('Electric') || law.contains('Charge')) return 'Electricity';
    if (law.contains('Wave') || law.contains('Period')) return 'Waves';
    if (law.contains('Heat')) return 'Thermal physics';
    return 'Mechanics';
  }
}

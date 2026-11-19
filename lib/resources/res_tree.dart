// Extra resources as folders: Grade → Subject → Chapter, read from the file's tags (grade / subject / unit and the
// `folder` the 4 Encryptor stores) or, for older files, from the folder they were imported from.
// Pure Dart (no Flutter), so it is unit-tested and cheap: one pass over the entries, rebuilt only when they change.
import 'package:four_format/four_format.dart';
import 'res_path.dart';

/// One level of the path: `g:8` grade, `s:science` subject id, `c:Chapter 01 - Cells` chapter folder, `u:3` unit.
List<String> resSegments(FourMeta m, String importDir) {
  final src = m.folder.isNotEmpty ? m.folder : importDir;
  final rp = src.isEmpty ? null : parseResPath(src);
  final grade = m.grade > 0 ? m.grade : (rp?.grade ?? 0);
  final subject = m.subject.isNotEmpty ? m.subject : (rp?.subject ?? '');
  final chapter = rp?.chapter ?? '';
  return [
    if (grade > 0) 'g:$grade',
    if (subject.isNotEmpty) 's:$subject',
    if (chapter.isNotEmpty) 'c:$chapter' else if (m.unit.isNotEmpty) 'u:${m.unit}',
  ];
}

/// Sort order inside a level: grades by number, subjects by name, chapters/units by their number then name.
int compareSegments(String a, String b) {
  final ka = _sortKey(a), kb = _sortKey(b);
  for (var i = 0; i < ka.length; i++) {
    final x = ka[i], y = kb[i];
    final c = x is int && y is int ? x.compareTo(y) : '$x'.toLowerCase().compareTo('$y'.toLowerCase());
    if (c != 0) return c;
  }
  return 0;
}

List<Object> _sortKey(String s) {
  final kind = s.isEmpty ? 'z' : s[0];
  final rank = switch (kind) { 'g' => 0, 's' => 1, 'c' || 'u' => 2, _ => 3 };
  final v = s.length > 2 ? s.substring(2) : '';
  final num = int.tryParse(RegExp(r'\d+').firstMatch(v)?.group(0) ?? '') ?? 1 << 30;
  return [rank, kind == 's' ? 0 : num, v];
}

/// Natural order for file titles ("Lesson 2" before "Lesson 10").
int compareTitles(String a, String b) {
  final re = RegExp(r'\d+|\D+');
  final xa = re.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList(), xb = re.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
  for (var i = 0; i < xa.length && i < xb.length; i++) {
    final na = int.tryParse(xa[i]), nb = int.tryParse(xb[i]);
    final c = na != null && nb != null ? na.compareTo(nb) : xa[i].compareTo(xb[i]);
    if (c != 0) return c;
  }
  return xa.length.compareTo(xb.length);
}

class ResNode<T> {
  ResNode(this.key);
  final String key;
  final files = <T>[];
  final kids = <String, ResNode<T>>{};
  int count = 0;

  List<ResNode<T>> get sortedKids => kids.values.toList()..sort((a, b) => compareSegments(a.key, b.key));

  /// Every file in this folder and below.
  Iterable<T> get all sync* {
    yield* files;
    for (final k in kids.values) {
      yield* k.all;
    }
  }

  ResNode<T>? at(List<String> path) {
    ResNode<T>? n = this;
    for (final p in path) {
      n = n?.kids[p];
      if (n == null) return null;
    }
    return n;
  }

  static ResNode<T> build<T>(Iterable<T> items, List<String> Function(T) segments, {String Function(T)? title}) {
    final root = ResNode<T>('');
    for (final e in items) {
      var n = root..count += 1;
      for (final s in segments(e)) {
        n = n.kids.putIfAbsent(s, () => ResNode<T>(s))..count += 1;
      }
      n.files.add(e);
    }
    if (title != null) {
      void sortAll(ResNode<T> n) {
        n.files.sort((a, b) => compareTitles(title(a), title(b)));
        n.kids.values.forEach(sortAll);
      }

      sortAll(root);
    }
    return root;
  }
}

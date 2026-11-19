import 'package:flutter_test/flutter_test.dart';
import 'package:four_format/four_format.dart';
import 'package:high/resources/res_tree.dart';

FourMeta m({String title = 't', String subject = '', int grade = 0, String unit = '', String folder = ''}) =>
    FourMeta(title: title, subject: subject, grade: grade, unit: unit, type: FourType.pdf, mime: 'application/pdf', folder: folder);

void main() {
  test('segments from encryptor folder, tags, or import folder', () {
    expect(resSegments(m(subject: 'science', grade: 8, unit: '1', folder: 'Winner handouts/Grade 8/Science/Chapter 01 - Living things'), ''), ['g:8', 's:science', 'c:Chapter 01 - Living things']);
    expect(resSegments(m(subject: 'mathematics', grade: 7, unit: '3'), ''), ['g:7', 's:mathematics', 'u:3']);
    expect(resSegments(m(), 'Grade 6/Social Studies/Unit 2 Maps'), ['g:6', 's:social_studies', 'c:Unit 2 Maps']);
    expect(resSegments(m(), ''), <String>[]);
  });

  test('tree groups and sorts naturally', () {
    final items = [
      (m(title: 'Lesson 10', grade: 8, subject: 'science', unit: '2'), ''),
      (m(title: 'Lesson 2', grade: 8, subject: 'science', unit: '2'), ''),
      (m(title: 'x', grade: 6, subject: 'english', unit: '10'), ''),
      (m(title: 'y', grade: 6, subject: 'english', unit: '9'), ''),
      (m(title: 'loose'), ''),
    ];
    final t = ResNode.build(items, (e) => resSegments(e.$1, e.$2), title: (e) => e.$1.title);
    expect(t.count, 5);
    expect(t.files.single.$1.title, 'loose');
    expect(t.sortedKids.map((k) => k.key), ['g:6', 'g:8']);
    expect(t.at(['g:6', 's:english'])!.sortedKids.map((k) => k.key), ['u:9', 'u:10']);
    expect(t.at(['g:8', 's:science', 'u:2'])!.files.map((e) => e.$1.title), ['Lesson 2', 'Lesson 10']);
  });
}

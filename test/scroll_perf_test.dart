// Scrolling paths built lazily for low-end phones: the notes unit page (sliver list + jump bar + throttled progress)
// and the exam practice list (lazy ListView that still opens at a question far down the exam).
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high/high/app.dart';
import 'package:high/high/data/repository.dart';
import 'package:high/high/exam/cards.dart' as ec;
import 'package:high/high/exam/pages.dart';
import 'package:high/high/notes/jr/data/repository.dart';
import 'package:high/high/notes/jr/screens/unit_page.dart';
import 'package:high/high/screens/notes_home.dart';
import 'package:high/high/state/app_state.dart';
import 'package:high/high/theme/device_ram_io.dart' show parseMemTotalMb;
import 'package:high/high/theme/perf.dart';
import 'package:high/high/widgets/page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  HighState.tickStudy = false;
  highDecorAnimations = false;
  final repo = ExamRepo(useIsolate: false), notes = NotesRepo(useIsolate: false);
  setUpAll(() async {
    await loadFonts();
    await repo.init();
    await notes.init();
  });

  Future<HighState> open(WidgetTester t) async {
    t.view.physicalSize = const Size(720, 1520);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      HighState.key: jsonEncode({'v': 2, 'name': 'Hana', 'theme': 'light', 'tourDone': true}),
    });
    final s = HighState(repo, await SharedPreferences.getInstance(), notes);
    await s.load();
    await t.pumpWidget(HighApp(state: s, initialTab: HighTab.notes));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await t.pumpAndSettle();
    }
  }

  testWidgets('2.0: 3D depth is the default; Flat is the new flat2 switch', (t) async {
    final s = await open(t);
    expect(s.flat, isFalse);
    expect(Perf.flat, isFalse);
    expect(s.toJson()['flat2'], isFalse);
    // the 1.x 'flat' switch is not carried over: depth is the 2.0 default for everyone
    s.fromJson({...s.toJson(), 'flat': true});
    expect(Perf.flat, isFalse);
    s.fromJson({...s.toJson(), 'flat2': true});
    expect(Perf.flat, isTrue);
    s.fromJson({...s.toJson(), 'flat2': false});
    expect(Perf.flat, isFalse);
  });

  testWidgets('notes unit page scrolls, jumps and tracks progress', (t) async {
    final s = await open(t);
    final b = notes.grade(9).firstWhere((b) => b.subject == 'biology'), u = b.units.first;
    await t.runAsync(() => notes.book(b.id));
    HighNav.of(t.element(find.byType(NotesHomePage))).push(UnitPage(bookId: b.id, unitId: u.id));
    await settle(t);
    expect(find.byType(UnitPage), findsOneWidget);
    final list = find.descendant(of: find.byType(UnitPage), matching: find.byType(CustomScrollView));
    expect(list, findsOneWidget);
    // a long fling through the notes: lazily built, no exceptions, progress recorded without rebuilding the page
    for (var i = 0; i < 6; i++) {
      await t.fling(list, const Offset(0, -900), 2500);
      await t.pumpAndSettle();
    }
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
    final read = (s.notes['read'] as Map).values.fold<num>(0, (a, v) => a + (v as num));
    expect(read, greaterThan(0));
    // jump bar: Quiz scrolls to the unit quiz section
    await t.tap(find.text('Quiz').first);
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Unit quiz').hitTestable(), findsOneWidget);
    // and back up to the first section, which the lazy list has long disposed
    await t.tap(find.text('Notes').first);
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 200));
    final page = t.state<UnitPageState>(find.byType(UnitPage));
    final first = page.unit!.lessons.first;
    expect(find.text(first.title).hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 3)); // let the idle progress save fire
  });

  testWidgets('practice list is lazy and still opens at a question far down', (t) async {
    await open(t);
    final e = repo.exams.reduce((a, b) => a.questions.length >= b.questions.length ? a : b);
    expect(e.questions.length, greaterThan(30));
    final target = e.questions.lastWhere((q) => !q.isMatch);
    HighNav.of(t.element(find.byType(NotesHomePage))).push(PracticePage(examId: e.id, focus: target.id));
    await t.pump();
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    await t.pumpAndSettle();
    // only a screenful of cards is built, not the whole exam
    expect(find.byType(ec.QCard).evaluate().length, lessThan(e.questions.length));
    final card = find.byWidgetPredicate((w) => w is ec.QCard && w.q.id == target.id);
    expect(card, findsOneWidget);
    final top = t.getTopLeft(card).dy;
    expect(top, inInclusiveRange(0, 760));
    expect(t.takeException(), isNull);
  });

  testWidgets('2.0.2: Flat by default on phones with 2 GB RAM or less, unless the student picked a Look', (t) async {
    addTearDown(() => HighState.readRamMb = () async => 16000);
    Future<HighState> load(Map<String, Object?>? saved, int? mb) async {
      HighState.readRamMb = () async => mb;
      SharedPreferences.setMockInitialValues(saved == null ? {} : {HighState.key: jsonEncode(saved)});
      final s = HighState(repo, await SharedPreferences.getInstance(), notes);
      await s.load();
      return s;
    }

    expect(parseMemTotalMb('MemTotal:        1945123 kB\nMemFree: 1 kB\n'), 1899);
    expect(parseMemTotalMb('nothing'), isNull);

    // fresh install
    expect((await load(null, 1900)).flat, isTrue, reason: '2 GB phone: Flat');
    expect((await load(null, 2048)).flat, isTrue, reason: 'exactly 2 GB: Flat');
    expect((await load(null, 2800)).flat, isFalse, reason: '3 GB phone: 3D depth');
    expect((await load(null, null)).flat, isFalse, reason: 'RAM unknown: keep 3D depth');

    // updated from 2.0.x: 'flat2': false was written automatically, so the RAM default applies
    expect((await load({'v': 2, 'name': 'Hana', 'flat2': false}, 1900)).flat, isTrue);
    expect((await load({'v': 2, 'name': 'Hana', 'flat2': false}, 3800)).flat, isFalse);
    // picked Flat in 2.0.x: kept on any phone
    expect((await load({'v': 2, 'name': 'Hana', 'flat2': true}, 3800)).flat, isTrue);

    // picked 3D depth in Settings on a 2 GB phone: respected, and saved as a choice
    final s = await load({'v': 2, 'name': 'Hana'}, 1900);
    expect(s.flat, isTrue);
    s.lookChosen = true; // what Settings › Look does (setFlat), without reassembleApplication in a test
    s.flat = false;
    expect(s.flat, isFalse);
    expect(s.toJson()['lookSet2'], isTrue);
    await s.save();
    final again = await load(s.toJson(), 1900);
    expect(again.flat, isFalse, reason: 'explicit 3D depth survives a restart on a 2 GB phone');
    again.lookChosen = true;
    again.flat = true;
    await again.save();
    expect((await load(again.toJson(), 3800)).flat, isTrue, reason: 'explicit Flat survives on a strong phone');
  });
}

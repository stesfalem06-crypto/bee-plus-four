// 1.0.6 "in 4, Tutor: when searched and I open the notes it glitches": ask -> tap "Open in Notes". Checks the unit page is
// pushed once, the keyboard is down, and the page settles on the card without flickering between offsets.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high/high/app.dart';
import 'package:high/high/data/repository.dart';
import 'package:high/high/notes/jr/data/repository.dart';
import 'package:high/high/notes/jr/screens/unit_page.dart';
import 'package:high/high/state/app_state.dart';
import 'package:high/high/tutor/tutor_page.dart';
import 'package:high/high/widgets/page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  HighState.tickStudy = false;
  highDecorAnimations = false;
  highNow = () => DateTime(2026, 10, 19, 10);
  final repo = ExamRepo(useIsolate: false), notes = NotesRepo(useIsolate: false);
  setUpAll(() async {
    HighShellState.dedupPushes = true;
    await loadFonts();
    await repo.init();
    await notes.init();
  });

  Future<void> app(WidgetTester t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      HighState.key: jsonEncode({'v': 2, 'name': 'Hana', 'theme': 'light', 'tourDone': true}),
    });
    final s = HighState(repo, await SharedPreferences.getInstance(), notes);
    await s.load();
    await t.pumpWidget(HighApp(state: s, initialTab: HighTab.home));
    await t.pumpAndSettle();
    await t.tap(find.text('Tutor').last);
    await t.pumpAndSettle();
  }

  Future<void> waitAnswer(WidgetTester t) async {
    for (
      var i = 0;
      i < 80 &&
          (find.textContaining('Looking it up').evaluate().isNotEmpty ||
              find.textContaining('Opening my notes').evaluate().isNotEmpty ||
              i < 3);
      i++
    ) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 400));
  }


  // 1.0.6 "Tutor: open the notes from a result glitches": the unit page used to flicker between far-apart offsets (dozens
  // of competing seek chains) and could land at the top instead of the card the answer pointed to.
  testWidgets('Open in Notes from a Tutor answer lands on the card once, without bouncing', (t) async {
    resetTutorChat();
    await app(t);
    await t.showKeyboard(find.byType(EditableText));
    await t.enterText(find.byType(EditableText), 'ohm law');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await waitAnswer(t);
    final btn = find.byWidgetPredicate(
      (w) => w is Text && (w.data == 'Open in Notes' || w.data == 'Study this unit in Notes'),
    );
    for (var i = 0; i < 150 && btn.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      ); // the search worker can be slow here
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(btn, findsOneWidget);
    await t.ensureVisible(btn);
    await t.pumpAndSettle();
    await t.tap(btn);
    await t.tap(btn, warnIfMissed: false); // double tap
    final px = <double>[];
    for (var i = 0; i < 60; i++) {
      if (i % 5 == 0) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 16));
      final sc = find.descendant(of: find.byType(UnitPage), matching: find.byType(Scrollable));
      if (sc.evaluate().isNotEmpty) px.add(t.state<ScrollableState>(sc.first).position.pixels);
    }
    expect(find.byType(UnitPage), findsOneWidget, reason: 'pushed once');
    expect(FocusManager.instance.primaryFocus?.context?.widget is EditableText, isFalse, reason: 'keyboard down');
    expect(px, isNotEmpty);
    expect(px.last, greaterThan(0), reason: 'opened at the card, not the top of the unit');
    expect(px.sublist(px.length - 30).toSet().length, 1, reason: 'settled: no more jumping');
    var turns = 0;
    for (var i = 2; i < px.length; i++) {
      if ((px[i] - px[i - 1]).sign * (px[i - 1] - px[i - 2]).sign < 0) turns++;
    }
    expect(turns, lessThan(6), reason: 'no back-and-forth flicker while seeking the card');
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 4));
  });
}

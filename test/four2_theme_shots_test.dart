// Four 2.0 previews: Home in each of the 5 skins, the Theme picker and Awet solving a problem.
//   flutter test test/four2_theme_shots_test.dart   -> /tmp/four2build/shots/*.png
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high/high/app.dart';
import 'package:high/high/data/repository.dart';
import 'package:high/high/notes/jr/data/repository.dart';
import 'package:high/high/screens/theme_picker.dart';
import 'package:high/high/state/app_state.dart';
import 'package:high/high/theme/tokens.dart';
import 'package:high/high/widgets/page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  HighState.tickStudy = false;
  highDecorAnimations = false;
  highNow = () => DateTime(2026, 12, 14, 10);
  final repo = ExamRepo(useIsolate: false), notes = NotesRepo(useIsolate: false);
  final key = GlobalKey();
  final out = Platform.environment['FOUR2_SHOTS'] ?? '/tmp/four2build/shots';
  setUpAll(() async {
    await loadFonts();
    await repo.init();
    await notes.init();
  });

  Future<void> save(WidgetTester t, String name) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpAndSettle();
    final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 2);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bd!.buffer.asUint8List());
    });
  }

  Future<HighState> boot(WidgetTester t, String skin, HighTab tab) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({HighState.key: jsonEncode({'v': 2, 'name': 'Hana', 'skin2': skin, 'tourDone': true, 'lang': 'en'})});
    final s = HighState(repo, await SharedPreferences.getInstance(), notes);
    await s.load();
    await t.pumpWidget(RepaintBoundary(key: key, child: HighApp(state: s, initialTab: tab)));
    await t.pumpAndSettle();
    return s;
  }

  for (final skin in Palette.skinIds) {
    testWidgets('home $skin', (t) async {
      final s = await boot(t, skin, HighTab.home);
      expect(s.skin, skin);
      expect(s.flat, isFalse, reason: 'depth is the 2.0 default');
      expect(find.text('Ask Awet anything…'), findsOneWidget);
      await save(t, 'home_$skin');
    });
  }

  testWidgets('theme picker', (t) async {
    await boot(t, 'frost', HighTab.home);
    openThemePicker(t.element(find.text('Ask Awet anything…')));
    await t.pumpAndSettle();
    for (final n in Palette.skinNames.values) {
      expect(find.text(n), findsOneWidget);
    }
    await save(t, 'theme_picker');
    // switch live
    await t.tap(find.text('Warm Clay'));
    await t.pumpAndSettle();
    await save(t, 'theme_picker_after_tap_clay');
  });

  testWidgets('Awet solves a physics problem', (t) async {
    await boot(t, 'frost', HighTab.tutor);
    await t.enterText(find.byType(EditableText).last, 'A car starts from rest and accelerates at 2 m/s² for 5 s. Find its final velocity.');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('Answer: v = 10 m/s'), findsOneWidget);
    await save(t, 'awet_physics');
  });
}

// Copyright shots: Home header ("© May 2026" under the "4") and Settings › About notice, 360×800 dp @3x
//   flutter test test/copyright_shots_test.dart   -> /workspace/copyright_shots/four_*.png
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high/high/app.dart';
import 'package:high/high/data/repository.dart';
import 'package:high/high/notes/jr/data/repository.dart';
import 'package:high/high/screens/settings.dart';
import 'package:high/high/state/app_state.dart';
import 'package:high/high/widgets/page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  HighState.tickStudy = false;
  highDecorAnimations = false;
  highNow = () => DateTime(2026, 9, 29, 10);
  final repo = ExamRepo(useIsolate: false), notes = NotesRepo(useIsolate: false);
  final key = GlobalKey();
  setUpAll(() async {
    await loadFonts();
    await repo.init();
    await notes.init();
  });

  Future<void> save(WidgetTester t, String name) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpAndSettle();
    final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/workspace/copyright_shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bd!.buffer.asUint8List());
    });
  }

  for (final theme in ['light', 'dark']) {
    testWidgets('four copyright $theme', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({HighState.key: jsonEncode({'v': 2, 'name': 'Hana', 'theme': theme, 'tourDone': true})});
      final s = HighState(repo, await SharedPreferences.getInstance(), notes);
      await s.load();
      await t.pumpWidget(RepaintBoundary(key: key, child: HighApp(state: s, initialTab: HighTab.home)));
      await t.pumpAndSettle();
      expect(find.text(kCopyrightMark), findsOneWidget);
      await save(t, 'four_home_$theme');
      HighNav.of(t.element(find.text(kCopyrightMark))).push(const SettingsPage());
      await t.pumpAndSettle();
      for (var n = 0; n < 6; n++) {
        final st = t.state<ScrollableState>(find.descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable)).first);
        st.position.jumpTo(st.position.maxScrollExtent);
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.pumpAndSettle();
      expect(find.text('Developed by Shamm Tesfalem, 07162947'), findsOneWidget);
      expect(find.text(kCopyrightLine), findsOneWidget);
      await save(t, 'four_about_$theme');
    });
  }
}

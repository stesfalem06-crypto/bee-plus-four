// Extra resources folder view shots (Grade → Subject → Unit) from TikTok reels made by the 4 Encryptor's Encrypt folder.
// Needs /workspace/scratch/enc_sample/out/TikTok_encrypted (skipped otherwise). Writes /workspace/deliver/encryptor/shots/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high/high/app.dart';
import 'package:high/high/data/repository.dart';
import 'package:high/high/notes/jr/data/repository.dart';
import 'package:high/high/state/app_state.dart';
import 'package:high/high/widgets/page.dart';
import 'package:high/licensing/unlock_store.dart';
import 'package:high/resources/gate.dart';
import 'package:high/resources/library.dart';
import 'package:high/resources/resources_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _src = '/workspace/scratch/enc_sample/out/TikTok_encrypted';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final has = Directory(_src).existsSync();
  final shotKey = GlobalKey();

  Future<void> shoot(WidgetTester t, String name, List<String> path) async {
    HighState.tickStudy = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    late HighState s;
    await t.runAsync(() async {
      await loadFonts();
      final support = Directory.systemTemp.createTempSync('4shots');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => support.path);
      SharedPreferences.setMockInitialValues({'four_device_id_v1': 'ABC234DEF567', 'four_highschool_unlocked': true, HighState.key: jsonEncode({'v': 2, 'name': 'Hana', 'theme': 'light', 'tourDone': true})});
      FlutterSecureStorage.setMockInitialValues({});
      final u = UnlockStore();
      await u.init();
      ResourceGate.install(u);
      final dir = Directory('${support.path}/resources')..createSync(recursive: true);
      for (final f in Directory(_src).listSync(recursive: true).whereType<File>()) {
        final b = f.readAsBytesSync();
        final id = b.sublist(8, 24).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
        File('${dir.path}/$id.4res').writeAsBytesSync(b);
      }
      await ResourceLibrary.instance.reload();
      final repo = ExamRepo(useIsolate: false), notes = NotesRepo(useIsolate: false);
      await repo.init();
      await notes.init();
      s = HighState(repo, await SharedPreferences.getInstance(), notes);
      await s.load();
    });
    await t.pumpWidget(RepaintBoundary(key: shotKey, child: HighApp(state: s)));
    await t.pumpAndSettle();
    HighNav.of(t.element(find.byType(PageShell).first)).push(ResourcesPage(path: path));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpAndSettle();
    if (path.isEmpty) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, -400));
      await t.pumpAndSettle();
    }
    final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: 1.5);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/workspace/deliver/encryptor/shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bd!.buffer.asUint8List());
    });
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('four extra resources: grades', (t) => shoot(t, 'four_1_grades', []), skip: !has);
  testWidgets('four extra resources: grade 9 subjects', (t) => shoot(t, 'four_2_grade9', ['g:9']), skip: !has);
  testWidgets('four extra resources: biology units', (t) => shoot(t, 'four_3_biology', ['g:9', 's:biology']), skip: !has);
  testWidgets('four extra resources: unit reels', (t) => shoot(t, 'four_4_unit', ['g:9', 's:biology', 'c:Unit 01 - The Cell']), skip: !has);
}

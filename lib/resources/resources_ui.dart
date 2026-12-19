// Add-on resources UI: Home card, Resources page, "Extra resources" strip on notes unit pages.
// The PDF viewer (pdfrx / PDFium) lives in pdf_page.dart and is only built when a PDF is opened.
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:four_format/four_format.dart';

import '../high/screens/toast.dart';
import '../high/theme/tokens.dart';
import '../high/widgets/art.dart' show Ic;
import '../high/widgets/kit.dart';
import '../high/widgets/coach.dart' show CoachKeys;
import '../high/widgets/page.dart';
import '../licensing/lock_screen.dart';
import 'gate.dart';
import 'library.dart';
import 'native_video.dart' show fmtMs;
import 'pdf_page.dart';
import 'reels_page.dart';
import 'res_tree.dart';
import 'video_page.dart';
import 'web_page.dart';

String _subjectLabel(String s) => s.isEmpty ? 'General' : s.split('_').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');

/// [scope]: the list the tile was shown in; reels swipe through the reels of that list (same subject/unit filter).
void openResource(BuildContext context, ResEntry e, {List<ResEntry>? scope}) {
  final lib = ResourceLibrary.instance;
  if (lib.mode == GateMode.locked) return openUnlock(context);
  if (e.meta.type == FourType.reel) {
    final reels = [for (final x in scope ?? lib.entries) if (x.meta.type == FourType.reel) x];
    if (!reels.any((x) => x.id == e.id)) reels.insert(0, e);
    HighNav.of(context).push(ReelsPage(reels: reels, initial: reels.indexWhere((x) => x.id == e.id)));
    return;
  }
  if (e.meta.type == FourType.web) {
    openWebResource(context, e);
    return;
  }
  HighNav.of(context).push(e.meta.type == FourType.pdf ? PdfResourcePage(entry: e) : VideoResourcePage(entry: e));
}

void openUnlock(BuildContext context) {
  final g = ResourceGate.instance;
  if (g == null) return;
  final nav = HighNav.of(context);
  nav.push(
    LockScreen(
      unlock: g.unlock,
      onUnlocked: () {
        nav.back();
        ResourceLibrary.instance.reload();
      },
    ),
  );
}

/// Home tile.
class ResourcesCard extends StatelessWidget implements Spaced {
  const ResourcesCard({super.key});
  @override
  EdgeInsets get blockMargin => const EdgeInsets.symmetric(vertical: 14);
  @override
  Widget build(BuildContext context) {
    final p = Kit.of(context).p;
    if (!ResourceLibrary.instance.available) return const SizedBox.shrink();
    return KeyedSubtree(key: CoachKeys.resources, child: Panel(
      tone: 'blue',
      margin: bareM(context, this, blockMargin),
      padding: const EdgeInsets.all(14),
      onTap: () => HighNav.of(context).open('resources', () => const ResourcesPage()),
      child: Row(
        spacing: 12,
        children: [
          const Badge('blue', 'book', s: 42),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Extra resources', style: ts(15, w900, p.ink)),
                Text('Add-on PDFs and videos · tap Refresh after copying files', style: ts(12.5, w700, p.ink2)),
              ],
            ),
          ),
          Ic('right', size: 20, color: p.ink3),
        ],
      ),
    ));
  }
}

class ResourcesPage extends StatefulWidget {
  const ResourcesPage({super.key, this.path = const []});

  /// Folder shown: [] = top (how-to + grades), then e.g. ['g:9'], ['g:9', 's:biology'], ['g:9', 's:biology', 'u:1'].
  final List<String> path;
  @override
  State<ResourcesPage> createState() => _ResourcesPageState();
}

class _ResourcesPageState extends State<ResourcesPage> {
  final lib = ResourceLibrary.instance;
  ResNode<ResEntry>? _tree;
  List<ResEntry>? _treeOf;

  ResNode<ResEntry> get tree {
    if (_tree == null || !identical(_treeOf, lib.entries)) {
      _treeOf = lib.entries;
      _tree = ResNode.build<ResEntry>(lib.entries, (e) => resSegments(e.meta, e.dir), title: (e) => e.meta.title);
    }
    return _tree!;
  }

  Future<void> _deleteFolder(ResNode<ResEntry> n) async {
    final items = [for (final e in n.all) if (e.deletable) e];
    if (items.isEmpty || !await confirmDelete(context, items.length, folder: resSegLabel(n.key))) return;
    final c = await lib.removeMany(items);
    if (!mounted) return;
    toast(context, c == items.length ? 'Deleted $c file${c == 1 ? '' : 's'}' : 'Deleted $c of ${items.length} files');
  }
  bool _selecting = false;
  final _sel = <String>{};

  @override
  void initState() {
    super.initState();
    lib.addListener(_changed);
    lib.ensureLoaded();
  }

  @override
  void dispose() {
    lib.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    try {
      final r = await lib.refresh();
      if (!mounted) return;
      if (r.problems.isNotEmpty) {
        await showImportProblems(context, r);
      } else {
        toast(context, r.error ?? (r.added == 0 && r.failed == 0 ? 'No new files found' : 'Added ${r.added}${r.failed > 0 ? ' · ${r.failed} could not be opened' : ''}'));
      }
    } catch (e) {
      if (mounted) toast(context, 'Refresh needs Android: $e');
    }
  }

  Future<void> _deleteOne(ResEntry e) async {
    if (!e.deletable || !await confirmDelete(context, 1, name: e.meta.title)) return;
    final n = await lib.removeMany([e]);
    if (!mounted) return;
    setState(() {});
    toast(context, n == 1 ? 'Deleted' : 'Could not delete the file');
  }

  Future<void> _deleteSelected() async {
    final items = [for (final e in lib.entries) if (_sel.contains(e.id) && e.deletable) e];
    if (items.isEmpty || !await confirmDelete(context, items.length)) return;
    final n = await lib.removeMany(items);
    if (!mounted) return;
    setState(() {
      _selecting = false;
      _sel.clear();
    });
    toast(context, n == items.length ? 'Deleted $n file${n == 1 ? '' : 's'}' : 'Deleted $n of ${items.length} files');
  }

  void _toggle(ResEntry e) => setState(() => _sel.contains(e.id) ? _sel.remove(e.id) : _sel.add(e.id));

  Future<void> _menu(ResEntry e) async {
    if (!e.deletable) return;
    final pick = await showResourceMenu(context, e.meta.title);
    if (!mounted) return;
    if (pick == 'delete') await _deleteOne(e);
    if (pick == 'select') {
      setState(() {
        _selecting = true;
        _sel
          ..clear()
          ..add(e.id);
      });
    }
  }

  Future<void> _folder() async {
    try {
      await lib.pickFolder();
    } catch (e) {
      if (mounted) toast(context, 'Folder picker needs Android');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Kit.of(context).p;
    final root = widget.path.isEmpty;
    final node = tree.at(widget.path);
    final folders = node?.sortedKids ?? const <ResNode<ResEntry>>[];
    final files = node?.files ?? const <ResEntry>[];
    final n = node?.count ?? 0;
    final count = '$n file${n == 1 ? '' : 's'}';
    return PageShell(
      top: TopBar(
        title: root ? 'Extra resources' : resSegLabel(widget.path.last),
        sub: lib.mode == GateMode.locked
            ? 'Unlock 4 to open these files'
            : widget.path.length > 1
            ? '${[for (final s in widget.path.take(widget.path.length - 1)) resSegLabel(s)].join(' › ')} · $count'
            : count,
        onBack: () => HighNav.of(context).back(),
        tab: false,
        actions: [
          if (files.any((e) => e.deletable))
            CBtn(_selecting ? 'x' : 'check', label: _selecting ? 'Cancel' : 'Select', onTap: () => setState(() {
              _selecting = !_selecting;
              _sel.clear();
            })),
          if (root) CBtn('search', label: lib.busy ? 'Refreshing…' : 'Refresh', onTap: lib.busy ? () {} : _refresh),
        ],
      ),
      body: ScreenList(
        children: [
          if (_selecting)
            Panel(
              tone: 'peach',
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(child: Text(_sel.isEmpty ? 'Tap files to select them' : '${_sel.length} selected', style: ts(14, w900, p.ink))),
                  Btn('Delete', onTap: _sel.isEmpty ? null : _deleteSelected),
                ],
              ),
            ),
          if (root) ...[
          Panel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text('How to add files', style: ts(14.5, w900, p.ink)),
                  Text('1. Copy the .4pdf / .4vid files to this phone (cable or SHAREit).\n2. Choose that folder once.\n3. Tap Refresh. Files are copied inside 4; you can then delete the originals.', style: ts(13, w700, p.ink2, height: 1.4)),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(child: Btn(lib.folder == null ? 'Choose folder' : 'Change folder', kind: BtnKind.soft, onTap: _folder)),
                      Expanded(child: Btn(lib.busy ? 'Refreshing…' : 'Refresh', onTap: lib.busy ? null : _refresh)),
                    ],
                  ),
                ],
              ),
            ),
            if (lib.mode == GateMode.locked)
              Panel(
                tone: 'peach',
                padding: const EdgeInsets.all(14),
                onTap: () => openUnlock(context),
                child: Row(
                  spacing: 12,
                  children: [
                    const _LockIcon(size: 34),
                    Expanded(child: Text('${lib.lockedFiles} file${lib.lockedFiles == 1 ? '' : 's'} waiting. Only phones that unlocked 4 can open them. Tap to unlock.', style: ts(13.5, w800, p.ink))),
                  ],
                ),
              ),
          ],
          if (lib.loaded && n == 0 && lib.mode != GateMode.locked)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('No resources yet.', textAlign: TextAlign.center, style: ts(14, w800, p.ink3)),
            ),
          for (final f in folders)
            ResFolderTile(
              key: ValueKey('folder-${f.key}'),
              seg: f.key,
              count: f.count,
              onTap: () => HighNav.of(context).push(ResourcesPage(path: [...widget.path, f.key])),
              onDelete: f.all.any((e) => e.deletable) ? () => _deleteFolder(f) : null,
            ),
          for (final e in files)
            ResourceTile(
              entry: e,
              scope: files,
              selecting: _selecting,
              selected: _sel.contains(e.id),
              onSelect: () => _toggle(e),
              onDelete: () => _deleteOne(e),
              onLongPress: () => _selecting ? _toggle(e) : _menu(e),
            ),
        ],
      ),
    );
  }
}

/// Label of one folder level: `g:9` → "Grade 9", `s:biology` → "Biology", `u:3` → "Unit 3", `c:<name>` → name.
String resSegLabel(String seg) {
  final v = seg.length > 2 ? seg.substring(2) : '';
  return switch (seg.isEmpty ? '' : seg[0]) {
    'g' => 'Grade $v',
    's' => _subjectLabel(v),
    'u' => 'Unit $v',
    _ => v,
  };
}

/// A grade / subject / unit folder: icon, name, file count, labelled red Delete (asks first), arrow.
class ResFolderTile extends StatelessWidget {
  const ResFolderTile({super.key, required this.seg, required this.count, required this.onTap, this.onDelete});
  final String seg;
  final int count;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  static const _icons = {
    'biology': 'leaf', 'chemistry': 'flask', 'physics': 'atom', 'mathematics': 'math', 'geography': 'globe', 'history': 'landmark',
    'english': 'chat', 'agriculture': 'sprout', 'ict': 'monitor', 'business_economics': 'chart', 'civics': 'flag', 'tigrinya': 'pen',
  };
  static const _tones = ['sage', 'butter', 'blue', 'mint', 'lilac', 'peach', 'rose'];

  @override
  Widget build(BuildContext context) {
    final k = Kit.of(context), p = k.p;
    final kind = seg.isEmpty ? '' : seg[0], v = seg.length > 2 ? seg.substring(2) : '';
    final tone = k.tone(_tones[(kind == 'g' ? (int.tryParse(v) ?? 0) : v.codeUnits.fold<int>(0, (a, b) => a + b)) % _tones.length]);
    final icon = switch (kind) { 'g' => 'student', 's' => _icons[v] ?? 'book', _ => 'list' };
    // grade / unit number in the badge ("9", "1"); subjects show their icon
    final badge = kind == 'g' ? v : (kind == 'u' || kind == 'c' ? RegExp(r'\d+').firstMatch(v)?.group(0)?.replaceFirst(RegExp(r'^0+(?=\d)'), '') : null);
    return Panel(
      lite: true,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      label: resSegLabel(seg),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: tone.tile, borderRadius: BorderRadius.circular(14)),
            child: Center(child: badge != null ? Text(badge, style: ts(20, w900, tone.deep)) : Ic(icon, size: 24, color: tone.deep)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(resSegLabel(seg), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, w900, p.ink)),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(child: Text('$count file${count == 1 ? '' : 's'}', style: ts(12.5, w700, p.ink2))),
                    if (onDelete != null)
                      Semantics(
                        button: true,
                        label: 'Delete',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: ValueKey('delete-folder-$seg'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onDelete,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 40, minWidth: 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0x1AD32F2F), borderRadius: BorderRadius.circular(12), border: Border.all(color: kDeleteRed, width: 1.5)),
                            child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                              Ic('trash', size: 16, color: kDeleteRed),
                              Text('Delete', style: ts(12.5, w900, kDeleteRed)),
                            ]),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Ic('right', size: 20, color: p.ink3),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.e, {this.w = 56, this.h = 72});
  final ResEntry e;
  final double w, h;
  @override
  Widget build(BuildContext context) {
    final p = Kit.of(context).p, t = e.thumb;
    final video = e.meta.type == FourType.video || e.meta.type == FourType.reel;
    final img = _img(p, t);
    if (!video) return img;
    return Stack(
      children: [
        img,
        Positioned(
          right: 4,
          bottom: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(5)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              child: Text(e.meta.durationMs != null ? fmtMs(e.meta.durationMs!) : '▶', style: ts(10, w900, const Color(0xFFFFFFFF))),
            ),
          ),
        ),
      ],
    );
  }

  Widget _img(Palette p, Uint8List? t) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: w,
        height: h,
        child: t != null
            ? Image.memory(t, fit: BoxFit.cover, cacheWidth: (w * 2).round(), gaplessPlayback: true)
            : ColoredBox(
                color: p.surface2,
                child: Center(child: Text(switch (e.meta.type) { FourType.pdf => 'PDF', FourType.web => 'WEB', _ => 'VIDEO' }, style: ts(11, w900, p.ink3))),
              ),
      ),
    );
  }
}

class ResourceTile extends StatelessWidget {
  const ResourceTile({super.key, required this.entry, this.scope, this.onDelete, this.onLongPress, this.onSelect, this.selecting = false, this.selected = false});
  final ResEntry entry;
  final List<ResEntry>? scope;

  /// Trash icon + long-press menu; only shown for imported (deletable) files.
  final VoidCallback? onDelete, onLongPress, onSelect;
  final bool selecting, selected;
  @override
  Widget build(BuildContext context) {
    final p = Kit.of(context).p, m = entry.meta;
    final canDelete = entry.deletable && onDelete != null;
    final panel = Panel(
      lite: true,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      onTap: selecting ? (entry.deletable ? onSelect : null) : () => openResource(context, entry, scope: scope),
      child: Row(
        spacing: 12,
        children: [
          if (selecting && entry.deletable)
            Semantics(
              label: selected ? 'Selected' : 'Not selected',
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: selected ? p.coral : p.surface2, borderRadius: BorderRadius.circular(8)),
                child: selected ? Center(child: Ic('check', size: 18, color: p.onCoral)) : null,
              ),
            ),
          _Thumb(entry),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(m.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w900, p.ink)),
                Text('${_subjectLabel(m.subject)} · Grade ${m.grade}${m.unit.isNotEmpty ? ' · Unit ${m.unit}' : ''}', style: ts(12.5, w700, p.ink2)),
                Text('${m.type == FourType.web ? 'INTERACTIVE' : m.type.name.toUpperCase()}${m.durationMs != null ? ' · ${fmtMs(m.durationMs!)}' : ''} · ${(entry.size / 1e6).toStringAsFixed(1)} MB', style: ts(11.5, w700, p.ink3)),
                if (m.creditLine.isNotEmpty) Text(m.creditLine, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, w700, p.ink3)),
              ],
            ),
          ),
          if (canDelete && !selecting)
            Semantics(
              button: true,
              label: 'Delete',
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('delete-${entry.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onDelete,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0x1AD32F2F), borderRadius: BorderRadius.circular(12), border: Border.all(color: kDeleteRed, width: 1.5)),
                  child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                    Ic('trash', size: 18, color: kDeleteRed),
                    Text('Delete', style: ts(13, w900, kDeleteRed)),
                  ]),
                ),
              ),
            )
          else if (!selecting)
            Ic('right', size: 20, color: p.ink3),
        ],
      ),
    );
    if (!canDelete || onLongPress == null) return panel;
    return GestureDetector(onLongPress: onLongPress, child: panel);
  }
}

/// Clear red used for every delete control.
const kDeleteRed = Color(0xFFD32F2F);

Widget _dialogBtn(Palette p, String label, VoidCallback onTap, {bool danger = false, Key? key}) => GestureDetector(
  key: key,
  onTap: onTap,
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(color: danger ? kDeleteRed : p.surface2, borderRadius: BorderRadius.circular(12)),
    child: Text(label, textAlign: TextAlign.center, style: ts(14.5, w900, danger ? const Color(0xFFFFFFFF) : p.ink)),
  ),
);

Future<T?> _box<T>(BuildContext context, Widget Function(BuildContext c, Palette p) build) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'close',
  barrierColor: const Color(0x99000000),
  pageBuilder: (c, _, _) {
    final p = Kit.of(context).p;
    return SafeArea(
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18)),
          child: build(c, p),
        ),
      ),
    );
  },
);

/// Plain-English confirm. Returns true only when the user taps Delete.
Future<bool> confirmDelete(BuildContext context, int count, {String? name, String? folder}) async =>
    await _box<bool>(
      context,
      (c, p) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(folder != null ? 'Delete all $count file${count == 1 ? '' : 's'} in $folder?' : (count == 1 ? 'Delete this file?' : 'Delete these $count files?'), style: ts(17, w900, p.ink)),
          if (count == 1 && name != null && name.isNotEmpty) Text(name, key: const ValueKey('confirm-delete-name'), maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(14.5, w700, p.ink2)),
          Text('You can add it again later.', style: ts(13, w700, p.ink3)),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 10,
            children: [
              _dialogBtn(p, 'Cancel', () => Navigator.of(c).pop(false)),
              _dialogBtn(p, 'Delete', () => Navigator.of(c).pop(true), danger: true, key: const ValueKey('confirm-delete')),
            ],
          ),
        ],
      ),
    ) ==
    true;

/// Long-press menu: 'delete', 'select' or null.
Future<String?> showResourceMenu(BuildContext context, String title) => _box<String>(
  context,
  (c, p) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, w900, p.ink)),
      _dialogBtn(p, 'Delete', () => Navigator.of(c).pop('delete'), danger: true, key: const ValueKey('menu-delete')),
      _dialogBtn(p, 'Select several', () => Navigator.of(c).pop('select')),
      _dialogBtn(p, 'Cancel', () => Navigator.of(c).pop()),
    ],
  ),
);

/// Horizontal strip on a notes unit page. Builds nothing when the unit has no add-ons.
class ResourceStrip extends StatefulWidget {
  const ResourceStrip({super.key, required this.bookId, required this.unitNumber, required this.unitId});
  final String bookId, unitId;
  final int unitNumber;
  @override
  State<ResourceStrip> createState() => _ResourceStripState();
}

class _ResourceStripState extends State<ResourceStrip> {
  final lib = ResourceLibrary.instance;
  @override
  void initState() {
    super.initState();
    if (!lib.available) return;
    lib.addListener(_changed);
    lib.ensureLoaded();
  }

  @override
  void dispose() {
    lib.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!lib.available || !lib.loaded) return const SizedBox.shrink();
    final items = lib.forUnit(widget.bookId, widget.unitNumber, widget.unitId);
    if (items.isEmpty) return const SizedBox.shrink();
    final p = Kit.of(context).p;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text('Extra resources', style: ts(15, w900, p.ink)),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (c, i) => GestureDetector(
                onTap: () => openResource(c, items[i], scope: items),
                child: SizedBox(
                  width: 92,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      _Thumb(items[i], w: 92, h: 92),
                      Text(items[i].meta.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(11.5, w800, p.ink2, height: 1.15)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LockIcon extends StatelessWidget {
  const _LockIcon({this.size = 24});
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = Kit.of(context).p.ink;
    return CustomPaint(size: Size.square(size), painter: _LockPainter(c));
  }
}

class _LockPainter extends CustomPainter {
  _LockPainter(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final pt = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .09;
    final w = s.width;
    canvas.drawRRect(RRect.fromLTRBR(w * .18, w * .45, w * .82, w * .92, Radius.circular(w * .1)), pt);
    canvas.drawArc(Rect.fromLTRB(w * .3, w * .12, w * .7, w * .62), 3.1416, 3.1416, false, pt);
  }

  @override
  bool shouldRepaint(_LockPainter o) => o.c != c;
}


/// Lists every file that could not be added with a plain reason; "Copy details" puts the full text on the clipboard.
Future<void> showImportProblems(BuildContext context, RefreshReport r) {
  final head = 'Added ${r.added} · ${r.failed} could not be added${r.skipped > 0 ? ' · ${r.skipped} already there' : ''}';
  final details = '4 resources import\n$head\n${r.error != null ? 'Error: ${r.error}\n' : ''}${r.problems.map((x) => '• $x').join('\n')}';
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'close',
    barrierColor: const Color(0x99000000),
    pageBuilder: (c, _, _) {
      final p = Kit.of(context).p;
      Widget btn(String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(12)),
          child: Text(label, style: ts(14, w900, p.ink)),
        ),
      );
      return SafeArea(
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(18),
            constraints: const BoxConstraints(maxHeight: 520),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(head, style: ts(16, w900, p.ink)),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(r.problems.map((x) => '• $x').join('\n\n'), style: ts(13, w700, p.ink2)),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    btn('Copy details', () {
                      Clipboard.setData(ClipboardData(text: details));
                      toast(context, 'Details copied');
                    }),
                    const SizedBox(width: 10),
                    btn('Close', () => Navigator.of(c).pop()),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

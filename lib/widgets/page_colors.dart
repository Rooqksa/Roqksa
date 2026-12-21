import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/page_colors_service.dart';
import 'burgundy_theme.dart';
import 'roqksa_palette.dart';

class PageColorsScope extends InheritedWidget {
  const PageColorsScope({
    super.key,
    required this.settings,
    required this.ownerUid,
    required super.child,
  });

  final PageColors settings;
  final String? ownerUid;

  static PageColorsScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageColorsScope>();

  bool get isOwner =>
      ownerUid != null &&
      Firebase.apps.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == ownerUid;

  @override
  bool updateShouldNotify(PageColorsScope oldWidget) =>
      settings != oldWidget.settings || ownerUid != oldWidget.ownerUid;
}

class ThemedPageRoute<T> extends MaterialPageRoute<T> {
  ThemedPageRoute({
    required String page,
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog,
  }) : super(
            builder: (context) =>
                PageColorsFrame(page: page, child: builder(context)));
}

class PageColorsFrame extends StatefulWidget {
  const PageColorsFrame({super.key, required this.page, required this.child});

  final String page;
  final Widget child;

  @override
  State<PageColorsFrame> createState() => _PageColorsFrameState();
}

class _PageColorsFrameState extends State<PageColorsFrame> {
  Map<String, Color>? _draft;
  bool _all = false;
  bool _saving = false;
  String? _error;

  @override
  void didUpdateWidget(PageColorsFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      _draft = null;
      _all = false;
      _error = null;
    }
  }

  Future<void> _save({bool reset = false}) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final page = _all ? null : widget.page;
    try {
      await PageColors.save(page, reset ? null : _draft);
      if (mounted && (page == null || page == widget.page)) {
        setState(() => _draft = null);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر حفظ الألوان. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = PageColorsScope.of(context);
    final settings = scope?.settings ?? const PageColors();
    final current = settings.palette(widget.page);
    final owner = scope?.isOwner == true;
    final draft = owner ? _draft : null;
    final palette = draft == null
        ? current
        : RoqksaPalette(
            current.label,
            draft['background']!,
            draft['panel']!,
            draft['accent']!,
            text: draft['text'],
            chromeColor: draft['chrome'],
          );
    return RoqksaPaletteScope(
      palette: palette,
      child: Theme(
        data: BurgundyTheme.of(context, palette: palette),
        child: Column(
          children: [
            if (owner)
              Material(
                color: palette.chrome,
                child: SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                  _error = null;
                                  _all = false;
                                  _draft = draft == null
                                      ? PageColors.colors(current)
                                      : null;
                                }),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: palette.accent),
                        icon: const Icon(Icons.palette_outlined, size: 18),
                        label: const Text('ألوان الصفحة'),
                      ),
                    ),
                  ),
                ),
              ),
            if (draft != null)
              Flexible(
                flex: 2,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Material(
                    color: palette.panel,
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(12),
                      children: [
                        ListTile(
                          leading:
                              Icon(Icons.lock_outline, color: palette.accent),
                          title: Text('ألوان الصفحة',
                              style: TextStyle(color: palette.ink)),
                          subtitle: const Text('للمالك فقط'),
                        ),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                                value: false, label: Text('هذه الصفحة')),
                            ButtonSegment(
                                value: true, label: Text('كل الصفحات')),
                          ],
                          selected: {_all},
                          onSelectionChanged: _saving
                              ? null
                              : (selection) => setState(() {
                                    _all = selection.single;
                                    _draft = PageColors.colors(settings
                                        .palette(_all ? null : widget.page));
                                  }),
                        ),
                        if (_all)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                                'الحفظ يطبّق الألوان على كل الصفحات ويستبدل تخصيصاتها.'),
                          ),
                        for (final entry in PageColors.labels.entries)
                          ListTile(
                            dense: true,
                            enabled: !_saving,
                            leading: CircleAvatar(
                              radius: 13,
                              backgroundColor: draft[entry.key],
                            ),
                            title: Text(entry.value,
                                style: TextStyle(color: palette.ink)),
                            trailing: Text(
                              '#${(draft[entry.key]!.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(color: palette.ink),
                            ),
                            onTap: () async {
                              final color = await _chooseColor(
                                  context, draft[entry.key]!);
                              if (mounted && color != null && _draft == draft) {
                                setState(() => draft[entry.key] = color);
                              }
                            },
                          ),
                        if (_error != null) Text(_error!),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                                onPressed: _saving ? null : _save,
                                child: const Text('حفظ')),
                            OutlinedButton(
                              onPressed:
                                  _saving ? null : () => _save(reset: true),
                              child: const Text('استعادة الافتراضي'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
                key: const ValueKey('page-content'),
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: owner,
                  child: widget.child,
                )),
          ],
        ),
      ),
    );
  }
}

Future<Color?> _chooseColor(BuildContext context, Color current) {
  var value = (current.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0');
  const swatches = [
    Color(0xff0d1424),
    Color(0xff1b1c23),
    Color(0xff0a0f1f),
    Color(0xffffffff),
    Color(0xff22e6c8),
    Color(0xff661732),
    Color(0xff241644),
    Color(0xff16495d),
    Color(0xffe5bb68),
  ];
  return showDialog<Color>(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, refresh) {
      final parsed = RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)
          ? Color(0xff000000 | int.parse(value, radix: 16))
          : null;
      return AlertDialog(
        title: const Text('اختر اللون', textDirection: TextDirection.rtl),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 5,
                children: [
                  for (final color in swatches)
                    IconButton(
                      tooltip:
                          '#${color.toARGB32().toRadixString(16).substring(2)}',
                      onPressed: () => Navigator.pop(context, color),
                      icon: CircleAvatar(radius: 12, backgroundColor: color),
                    ),
                ],
              ),
              TextFormField(
                initialValue: value,
                textDirection: TextDirection.ltr,
                decoration:
                    const InputDecoration(labelText: 'HEX', prefixText: '#'),
                onChanged: (input) =>
                    refresh(() => value = input.trim().replaceFirst('#', '')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed:
                parsed == null ? null : () => Navigator.pop(context, parsed),
            child: const Text('اختيار'),
          ),
        ],
      );
    }),
  );
}

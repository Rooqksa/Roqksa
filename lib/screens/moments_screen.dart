// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/moment_media_native.dart'
    if (dart.library.js_interop) '../services/moment_media_web.dart';
import '../services/moment_service.dart';

class MomentsRail extends StatefulWidget {
  const MomentsRail({super.key});

  @override
  State<MomentsRail> createState() => _MomentsRailState();
}

class _MomentsRailState extends State<MomentsRail> {
  late final _uid = Firebase.apps.isEmpty
      ? null
      : FirebaseAuth.instance.currentUser?.uid;
  late final _service = switch (_uid) {
    final uid? => MomentService(uid),
    null => null,
  };
  late final _public = _service?.watch(public: true);
  late final _shared = _service?.watch(public: false);
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  void _compose() {
    if (_service case final service?) {
      Navigator.of(context).push(
        ThemedPageRoute<void>(page: 'MomentComposer',
          builder: (_) => _MomentComposer(service: service),
        ),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('سجّل الدخول لإضافة حالة.')));
    }
  }

  void _view(Moment moment) {
    Navigator.of(context).push(
      ThemedPageRoute<void>(page: 'MomentViewer',
        builder: (_) => _MomentViewer(moment: moment, service: _service!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Moment>>(
      stream: _public,
      builder: (context, public) => StreamBuilder<List<Moment>>(
        stream: _shared,
        builder: (context, shared) {
          final byId = {
            for (final moment in [...?public.data, ...?shared.data])
              if (!moment.expired && moment.createdAt != null)
                moment.id: moment,
          };
          final moments = byId.values.toList()
            ..sort((a, b) {
              final ownOrder = (b.owner == _uid ? 1 : 0).compareTo(
                a.owner == _uid ? 1 : 0,
              );
              return ownOrder == 0
                  ? b.createdAt!.compareTo(a.createdAt!)
                  : ownOrder;
            });
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'الحالات',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (moments.isNotEmpty)
                    TextButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        showDragHandle: true,
                        builder: (sheetContext) => ListView.builder(
                          itemCount: moments.length,
                          itemBuilder: (_, index) {
                            final moment = moments[index];
                            return ListTile(
                              leading: Icon(_iconFor(moment)),
                              title: Text(
                                moment.owner == _uid ? 'حالتي' : moment.name,
                              ),
                              onTap: () {
                                Navigator.pop(sheetContext);
                                _view(moment);
                              },
                            );
                          },
                        ),
                      ),
                      child: const Text('عرض الكل'),
                    ),
                ],
              ),
              const SizedBox(height: 9),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = ((constraints.maxWidth - 24) / 4)
                      .clamp(73.0, 124.0)
                      .toDouble();
                  return SizedBox(
                    height: width * 1.62,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: moments.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final moment = index == 0 ? null : moments[index - 1];
                        return SizedBox(
                          key: ValueKey(moment?.id),
                          width: width,
                          child: _MomentCover(
                            label: moment == null
                                ? 'أضف حالة'
                                : moment.owner == _uid
                                ? 'حالتي'
                                : moment.name,
                            icon: moment == null
                                ? Icons.add_rounded
                                : _iconFor(moment),
                            moment: moment,
                            service: _service,
                            onTap: moment == null
                                ? _compose
                                : () => _view(moment),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              if (public.hasError || shared.hasError)
                const Text('تعذّر تحميل بعض الحالات.'),
            ],
          );
        },
      ),
    );
  }

  IconData _iconFor(Moment moment) => moment.isVideo
      ? Icons.play_arrow_rounded
      : moment.isText
      ? Icons.short_text_rounded
      : Icons.image_outlined;
}

class _MomentCover extends StatefulWidget {
  const _MomentCover({
    required this.label,
    required this.icon,
    required this.moment,
    required this.service,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Moment? moment;
  final MomentService? service;
  final VoidCallback onTap;

  @override
  State<_MomentCover> createState() => _MomentCoverState();
}

class _MomentCoverState extends State<_MomentCover> {
  late Future<Uint8List?>? _poster = _loadPoster();

  Future<Uint8List?>? _loadPoster() {
    final moment = widget.moment;
    return moment == null ? null : widget.service?.loadPoster(moment);
  }

  @override
  void didUpdateWidget(covariant _MomentCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moment?.id != widget.moment?.id) _poster = _loadPoster();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final add = widget.moment == null;
    final isVideo = widget.moment?.isVideo == true;
    final corners = BorderRadius.circular(15);
    return FutureBuilder<Uint8List?>(
      future: _poster,
      builder: (context, snapshot) {
        final image = snapshot.data;
        return Material(
          color: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: corners,
            side: BorderSide(color: accent, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image != null)
                Image.memory(
                  image,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                )
              else
                ColoredBox(color: accent.withValues(alpha: add ? .06 : .16)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                    stops: [.38, 1],
                  ),
                ),
              ),
              if (image == null)
                Align(
                  alignment: const Alignment(0, -.10),
                  child: Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .10),
                      shape: BoxShape.circle,
                      border: Border.all(color: accent),
                    ),
                    child: Icon(widget.icon, color: accent, size: 23),
                  ),
                ),
              if (image != null && isVideo)
                const PositionedDirectional(
                  start: 7,
                  top: 7,
                  child: Icon(
                    Icons.play_circle_outline_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              PositionedDirectional(
                bottom: 9,
                start: 4,
                end: 4,
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(borderRadius: corners, onTap: widget.onTap),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MomentComposer extends StatefulWidget {
  const _MomentComposer({required this.service});
  final MomentService service;

  @override
  State<_MomentComposer> createState() => _MomentComposerState();
}

class _MomentComposerState extends State<_MomentComposer> {
  final _text = TextEditingController();
  MomentAudience _audience = MomentAudience.friends;
  final _selected = <String>{};
  Future<Map<String, String>>? _friends;
  String? _name;
  String? _type;
  Uint8List? _bytes;
  String? _error;
  bool _busy = false;
  bool _publicationPending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(
            label: 'صور وفيديو',
            extensions: MomentService.mediaTypes.keys.toList(),
            mimeTypes: MomentService.mediaTypes.values.toSet().toList(),
            uniformTypeIdentifiers: const ['public.image', 'public.movie'],
          ),
        ],
      );
      if (file == null) return;
      final extension = file.name.split('.').last.toLowerCase();
      final type = MomentService.mediaTypes[extension];
      if (type == null)
        throw const FormatException(
          'اختر صورة JPG أو PNG أو WebP، أو فيديو MP4 أو MOV.',
        );
      final length = await file.length();
      if (length <= 0 || length > MomentService.maxBytes) {
        throw const FormatException('اختر ملفًا بحجم ٦ ميغابايت أو أقل.');
      }
      final bytes = await file.readAsBytes();
      if (mounted)
        setState(() {
          _bytes = bytes;
          _type = type;
          _name = file.name;
          _text.clear();
        });
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر فتح الملف.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    final text = _text.text.trim();
    if (_busy || _publicationPending || (_bytes == null && text.isEmpty))
      return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final viewers = switch (_audience) {
        MomentAudience.everyone => <String>{},
        MomentAudience.friends =>
          (await widget.service.loadFriends()).keys.toSet(),
        MomentAudience.selected => _selected.toSet(),
      };
      if (_audience == MomentAudience.selected && viewers.isEmpty) {
        throw const FormatException('حدّد صديقًا واحدًا على الأقل.');
      }
      if (viewers.length >= 500) {
        throw const FormatException('حدّد أقل من ٥٠٠ مستلِم لهذه الحالة.');
      }
      await widget.service
          .publish(
            audience: _audience,
            viewers: viewers,
            mediaType: _type ?? 'text/plain',
            bytes: _bytes ?? MomentService.textBytes(text),
          )
          .timeout(const Duration(seconds: 40));
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on TimeoutException {
      if (mounted)
        setState(() {
          _publicationPending = true;
          _error = 'لم يتأكد النشر بعد. ارجع إلى الحالات للتحقق قبل المحاولة مرة أخرى.';
        });
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر نشر الحالة. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('حالة جديدة'),
        actions: [
          TextButton(
            onPressed:
                _busy ||
                    _publicationPending ||
                    (_bytes == null && _text.text.trim().isEmpty)
                ? null
                : _publish,
            child: const Text('نشر'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.perm_media_outlined),
            label: Text(_name ?? 'إضافة صورة أو فيديو'),
          ),
          if (_bytes case final bytes?)
            if (_type?.startsWith('image/') == true)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Image.memory(bytes, fit: BoxFit.contain, height: 170),
              )
            else
              const ListTile(
                leading: Icon(Icons.video_file_outlined),
                title: Text('فيديو جاهز للنشر'),
              ),
          if (_bytes == null)
            TextField(
              controller: _text,
              enabled: !_busy,
              maxLength: 180,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'اكتب حالة نصية'),
            )
          else
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _bytes = null;
                      _type = null;
                      _name = null;
                    }),
              child: const Text('إزالة الملف'),
            ),
          const SizedBox(height: 14),
          const Text('من يمكنه رؤيتها؟'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final audience in MomentAudience.values)
                ChoiceChip(
                  label: Text(audience.label),
                  selected: audience == _audience,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() {
                          _audience = audience;
                          if (audience == MomentAudience.selected) {
                            _friends ??= widget.service.loadFriends();
                          }
                        }),
                ),
            ],
          ),
          if (_audience == MomentAudience.selected)
            FutureBuilder<Map<String, String>>(
              future: _friends,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () =>
                        setState(() => _friends = widget.service.loadFriends()),
                    child: const Text('تعذّر تحميل الأصدقاء. أعد المحاولة'),
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                if (snapshot.data!.isEmpty)
                  return const Text('ما عندك أصدقاء لتحديدهم.');
                return Column(
                  children: [
                    for (final friend in snapshot.data!.entries)
                      CheckboxListTile(
                        title: Text(friend.value),
                        value: _selected.contains(friend.key),
                        onChanged: _busy
                            ? null
                            : (checked) => setState(() {
                                if (checked == true) {
                                  _selected.add(friend.key);
                                } else {
                                  _selected.remove(friend.key);
                                }
                              }),
                      ),
                  ],
                );
              },
            ),
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _MomentViewer extends StatefulWidget {
  const _MomentViewer({required this.moment, required this.service});
  final Moment moment;
  final MomentService service;

  @override
  State<_MomentViewer> createState() => _MomentViewerState();
}

class _MomentViewerState extends State<_MomentViewer> {
  Uint8List? _bytes;
  MomentVideo? _video;
  Timer? _expiration;
  String? _error;

  @override
  void initState() {
    super.initState();
    final remaining = widget.moment.expiresAt?.difference(DateTime.now());
    if (remaining != null) _expiration = Timer(remaining, _expire);
    unawaited(_load());
  }

  Future<void> _load() async {
    MomentVideo? pendingVideo;
    try {
      final moment = widget.moment;
      final bytes = await widget.service
          .load(moment)
          .timeout(const Duration(seconds: 25));
      if (!mounted || moment.expired) return;
      if (moment.isVideo) {
        pendingVideo = await openMomentVideo(bytes, moment.mediaType);
        await pendingVideo.player.initialize();
        if (!mounted || moment.expired) return;
        await pendingVideo.player.setLooping(true);
      }
      if (!mounted || moment.expired) return;
      setState(() {
        _bytes = bytes;
        _video = pendingVideo;
      });
      pendingVideo = null;
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر فتح الحالة أو انتهت مدتها.');
    } finally {
      await pendingVideo?.dispose();
    }
  }

  void _expire() {
    final video = _video;
    setState(() {
      _video = null;
      _bytes = null;
      _error = 'انتهت مدة عرض الحالة.';
    });
    if (video != null) unawaited(video.dispose());
  }

  @override
  void dispose() {
    _expiration?.cancel();
    final video = _video;
    if (video != null) unawaited(video.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moment = widget.moment;
    final bytes = _bytes;
    final video = _video;
    final extension = MomentService.mediaTypes.entries
        .firstWhere(
          (entry) => entry.value == moment.mediaType,
          orElse: () => const MapEntry('txt', 'text/plain'),
        )
        .key;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(moment.name),
        actions: [
          if (kIsWeb &&
              bytes != null &&
              !moment.isText &&
              !moment.expired &&
              moment.owner == widget.service.uid)
            IconButton(
              tooltip: 'تنزيل حالتي',
              onPressed: () => downloadMoment(
                bytes,
                moment.mediaType,
                'moment-${moment.id}.$extension',
              ),
              icon: const Icon(Icons.download_rounded),
            ),
        ],
      ),
      body: Center(
        child: switch ((_error, bytes, video)) {
          (final error?, _, _) => Text(
            error,
            style: const TextStyle(color: Colors.white),
          ),
          (_, null, _) => const CircularProgressIndicator(),
          (_, _, final video?) => ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: video.player,
            builder: (_, value, __) => Stack(
              alignment: Alignment.center,
              children: [
                AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: VideoPlayer(video.player),
                ),
                Positioned(
                  bottom: 12,
                  child: IconButton.filledTonal(
                    tooltip: value.isPlaying ? 'إيقاف مؤقت' : 'تشغيل الفيديو',
                    onPressed: value.isPlaying
                        ? video.player.pause
                        : video.player.play,
                    icon: Icon(
                      value.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                  ),
                ),
              ],
            ),
          ),
          (_, final data?, _) =>
            moment.isText
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      utf8.decode(data, allowMalformed: true),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 24),
                    ),
                  )
                : Image.memory(
                    data,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text(
                      'تعذّر عرض الصورة.',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
        },
      ),
    );
  }
}

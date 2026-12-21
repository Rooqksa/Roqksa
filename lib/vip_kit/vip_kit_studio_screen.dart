// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../widgets/royal_vip_room_entry.dart';
import 'vip_kit_art.dart';
import 'vip_kit_clip.dart';
import 'vip_kit_collection.dart';
import 'vip_kit_design.dart';
import 'vip_kit_stage.dart';

class VipKitStudioScreen extends StatefulWidget {
  const VipKitStudioScreen({super.key});

  @override
  State<VipKitStudioScreen> createState() => _VipKitStudioScreenState();
}

class _VipKitStudioScreenState extends State<VipKitStudioScreen>
    with TickerProviderStateMixin {
  static const _background = Color(0xFF100D16);
  static const _surface = Color(0xFF191420);
  static const _ivory = Color(0xFFFFF3E5);
  static const _muted = Color(0xFFC7BACB);
  static const _pngHeader = [137, 80, 78, 71, 13, 10, 26, 10];
  static const _draftPrefix = 'vip_kit_studio.draft.';
  static const _sampleClip = 'assets/royal-vip/studio/gold-studio-sample.mp4';
  static const _nameKey = 'vip_kit_studio.member_name';
  final _memberName = TextEditingController(text: 'نواف');
  VipKitCollection? get _activeCollection =>
      VipKitCollection.forLevel(_selected);
  String get _previewName =>
      _memberName.text.trim().isEmpty ? 'نواف' : _memberName.text.trim();
  final _designs = List.generate(
      VipKitDesign.names.length, (index) => VipKitDesign.preset(index + 1));
  late final AnimationController _motion = AnimationController(vsync: this);
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2350),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && _item == VipStageItem.entry) {
        final video = _video;
        if (video != null) unawaited(video.pause());
      }
    });
  final _levels = ScrollController();
  final _clips = <int, XFile>{};
  final _surfaceScroll = ScrollController();
  final _editorKey = GlobalKey();
  VideoPlayerController? _video;
  RoyalVipArrival? _studioVipArrival;
  int _studioArrivalId = 0;
  int _clipRequest = 0;
  bool _clipBusy = false;
  bool _showEditor = false;
  bool _mutedVideo = true;
  VipStageItem _item = VipStageItem.crest;
  int _selected = 18;
  int _customLevel = 8;
  bool _ready = false;
  bool _importing = false;
  bool _saving = false;
  bool? _reduceMotion;

  VipKitDesign get _design => _designs[_selected - 1];

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced != _reduceMotion) {
      _reduceMotion = reduced;
      _animate();
    }
  }

  void _animate() {
    _motion.stop();
    if (_reduceMotion == true) return;
    _motion.repeat(
      period: Duration(milliseconds: (3600 / _design.speed).round()),
    );
  }

  Future<void> _restore() async {
    final original = List<VipKitDesign>.of(_designs);
    try {
      final preferences = await SharedPreferences.getInstance();
      for (var index = 0; index < original.length; index++) {
        final saved = preferences.getString('$_draftPrefix${index + 1}');
        if (saved == null) continue;
        try {
          original[index] = VipKitDesign.restore(index + 1, saved);
        } on Object {
          // A damaged draft can be recreated from its preset.
        }
      }
      if (!mounted) return;
      setState(() {
        _designs.setAll(0, original);
        _memberName.text = preferences.getString(_nameKey) ?? 'نواف';
      });
    } catch (_) {
      if (mounted) _message('تعذّر تحميل المسودات المحفوظة.');
    } finally {
      if (mounted) {
        setState(() => _ready = true);
        _animate();
        unawaited(_openClip(_selected, _clips[_selected]));
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToLevel(animate: false);
        });
      }
    }
  }

  void _select(int value, {bool scroll = false}) {
    if (_selected == value) return;
    _entrance.reset();
    setState(() {
      _selected = value;
      if (value <= 17) _customLevel = value;
      _studioVipArrival = null;
      if (VipKitCollection.forLevel(value) == null &&
          _item.index >= VipStageItem.nameplate.index)
        _item = VipStageItem.crest;
    });
    unawaited(_openClip(value, _clips[value]));
    _animate();
    if (scroll) _scrollToLevel();
  }

  void _scrollToLevel({bool animate = true}) {
    if (!_levels.hasClients) return;
    final offset =
        ((_selected - 1) * 65 - (_levels.position.viewportDimension - 65) / 2)
            .clamp(0.0, _levels.position.maxScrollExtent);
    if (animate) {
      _levels.animateTo(
        offset,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOut,
      );
    } else {
      _levels.jumpTo(offset);
    }
  }

  void _update(VipKitDesign design) {
    final restart = _design.speed != design.speed;
    setState(() => _designs[design.level - 1] = design);
    if (restart) _animate();
  }

  Future<void> _save() async {
    final design = _design;
    final name = _previewName;
    setState(() => _saving = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        '$_draftPrefix${design.level}',
        design.encode(),
      );
      final savedName = await preferences.setString(_nameKey, name);
      if (!saved || !savedName) throw StateError('draft');
      if (mounted) _message('حُفظ طقم VIP ${design.level} على هذا الجهاز.');
    } catch (_) {
      if (mounted) _message('تعذّر حفظ الطقم. تحقق من مساحة التخزين المتاحة.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _import() async {
    final level = _selected;
    setState(() => _importing = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      if (await file.length() > 8 * 1024 * 1024) {
        if (mounted) _message('اختر صورة PNG أصغر من ٨ ميغابايت.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.length < _pngHeader.length ||
          Iterable<int>.generate(_pngHeader.length)
              .any((index) => bytes[index] != _pngHeader[index])) {
        if (mounted) _message('اختر صورة PNG بخلفية شفافة.');
        return;
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (descriptor.width > 4096 || descriptor.height > 4096) {
            if (mounted) _message('الحد الأقصى لأبعاد الصورة ٤٠٩٦ بكسل.');
            return;
          }
          final codec = await descriptor.instantiateCodec(
            targetWidth:
                descriptor.width >= descriptor.height && descriptor.width > 512
                    ? 512
                    : null,
            targetHeight:
                descriptor.height > descriptor.width && descriptor.height > 512
                    ? 512
                    : null,
          );
          try {
            final frame = await codec.getNextFrame();
            try {
              final png = await frame.image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              if (png == null) throw StateError('png');
              if (mounted) {
                final previous = _designs[level - 1];
                setState(
                  () => _designs[level - 1] = previous.copyWith(
                    image: png.buffer.asUint8List(),
                  ),
                );
              }
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      if (mounted) _message('تعذّر فتح الصورة. اختر ملف PNG صالحًا.');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _pickClip() async {
    final level = _selected;
    setState(() => _clipBusy = true);
    try {
      final clip = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (!mounted || clip == null || level != _selected) return;
      if (await clip.length() > 64 * 1024 * 1024) {
        if (mounted) _message('اختر مقطعًا أقل من ٦٤ ميغابايت.');
        return;
      }
      if (!mounted || level != _selected) return;
      setState(() => _item = VipStageItem.crest);
      await _openClip(level, clip, remember: true);
    } catch (_) {
      if (mounted) _message('تعذّر فتح المقطع. جرّب فيديو MP4.');
    } finally {
      if (mounted) setState(() => _clipBusy = false);
    }
  }

  Future<void> _openClip(
    int level,
    XFile? clip, {
    bool remember = false,
  }) async {
    final request = ++_clipRequest;
    final useSample = clip == null && _activeCollection != null;
    if (!remember) {
      final old = _video;
      if (mounted) setState(() => _video = null);
      if (old != null) await old.dispose();
    }
    if ((!useSample && clip == null) || !mounted || request != _clipRequest)
      return;
    VideoPlayerController? candidate;
    try {
      final next = candidate = useSample
          ? VideoPlayerController.asset(_sampleClip)
          : openVipClip(clip!);
      await next.initialize();
      await next.setLooping(true);
      await next.setVolume(_mutedVideo ? 0 : 1);
      if (!mounted || request != _clipRequest || level != _selected) return;
      if (_item == VipStageItem.crest) {
        try {
          await next.play();
        } catch (_) {
          // Keep the player visible when the browser requires a play gesture.
        }
      }
      if (!mounted || request != _clipRequest || level != _selected) return;
      final old = _video;
      setState(() {
        _video = next;
        if (remember && clip != null) _clips[level] = clip;
      });
      candidate = null;
      if (old != null) await old.dispose();
    } catch (_) {
      if (mounted && request == _clipRequest) {
        _message('تعذّر تشغيل المقطع. جرّب MP4 بترميز H.264.');
      }
    } finally {
      if (candidate != null) await candidate.dispose();
    }
  }

  void _selectItem(VipStageItem item) {
    if (_item == item) return;
    _entrance.reset();
    setState(() {
      _item = item;
      _studioVipArrival = null;
    });
    final video = _video;
    if (video == null) return;
    unawaited(item == VipStageItem.crest ? video.play() : video.pause());
  }

  Future<void> _playEntrance() async {
    if (_activeCollection case final kit?) {
      final selectedClip = _clips[_selected];
      setState(
        () => _studioVipArrival = RoyalVipArrival(
          id: 'studio-${++_studioArrivalId}',
          memberName: _previewName,
          collection: kit,
          allowRemote: false,
          createVideo:
              selectedClip == null ? null : () => openVipClip(selectedClip),
        ),
      );
      return;
    }
    final video = _video;
    if (video != null) {
      await video.seekTo(Duration.zero);
      if (!mounted || video != _video || _item != VipStageItem.entry) return;
      await video.play();
      if (!mounted || video != _video || _item != VipStageItem.entry) return;
    }
    _entrance.duration = video == null
        ? const Duration(milliseconds: 2350)
        : Duration(
            milliseconds: video.value.duration.inMilliseconds.clamp(
              2400,
              60000,
            ),
          );
    unawaited(_entrance.forward(from: 0));
  }

  Widget _entranceClip() {
    final clip = _clipView();
    if (clip == null) return const SizedBox.shrink();
    final kit = _activeCollection;
    if (kit != null) {
      final height = MediaQuery.sizeOf(context).height * .59;
      return SizedBox(
        height: height.clamp(180.0, 520.0),
        child: VipCinematicFrame(collection: kit, child: clip),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(aspectRatio: 1.15, child: clip),
    );
  }

  Widget? _clipView({bool audio = false}) {
    final video = _video;
    if (video == null || !video.value.isInitialized) return null;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        Center(
          child: AspectRatio(
            aspectRatio: video.value.aspectRatio,
            child: VideoPlayer(video),
          ),
        ),
        if (audio)
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: video,
            builder: (context, playback, _) => playback.isPlaying
                ? const SizedBox.shrink()
                : Center(
                    child: IconButton.filledTonal(
                      tooltip: 'تشغيل المشهد',
                      onPressed: () => unawaited(video.play()),
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                  ),
          ),
        if (audio)
          Positioned(
            bottom: 2,
            right: 2,
            child: IconButton(
              tooltip: _mutedVideo ? 'تشغيل صوت المقطع' : 'كتم صوت المقطع',
              onPressed: () {
                setState(() => _mutedVideo = !_mutedVideo);
                unawaited(video.setVolume(_mutedVideo ? 0 : 1));
              },
              icon: Icon(
                _mutedVideo
                    ? Icons.volume_off_outlined
                    : Icons.volume_up_outlined,
              ),
            ),
          ),
      ],
    );
  }

  void _message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  void dispose() {
    ++_clipRequest;
    final video = _video;
    if (video != null) unawaited(video.dispose());
    _memberName.dispose();
    _surfaceScroll.dispose();
    _levels.dispose();
    _motion.dispose();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = _design;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: Theme.of(context).copyWith(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.dark(
            primary: design.metal.metal,
            surface: _surface,
          ),
          textTheme: ThemeData.dark().textTheme.apply(
                fontFamily: 'Tajawal',
                bodyColor: _ivory,
                displayColor: _ivory,
              ),
        ),
        child: Scaffold(
          backgroundColor: _background,
          appBar: AppBar(
            title: const Text('أطقم همس الخليج الملكية'),
            backgroundColor: _background,
            foregroundColor: _ivory,
            actions: [
              IconButton(
                tooltip: 'حفظ الطقم',
                onPressed: _ready && !_saving ? _save : null,
                icon: const Icon(Icons.bookmark_add_outlined),
              ),
            ],
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (!_ready)
                const Center(child: CircularProgressIndicator())
              else
                LayoutBuilder(
                  builder: (context, bounds) {
                    return SingleChildScrollView(
                      controller: _surfaceScroll,
                      padding: const EdgeInsets.fromLTRB(16, 7, 16, 28),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _levelRail(design),
                              _collectionSelector(),
                              const SizedBox(height: 10),
                              VipKitStage(
                                design: design,
                                collection: _activeCollection,
                                memberName: _previewName,
                                motion: _motion,
                                item: _item,
                                avatar: _avatar(design),
                                select: _selectItem,
                                upload: _clipBusy ? null : _pickClip,
                                enter: _playEntrance,
                                clip: _item == VipStageItem.crest
                                    ? _clipView(audio: true)
                                    : null,
                                removeClip: _clips.containsKey(_selected)
                                    ? () {
                                        _clips.remove(_selected);
                                        unawaited(_openClip(_selected, null));
                                      }
                                    : null,
                              ),
                              if (_activeCollection != null &&
                                  _item == VipStageItem.nameplate)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: TextField(
                                    key: const ValueKey('vip-collection-name'),
                                    controller: _memberName,
                                    maxLength: 22,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      labelText: 'الاسم على الفقاعة والدخولية',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                              TextButton.icon(
                                key: const ValueKey('vip-open-customization'),
                                onPressed: () {
                                  setState(() => _showEditor = !_showEditor);
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    final editor = _editorKey.currentContext;
                                    if (mounted && editor != null) {
                                      Scrollable.ensureVisible(
                                        editor,
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                      );
                                    }
                                  });
                                },
                                icon: const Icon(Icons.tune_rounded),
                                label: Text(
                                  _showEditor ? 'إخفاء التخصيص' : 'تخصيص الطقم',
                                ),
                              ),
                              if (_showEditor)
                                KeyedSubtree(
                                  key: _editorKey,
                                  child: _editor(design),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              Positioned.fill(
                child: RoyalVipRoomEntry(
                  arrival: _studioVipArrival,
                  sound: true,
                  enabled:
                      _activeCollection != null && _item == VipStageItem.entry,
                ),
              ),
              AnimatedBuilder(
                animation: _entrance,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_item == VipStageItem.entry && _video != null)
                            _entranceClip(),
                          if (_activeCollection case final kit?)
                            VipCollectionLettering(
                              collection: kit,
                              motion: _motion,
                              part: 'entry',
                              title: 'دخل $_previewName إلى الغرفة',
                            )
                          else
                            VipKitStrip(
                              design: design,
                              motion: _motion,
                              entrance: true,
                              title: 'دخل ${design.name} إلى الغرفة',
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                builder: (context, child) {
                  final time = _entrance.value;
                  if (!_entrance.isAnimating || time >= 1)
                    return const SizedBox.shrink();
                  final duration = _entrance.duration!.inMilliseconds;
                  final appear = Curves.easeOutCubic.transform(
                    (time * duration / 360).clamp(0, 1),
                  );
                  final fade = ((1 - time) * duration / 270).clamp(0.0, 1.0);
                  return IgnorePointer(
                    child: ColoredBox(
                      color: Colors.black.withValues(
                        alpha: .48 * appear * fade,
                      ),
                      child: Opacity(
                        opacity: appear * fade,
                        child: FractionalTranslation(
                          translation: Offset(
                            _reduceMotion == true ? 0 : 1 - appear,
                            0,
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _collectionSelector() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          for (final kit in VipKitCollection.values)
            ChoiceChip(
              key: ValueKey('vip-collection-${kit.name}'),
              label: Text(kit.label),
              avatar: CircleAvatar(radius: 6, backgroundColor: kit.metal.glow),
              selected: _activeCollection == kit,
              selectedColor: kit.metal.shade,
              labelStyle: TextStyle(
                color: _activeCollection == kit ? kit.metal.metal : _ivory,
                fontWeight: _activeCollection == kit
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
              showCheckmark: false,
              onSelected: (_) => _select(kit.level, scroll: true),
            ),
          ChoiceChip(
            key: const ValueKey('vip-collection-custom'),
            label: const Text('تصميمي'),
            selected: _activeCollection == null,
            showCheckmark: false,
            onSelected: (_) => _select(_customLevel, scroll: true),
          ),
        ],
      );

  Widget _levelRail(VipKitDesign design) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'مستويات VIP',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
              Text(
                _activeCollection?.label ?? design.name,
                style: TextStyle(
                  color: (_activeCollection?.metal ?? design.metal).metal,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: 43,
            child: ListView.builder(
              controller: _levels,
              scrollDirection: Axis.horizontal,
              itemExtent: 65,
              itemCount: VipKitDesign.names.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsetsDirectional.only(end: 7),
                child: ChoiceChip(
                  key: ValueKey('vip-level-${index + 1}'),
                  label: Text('${index + 1}'),
                  showCheckmark: false,
                  selected: index + 1 == _selected,
                  selectedColor: design.metal.metal.withValues(alpha: .25),
                  onSelected: (_) => _select(index + 1),
                ),
              ),
            ),
          ),
        ],
      );

  Widget _avatar(VipKitDesign design, {bool mic = false}) => Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/royal-vip/studio/preview-avatar.webp',
            fit: BoxFit.cover,
          ),
          if (mic)
            Positioned(
              bottom: 6,
              left: 0,
              right: 0,
              child: Icon(
                Icons.mic_rounded,
                color: design.metal.metal,
                size: 16,
                shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
              ),
            ),
        ],
      );

  Widget _editor(VipKitDesign design) => DecoratedBox(
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF3C3047)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'الكائن الأسطوري',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 88,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final creature in VipCreature.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: InkWell(
                          key: ValueKey('vip-creature-${creature.name}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _update(
                            _design.copyWith(
                                creature: creature, clearImage: true),
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 91,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: _background,
                              border: Border.all(
                                color: design.image == null &&
                                        design.creature == creature
                                    ? design.metal.metal
                                    : const Color(0xFF3C3047),
                              ),
                            ),
                            child: Column(
                              children: [
                                Expanded(
                                  child: VipMascot(
                                    design.copyWith(
                                      creature: creature,
                                      clearImage: true,
                                    ),
                                  ),
                                ),
                                Text(
                                  creature.label,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 6,
                children: [
                  TextButton.icon(
                    onPressed: _importing ? null : _import,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      _importing ? 'جارٍ الاستيراد…' : 'استيراد صورة PNG',
                    ),
                  ),
                  if (design.image != null)
                    TextButton(
                      onPressed: () =>
                          _update(_design.copyWith(clearImage: true)),
                      child: const Text('إزالة الصورة'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'المعادن والألوان',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 5),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final metal in VipMetal.values)
                    ChoiceChip(
                      key: ValueKey('vip-metal-${metal.name}'),
                      avatar:
                          CircleAvatar(backgroundColor: metal.glow, radius: 7),
                      label: Text(metal.label),
                      labelStyle: const TextStyle(fontSize: 12),
                      showCheckmark: false,
                      selected: design.metal == metal,
                      onSelected: (_) =>
                          _update(_design.copyWith(metal: metal)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _slider(
                'حجم الكائن',
                design.size,
                .65,
                1.4,
                '${(design.size * 100).round()}٪',
                (value) => _update(_design.copyWith(size: value)),
              ),
              _slider(
                'كثافة الشرر',
                design.sparks,
                0,
                1,
                '${(design.sparks * 100).round()}٪',
                (value) => _update(_design.copyWith(sparks: value)),
              ),
              _slider(
                'سرعة اللمعة',
                design.speed,
                .35,
                2.5,
                '${design.speed.toStringAsFixed(2)}×',
                (value) => _update(_design.copyWith(speed: value)),
              ),
              _slider(
                'مستوى VIP',
                _selected.toDouble(),
                1,
                VipKitDesign.names.length.toDouble(),
                '$_selected',
                (value) => _select(value.round(), scroll: true),
                divisions: VipKitDesign.names.length - 1,
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ الطقم'),
              ),
            ],
          ),
        ),
      );

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    String display,
    ValueChanged<double> changed, {
    int? divisions,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text(display, style: const TextStyle(color: _muted)),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: display,
            onChanged: changed,
            semanticFormatterCallback: (value) => '$label $display',
          ),
        ],
      );
}

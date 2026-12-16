import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class RoomGiftWebVideo extends StatefulWidget {
  const RoomGiftWebVideo({
    super.key,
    required this.asset,
    required this.poster,
    required this.sound,
    required this.onPlaying,
    required this.onEnded,
  });

  final String asset;
  final String poster;
  final bool sound;
  final VoidCallback onPlaying;
  final VoidCallback onEnded;

  @override
  State<RoomGiftWebVideo> createState() => _RoomGiftWebVideoState();
}

class _RoomGiftWebVideoState extends State<RoomGiftWebVideo> {
  web.HTMLVideoElement? _video;
  late final _playing = ((web.Event _) {
    if (mounted) widget.onPlaying();
  }).toJS;
  late final _ended = ((web.Event _) {
    if (mounted) widget.onEnded();
  }).toJS;

  String _assetUrl(String asset) =>
      Uri.parse(web.document.baseURI).resolve('assets/$asset').toString();

  void _attach(Object element) {
    if (!mounted || _video != null) return;

    // Keep the clipping and media bounds together in the browser's layer.
    final host = element as web.HTMLDivElement
      ..dir = 'ltr'
      ..style.cssText =
          'position:relative;display:block;width:100%;height:100%;'
          'overflow:hidden;border-radius:12px;background:#24181e;'
          'pointer-events:none';

    final video = web.HTMLVideoElement()
      ..muted = !widget.sound
      ..defaultMuted = !widget.sound
      ..volume = .65
      ..preload = 'metadata'
      ..poster = _assetUrl(widget.poster)
      ..setAttribute('playsinline', '')
      ..style.cssText =
          'position:absolute;top:0;left:0;width:100%;height:100%;'
          'display:block;object-fit:contain;object-position:center;'
          'border-radius:12px;pointer-events:none'
      ..addEventListener('playing', _playing)
      ..addEventListener('ended', _ended);
    _video = video;
    host.appendChild(video);
    video.src = _assetUrl(widget.asset);
    unawaited(_play(video));
  }

  Future<void> _play(web.HTMLVideoElement video) async {
    try {
      await video.play().toDart;
    } catch (_) {
      // The browser retains the poster if it declines autoplay.
    }
  }

  @override
  void didUpdateWidget(RoomGiftWebVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound == widget.sound || _video == null) return;
    final video = _video!..muted = !widget.sound;
    if (video.paused && !video.ended) unawaited(_play(video));
  }

  @override
  void dispose() {
    _video
      ?..removeEventListener('playing', _playing)
      ..removeEventListener('ended', _ended)
      ..pause()
      ..removeAttribute('src')
      ..load()
      ..remove();
    _video = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HtmlElementView.fromTagName(tagName: 'div', onElementCreated: _attach);
}

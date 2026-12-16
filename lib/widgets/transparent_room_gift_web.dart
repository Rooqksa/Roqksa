// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:html' as html;

import 'package:flutter/material.dart';

class TransparentRoomGift extends StatefulWidget {
  const TransparentRoomGift({
    super.key,
    required this.asset,
    required this.sound,
    required this.posterAsset,
    required this.label,
    required this.onEnded,
  });

  final String asset;
  final bool sound;
  final String? posterAsset;
  final String label;
  final VoidCallback onEnded;

  @override
  State<TransparentRoomGift> createState() => _TransparentRoomGiftState();
}

class _TransparentRoomGiftState extends State<TransparentRoomGift> {
  final _video = html.VideoElement()
    ..muted = true
    ..volume = .65
    ..preload = 'auto'
    ..setAttribute('playsinline', '');
  final _subscriptions = <StreamSubscription<html.Event>>[];
  html.CanvasElement? _canvas;
  html.CanvasRenderingContext2D? _source;
  html.ImageData? _output;
  int? _raf;
  num _lastFrameAt = -100;
  bool _ready = false;
  bool _hasSound = false;
  bool _stopped = false;

  void _attach(Object element) {
    if (!mounted || _canvas != null) return;
    _canvas = element as html.CanvasElement
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.filter = 'drop-shadow(0 2px 4px #150b0ebb)'
      ..style.pointerEvents = 'none';
    _subscriptions.addAll([
      _video.onLoadedMetadata.listen((_) => unawaited(_start())),
      _video.onEnded.listen((_) => widget.onEnded()),
      _video.onError.listen((_) => _stop()),
    ]);
    _video.src = Uri.parse(html.document.baseUri!)
        .resolve('assets/${widget.asset}')
        .toString();
  }

  Future<void> _start() async {
    final width = _video.videoWidth;
    final height = _video.videoHeight;
    if (_stopped ||
        width < 2 ||
        width.isOdd ||
        height == 0 ||
        !_video.duration.isFinite ||
        _video.duration <= 0) {
      return;
    }
    final canvas = _canvas!;
    canvas.width = width ~/ 2;
    canvas.height = height;
    _source = html.CanvasElement(width: width, height: height).context2D;
    _output = canvas.context2D.createImageData(width ~/ 2, height);
    try {
      await _video.play();
      if (mounted && !_stopped) {
        _raf = html.window.requestAnimationFrame(_draw);
      }
    } catch (_) {
      _stop();
    }
  }

  void _draw(num now) {
    _raf = null;
    if (!mounted || _stopped) return;
    if (now - _lastFrameAt >= 38 && _video.readyState >= 2) {
      final source = _source!;
      final output = _output!;
      final width = output.width;
      final height = output.height;
      try {
        source.drawImage(_video, 0, 0);
        final pixels = source.getImageData(0, 0, width * 2, height).data;
        final rgba = output.data;
        // The left half is color. The matching grayscale pixel on the right
        // half supplies opacity, including on browsers that drop WebM alpha.
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            final destination = (y * width + x) * 4;
            final color = (y * width * 2 + x) * 4;
            final alpha = pixels[color + width * 4];
            rgba[destination] = pixels[color];
            rgba[destination + 1] = pixels[color + 1];
            rgba[destination + 2] = pixels[color + 2];
            rgba[destination + 3] = alpha < 9
                ? 0
                : alpha > 246
                ? 255
                : alpha;
          }
        }
        _canvas!.context2D.putImageData(output, 0, 0);
        _lastFrameAt = now;
        if (!_ready) setState(() => _ready = true);
      } catch (_) {
        _stop();
        return;
      }
    }
    _raf = html.window.requestAnimationFrame(_draw);
  }

  void _toggleSound() {
    setState(() => _hasSound = !_hasSound);
    _video.muted = !widget.sound || !_hasSound;
    if (_video.paused && !_stopped)
      unawaited(_video.play().catchError((Object _) {}));
  }

  @override
  void didUpdateWidget(covariant TransparentRoomGift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound != widget.sound) {
      _video.muted = !widget.sound || !_hasSound;
    }
  }

  void _stop({bool repaint = true}) {
    if (_stopped) return;
    _stopped = true;
    if (_raf case final id?) html.window.cancelAnimationFrame(id);
    _video.pause();
    if (_canvas case final canvas?) {
      canvas.context2D.clearRect(0, 0, canvas.width!, canvas.height!);
    }
    if (repaint && mounted && _ready) setState(() => _ready = false);
  }

  @override
  void dispose() {
    _stop(repaint: false);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _video
      ..removeAttribute('src')
      ..load();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: AspectRatio(
          aspectRatio: 320 / 266,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!_ready)
                if (widget.posterAsset case final poster?)
                  Image.asset(poster, fit: BoxFit.contain),
              IgnorePointer(
                child: HtmlElementView.fromTagName(
                  tagName: 'canvas',
                  onElementCreated: _attach,
                ),
              ),
            ],
          ),
        ),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xF0221520),
                border: Border.all(color: const Color(0xFFC98F64)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                child: Text(
                  widget.label,
                  textDirection: TextDirection.rtl,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFFEBD9),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          if (_ready && widget.sound)
            IconButton(
              tooltip: _hasSound ? 'كتم الشيلة' : 'تشغيل الشيلة',
              icon: Icon(_hasSound ? Icons.volume_up : Icons.volume_off),
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              color: const Color(0xFFFFB78D),
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xF0221520),
              ),
              onPressed: _toggleSound,
            ),
        ],
      ),
    ],
  );
}

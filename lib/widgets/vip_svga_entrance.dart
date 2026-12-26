import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/widgets.dart';
import 'package:flutter_svga/flutter_svga.dart';

import '../services/vip_entrance_clips.dart';

Future<MovieEntity> decodeVipEntranceSvga(Uint8List bytes) async {
  if (!VipEntranceClips.hasSvgaHeader(bytes)) {
    throw const FormatException('SVGA 2.0');
  }
  await compute(_validateSvgaMovie, bytes);
  final movie = await SVGAParser.shared.decodeFromBuffer(bytes);
  // Keep playback visual on web and native without extracting embedded files.
  movie.audios.clear();
  movie.audiosData.clear();
  return movie;
}

void _validateSvgaMovie(Uint8List bytes) {
  const chunkSize = 64 * 1024;
  const maxInflated = 16 * 1024 * 1024;
  final stream = const ZLibDecoder().decodeLazy(InputMemoryStream(bytes));
  final decoded = BytesBuilder(copy: false);
  try {
    while (!stream.isEOS) {
      final chunk = stream.readBytes(chunkSize).toUint8List();
      if (decoded.length + chunk.length > maxInflated) {
        throw const FormatException('SVGA 2.0');
      }
      decoded.add(chunk);
    }
  } finally {
    stream.closeSync();
  }
  final movie = MovieEntity.fromBuffer(decoded.takeBytes());
  if (movie.sprites.any((sprite) =>
      sprite.matteKey.isNotEmpty || sprite.imageKey.endsWith('.matte'))) {
    throw const FormatException('matte');
  }
  final params = movie.params;
  final fps = params.fps == 0 ? 20 : params.fps;
  if (movie.sprites.isEmpty ||
      movie.sprites.length > 160 ||
      movie.images.length > 120 ||
      movie.sprites.every((sprite) => sprite.frames.isEmpty) ||
      !params.viewBoxWidth.isFinite ||
      !params.viewBoxHeight.isFinite ||
      params.viewBoxWidth <= 0 ||
      params.viewBoxHeight <= 0 ||
      params.viewBoxWidth > 4096 ||
      params.viewBoxHeight > 4096 ||
      fps < 1 ||
      params.frames < 1) {
    throw const FormatException('SVGA 2.0');
  }
}

/// A validated entrance plays once, then releases decoded images.
class VipSvgaEntrance extends StatefulWidget {
  const VipSvgaEntrance({
    super.key,
    required this.load,
    this.onUnavailable,
    this.onCompleted,
    this.repeat = false,
  });

  final Future<Uint8List?> Function() load;
  final VoidCallback? onUnavailable;
  final VoidCallback? onCompleted;
  final bool repeat;

  @override
  State<VipSvgaEntrance> createState() => _VipSvgaEntranceState();
}

class _VipSvgaEntranceState extends State<VipSvgaEntrance>
    with SingleTickerProviderStateMixin {
  late final _controller = SVGAAnimationController(vsync: this, muted: true);

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final bytes = await widget.load().timeout(const Duration(seconds: 5));
      if (!mounted) return;
      if (bytes == null) {
        widget.onUnavailable?.call();
        return;
      }
      final movie = await decodeVipEntranceSvga(bytes);
      if (!mounted) {
        movie.dispose();
        return;
      }
      setState(() => _controller.videoItem = movie);
      if (widget.repeat) {
        _controller.repeat();
        return;
      }
      await _controller.forward().orCancel;
      if (mounted) {
        setState(() => _controller.videoItem = null);
        widget.onCompleted?.call();
      }
    } on TickerCanceled {
      // The member left or another entry replaced this one.
    } catch (_) {
      if (mounted) widget.onUnavailable?.call();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _controller.videoItem == null
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: RepaintBoundary(
            child: ClipRect(
              child: SVGAImage(_controller, allowDrawingOverflow: false),
            ),
          ),
        );
}

// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:video_player/video_player.dart';

Future<MomentVideo> openMomentVideo(Uint8List bytes, String type,
    {bool mixWithOthers = false}) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], type));
  return MomentVideo(
      VideoPlayerController.networkUrl(Uri.parse(url),
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: mixWithOthers)),
      url);
}

class MomentVideo {
  MomentVideo(this.player, this._url);
  final VideoPlayerController player;
  final String _url;

  Future<void> dispose() async {
    try {
      await player.dispose();
    } finally {
      html.Url.revokeObjectUrl(_url);
    }
  }
}

void downloadMoment(Uint8List bytes, String type, String name) {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], type));
  final anchor = html.AnchorElement(href: url)..download = name;
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(const Duration(seconds: 5), () {
    html.Url.revokeObjectUrl(url);
  });
}

Future<Uint8List?> createMomentVideoPoster(Uint8List bytes, String type) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], type));
  final video = html.VideoElement()
    ..muted = true
    ..preload = 'auto';
  video.setAttribute('playsinline', '');
  final released = Completer<bool>();
  final onLoad = video.onLoadedData.listen((_) {
    if (!released.isCompleted) released.complete(true);
  });
  final onError = video.onError.listen((_) {
    if (!released.isCompleted) released.complete(false);
  });
  try {
    video.src = url;
    final loaded = await released.future.timeout(const Duration(seconds: 4));
    if (!loaded || video.videoWidth == 0 || video.videoHeight == 0) return null;
    final scale = math.min(
      1.0,
      240 / math.max(video.videoWidth, video.videoHeight),
    );
    final width = math.max(1, (video.videoWidth * scale).round());
    final height = math.max(1, (video.videoHeight * scale).round());
    final canvas = html.CanvasElement(width: width, height: height);
    canvas.context2D.drawImageScaled(video, 0, 0, width, height);
    return base64Decode(canvas.toDataUrl('image/jpeg', .78).split(',').last);
  } finally {
    await onLoad.cancel();
    await onError.cancel();
    video
      ..removeAttribute('src')
      ..load();
    html.Url.revokeObjectUrl(url);
  }
}

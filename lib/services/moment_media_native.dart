import 'dart:io';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';

Future<MomentVideo> openMomentVideo(Uint8List bytes, String type,
    {bool mixWithOthers = false}) async {
  final directory = await Directory.systemTemp.createTemp('roqksa-moment-');
  try {
    final extension = type == 'video/quicktime' ? 'mov' : 'mp4';
    final file =
        await File('${directory.path}/moment.$extension').writeAsBytes(bytes);
    return MomentVideo(
        VideoPlayerController.file(file,
            videoPlayerOptions:
                VideoPlayerOptions(mixWithOthers: mixWithOthers)),
        directory);
  } catch (_) {
    await directory.delete(recursive: true);
    rethrow;
  }
}

class MomentVideo {
  MomentVideo(this.player, this._directory);
  final VideoPlayerController player;
  final Directory _directory;

  Future<void> dispose() async {
    try {
      await player.dispose();
    } finally {
      await _directory.delete(recursive: true);
    }
  }
}

void downloadMoment(Uint8List bytes, String type, String name) {
  throw UnsupportedError('Browser download is unavailable.');
}

Future<Uint8List?> createMomentVideoPoster(
  Uint8List bytes,
  String type,
) async =>
    null;

// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:typed_data';

import 'package:video_player/video_player.dart';

Future<MomentVideo> openMomentVideo(Uint8List bytes, String type) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], type));
  return MomentVideo(VideoPlayerController.networkUrl(Uri.parse(url)), url);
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

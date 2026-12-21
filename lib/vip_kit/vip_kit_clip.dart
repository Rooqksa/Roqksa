import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'vip_kit_clip_native.dart'
    if (dart.library.js_interop) 'vip_kit_clip_web.dart' as platform;

VideoPlayerController openVipClip(XFile file) => platform.openVipClip(file);

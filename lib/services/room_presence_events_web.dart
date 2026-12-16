import 'dart:js_interop';

import 'package:web/web.dart' as web;

void Function() watchRoomPresenceRecovery(void Function() refresh) {
  final foreground = ((web.Event _) {
    if (web.document.visibilityState == 'visible') refresh();
  }).toJS;
  final reconnect = ((web.Event _) => refresh()).toJS;

  web.document.addEventListener('visibilitychange', foreground);
  web.window.addEventListener('pageshow', reconnect);
  web.window.addEventListener('online', reconnect);
  return () {
    web.document.removeEventListener('visibilitychange', foreground);
    web.window.removeEventListener('pageshow', reconnect);
    web.window.removeEventListener('online', reconnect);
  };
}

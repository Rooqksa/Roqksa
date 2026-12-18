import 'package:web/web.dart' as web;

bool openConvoyWorld() {
  web.window.location.assign(Uri.base.resolve('convoy-world/').toString());
  return true;
}

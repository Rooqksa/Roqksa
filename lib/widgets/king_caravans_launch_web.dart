import 'package:web/web.dart' as web;

void openKingCaravans() {
  final url = Uri.base.resolve('king-caravans.html');
  web.window.open(url.toString(), '_blank', 'noopener');
}

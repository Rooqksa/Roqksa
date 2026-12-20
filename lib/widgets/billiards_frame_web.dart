import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class BilliardsFrame extends StatelessWidget {
  const BilliardsFrame({super.key, required this.game, required this.fallback});

  final Uri game;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      frame
        ..title = 'Polymatic 8 Ball'
        ..referrerPolicy = 'no-referrer'
        ..setAttribute('sandbox', 'allow-scripts allow-same-origin allow-modals')
        ..setAttribute('allow', 'fullscreen');
      frame.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%';
      frame.src = game.toString();
    },
  );
}

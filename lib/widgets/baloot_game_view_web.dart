import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class BalootGameView extends StatelessWidget {
  const BalootGameView({super.key});

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      frame
        ..title = 'بلوت الكشتة'
        ..src = Uri.parse(web.document.baseURI)
            .resolve('baloot/index.html?v=kashta1')
            .toString();
      frame.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%';
    },
  );
}

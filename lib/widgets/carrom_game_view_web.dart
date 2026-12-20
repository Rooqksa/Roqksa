import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class CarromGameView extends StatelessWidget {
  const CarromGameView({super.key});

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      frame
        ..title = 'لعبة كيرم الجوال'
        ..src = Uri.parse(web.document.baseURI)
            .resolve('carrom/index.html')
            .toString();
      frame.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%';
    },
  );
}

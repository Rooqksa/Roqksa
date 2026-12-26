import 'dart:convert';
import 'dart:js_interop';
import 'game_themes.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class BalootGameView extends StatefulWidget {
  const BalootGameView({super.key});

  @override
  State<BalootGameView> createState()=>_BalootGameViewState();
}

class _BalootGameViewState extends State<BalootGameView> {
  final board=themeBoard('baloot');
  web.HTMLIFrameElement? view;
  void sync(){
    if(!mounted)return;
    final data=board.value;
    view?.contentDocument?.documentElement?.setAttribute('data-table',data==null?'':base64Encode(data));
  }
  @override
  void initState(){
    super.initState();
    board.addListener(sync);
  }
  @override
  void dispose(){
    board.removeListener(sync);
    view=null;
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      view=frame;
      frame.addEventListener('load',((web.Event event)=>sync()).toJS);
      frame
        ..title = 'بلوت الكشتة'
        ..src = Uri.parse(web.document.baseURI)
            .resolve('baloot/index.html?v=themes1')
            .toString();
      frame.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%';
    },
  );
}

// ignore_for_file: deprecated_member_use

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/billiards_frame_native.dart'
    if (dart.library.js_interop) '../widgets/billiards_frame_web.dart';

class BilliardsScreen extends StatelessWidget {
  const BilliardsScreen({super.key});

  static const gameIndex = 7;
  static const name = 'بلياردو 8 كرات';
  static final _game = Uri.https('eight-ball.piqnt.com', '/');

  Future<void> _openBrowser(BuildContext context) async {
    final opened = await launchUrl(_game, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح لعبة البلياردو.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFF142922),
      appBar: kIsWeb
          ? null
          : AppBar(
              title: const Text(name),
              backgroundColor: const Color(0xFF142922),
              foregroundColor: Colors.white,
            ),
      body: SafeArea(
        child: BilliardsFrame(
          game: _game,
          fallback: Center(
            child: FilledButton(
              onPressed: () => _openBrowser(context),
              child: const Text('العب البلياردو في المتصفح'),
            ),
          ),
        ),
      ),
    ),
  );
}

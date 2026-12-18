import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openConvoyWorld(BuildContext context) async {
  final uri = kIsWeb
      ? Uri.base.resolve('wadi-al-jamr/')
      : Uri.https('rooqksa.pages.dev', '/wadi-al-jamr/');
  try {
    final opened = await launchUrl(
      uri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.inAppBrowserView,
      webOnlyWindowName: '_self',
    );
    if (opened) return;
  } on PlatformException {
    // Native browsers can be unavailable on restricted devices.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تعذّر فتح وادي الجمر.')),
    );
  }
}

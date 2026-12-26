// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'game_themes.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class BalootGameView extends StatelessWidget {
  const BalootGameView({super.key});

  Future<void> _openGame(BuildContext context) async {
    final data=themeBoard('baloot').value;
    final opened = await launchUrl(
      Uri.https('rooqksa.pages.dev','/baloot/index.html',{'v':'themes1'})
          .replace(fragment:data==null?'':base64UrlEncode(data).replaceAll('=','')),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح لعبة البلوت في المتصفح.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: FilledButton(
      onPressed: () => _openGame(context),
      child: const Text('العب البلوت في المتصفح'),
    ),
  );
}

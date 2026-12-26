// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'game_themes.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CarromGameView extends StatelessWidget {
  const CarromGameView({super.key});

  Future<void> _openGame(BuildContext context) async {
    final data=themeBoard('carrom').value;
    final opened = await launchUrl(
      Uri.https('rooqksa.pages.dev','/carrom/index.html',{'v':'themes1'})
          .replace(fragment:data==null?'':base64UrlEncode(data).replaceAll('=','')),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح لعبة الكيرم في المتصفح.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: FilledButton(
      onPressed: () => _openGame(context),
      child: const Text('العب الكيرم في المتصفح'),
    ),
  );
}

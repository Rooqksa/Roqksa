// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../widgets/game_themes.dart';

import '../widgets/carrom_game_view.dart';

class LocalCarromScreen extends StatelessWidget {
  const LocalCarromScreen({super.key, this.openRoomMatch});

  final VoidCallback? openRoomMatch;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF192023),
    appBar: AppBar(
      title: const Text('كيرم'),
      backgroundColor: const Color(0xFF192023),
      foregroundColor: const Color(0xFFF3E8D5),
      actions: [
        const ThemeTools('carrom'),
        if (openRoomMatch case final openMatch?)
          TextButton(
            onPressed: openMatch,
            child: const Text(
              'مباراة الروم',
              style: TextStyle(color: Color(0xFFF3E8D5)),
            ),
          ),
      ],
    ),
    body: const SafeArea(child: CarromGameView()),
  );
}

// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class ProfileReferencePanel extends StatelessWidget {
  const ProfileReferencePanel({
    super.key,
    this.title,
    this.trailing,
    this.margin = const EdgeInsets.only(top: 10),
    required this.child,
  });

  static const gold = Color(0xFFEDC37E);
  static const cream = Color(0xFFFFE9D3);

  final String? title;
  final Widget? trailing;
  final EdgeInsets margin;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Material(
      color: const Color(0xFF350812),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFAB7D53)),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF540D20), Color(0xFF28060F), Color(0xFF410A18)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Color(0xFF66122A), Color(0xFF3C0714)],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title!,
                        style: const TextStyle(
                          color: cream,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
            child,
          ],
        ),
      ),
    ),
  );
}

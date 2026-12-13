// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const accountGold = Color(0xFFFFD686);
const accountRose = Color(0xFFEAB2B5);
const accountPanel = Color(0xFF41182A);
const accountInk = Color(0xFF280D1A);

class AccountDesign extends StatelessWidget {
  const AccountDesign({
    super.key,
    required this.child,
    this.title,
    this.action,
    this.onBack,
  });

  final Widget child;
  final String? title;
  final Widget? action;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: accountInk,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF250C18), Color(0xFF491026), Color(0xFF5C1731)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        if (onBack != null || Navigator.canPop(context))
                          IconButton(
                            tooltip: 'رجوع',
                            icon: const Icon(Icons.chevron_right),
                            onPressed:
                                onBack ?? () => Navigator.maybePop(context),
                          )
                        else
                          const SizedBox(width: 48),
                        Expanded(
                          child: Text(
                            title ?? '',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        SizedBox(width: 82, child: action),
                      ],
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class AccountAction extends StatelessWidget {
  const AccountAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = false,
    this.rose = false,
    this.dark = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;
  final bool rose;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final accent = rose ? accountRose : accountGold;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        backgroundColor: filled
            ? accountGold
            : dark
            ? accountInk
            : accountPanel,
        disabledBackgroundColor: dark ? accountInk : accountPanel,
        foregroundColor: filled ? accountInk : accent,
        disabledForegroundColor: const Color(0xFFE1BBC7),
        side: BorderSide(color: dark ? const Color(0xFF764458) : accent),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      child: Row(
        children: [
          Icon(icon),
          Expanded(child: Text(label, textAlign: TextAlign.center)),
          const SizedBox(width: 24),
        ],
      ),
    );
  }
}

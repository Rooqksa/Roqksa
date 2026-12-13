// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../widgets/account_design.dart';

class SignInChoices extends StatelessWidget {
  const SignInChoices({
    super.key,
    required this.onEmail,
    required this.showGoogle,
    required this.signingInWithGoogle,
    this.onGoogle,
  });

  final VoidCallback? onEmail;
  final bool showGoogle;
  final bool signingInWithGoogle;
  final VoidCallback? onGoogle;

  void _help(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => const AlertDialog(
      title: Text('المساعدة'),
      content: Text('يمكنك تسجيل الدخول أو إنشاء حساب من شاشة الدخول.'),
    ),
  );

  @override
  Widget build(BuildContext context) => AccountDesign(
    action: OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: accountRose,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      onPressed: () => _help(context),
      child: const Text('المساعدة'),
    ),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Center(
          child: Image.asset(
            'assets/profile/roqksa-account-mark.webp',
            height: 206,
            fit: BoxFit.contain,
            semanticLabel: 'همس الخليج',
          ),
        ),
        const SizedBox(height: 30),
        AccountAction(
          label: 'تسجيل الدخول بالبريد الإلكتروني',
          icon: Icons.mail_outline,
          onPressed: onEmail,
          filled: true,
        ),
        const SizedBox(height: 12),
        if (showGoogle) ...[
          AccountAction(
            label: signingInWithGoogle
                ? 'جارٍ تسجيل الدخول بقوقل…'
                : 'تسجيل الدخول باستخدام قوقل',
            icon: Icons.g_mobiledata_rounded,
            onPressed: onGoogle,
          ),
          const SizedBox(height: 12),
        ],
        const AccountAction(
          label: 'تسجيل الدخول بواسطة معرّف همس الخليج',
          icon: Icons.person_outline,
          onPressed: null,
        ),
        const SizedBox(height: 12),
        const AccountAction(
          label: 'تسجيل الدخول مع آبل',
          icon: Icons.apple,
          onPressed: null,
          dark: true,
        ),
        const SizedBox(height: 18),
        const Row(
          children: [
            Expanded(child: Divider(color: accountRose)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('أو', style: TextStyle(color: accountRose)),
            ),
            Expanded(child: Divider(color: accountRose)),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'طرق دخول مقترحة',
          textAlign: TextAlign.center,
          style: TextStyle(color: accountRose),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (!showGoogle)
              const _Provider(
                'جوجل',
                Icons.g_mobiledata_rounded,
                Color(0xFF4285F4),
              ),
            const _Provider(
              'سناب شات',
              Icons.camera_alt_outlined,
              Color(0xFFF0DA33),
            ),
            const _Provider('تيك توك', Icons.music_note, Color(0xFF15151E)),
            const _Provider('فيسبوك', Icons.facebook, Color(0xFF1877F2)),
            const _Provider('الهاتف', Icons.call, Color(0xFF956074)),
          ],
        ),
        const SizedBox(height: 24),
        const Center(
          child: Text(
            'شروط الخدمة   |   سياسة الخصوصية',
            style: TextStyle(color: accountRose),
          ),
        ),
      ],
    ),
  );
}

class _Provider extends StatelessWidget {
  const _Provider(this.name, this.icon, this.color);

  final String name;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      enabled: false,
      child: Column(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color,
            foregroundColor: Colors.white,
            child: Icon(icon, size: 21),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

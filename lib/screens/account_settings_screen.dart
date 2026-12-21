// ignore_for_file: deprecated_member_use
import '../widgets/page_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/remembered_accounts.dart';
import '../widgets/account_design.dart';
import '../widgets/room_tracking_preferences.dart';
import 'account_switch_screen.dart';
import 'auth_screen.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key, required this.current});

  final RememberedAccount current;

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل تريد تسجيل الخروج من هذا الحساب؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _signingOut) return;
    setState(() => _signingOut = true);
    try {
      await FirebaseAuth.instance.signOut();
      if (!navigator.mounted) return;
      navigator.pushAndRemoveUntil(
        ThemedPageRoute(page: 'AuthScreen',builder: (_) => const AuthScreen()),
        (_) => false,
      );
    } on FirebaseAuthException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تسجيل الخروج. حاول مجددًا.')),
      );
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  void _show(String title, String body) => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(title: Text(title), content: Text(body)),
  );

  void _clearImageCache() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('مُسحت الصور المؤقتة من ذاكرة التطبيق.')),
    );
  }

  @override
  Widget build(BuildContext context) => AccountDesign(
    title: 'الإعدادات',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
      children: [
        _entry(
          'الأجهزة المسجّل دخولها',
          Icons.computer_outlined,
          onTap: () => _show(
            'الأجهزة المسجّل دخولها',
            'الجلسة النشطة على هذا الجهاز: ${widget.current.name}',
          ),
        ),
        _entry('المظهر', Icons.palette_outlined),
        _entry('الإشعارات', Icons.notifications_none),
        _entry(
          'الخصوصية',
          Icons.lock_outline,
          onTap: () => showRoomTrackingPreferences(context, widget.current.uid),
        ),
        _entry('القائمة السوداء', Icons.block_outlined),
        _entry('إخفاء منشوراتي', Icons.visibility_off_outlined),
        _entry(
          'مسح ذاكرة التخزين المؤقت',
          Icons.storage_outlined,
          onTap: _clearImageCache,
        ),
        _entry(
          'حول همس الخليج',
          Icons.info_outline,
          onTap: () => _show(
            'حول همس الخليج',
            'همس الخليج تطبيق للغرف الصوتية والدردشة والألعاب.',
          ),
        ),
        _entry(
          'إرشادات المجتمع',
          Icons.groups_outlined,
          onTap: () => _show(
            'إرشادات المجتمع',
            'احترم أعضاء المجتمع وخصوصيتهم. استخدم البلاغات للإبلاغ عن الإساءة أو المحتوى المخالف.',
          ),
        ),
        const SizedBox(height: 24),
        AccountAction(
          label: 'تبديل الحساب',
          icon: Icons.swap_horiz,
          onPressed: _signingOut
              ? null
              : () => Navigator.push<void>(
                  context,
                  ThemedPageRoute(page: 'AccountSwitchScreen',
                    builder: (_) =>
                        AccountSwitchScreen(current: widget.current),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        AccountAction(
          label: 'تسجيل الخروج',
          icon: Icons.logout,
          onPressed: _signingOut ? null : _signOut,
          rose: true,
        ),
      ],
    ),
  );

  Widget _entry(String title, IconData icon, {VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Material(
      color: accountPanel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF663044)),
      ),
      child: ListTile(
        dense: true,
        enabled: onTap != null,
        leading: Icon(icon, color: accountGold),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: onTap == null
            ? const Text('قريبًا', style: TextStyle(color: accountRose))
            : const Icon(Icons.chevron_left, color: accountRose),
        onTap: onTap,
      ),
    ),
  );
}

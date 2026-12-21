// ignore: deprecated_member_use
import '../widgets/page_colors.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/remembered_accounts.dart';
import '../widgets/account_design.dart';
import 'auth_screen.dart';

class AccountSwitchScreen extends StatefulWidget {
  const AccountSwitchScreen({super.key, required this.current});

  final RememberedAccount current;

  @override
  State<AccountSwitchScreen> createState() => _AccountSwitchScreenState();
}

class _AccountSwitchScreenState extends State<AccountSwitchScreen> {
  final _store = RememberedAccounts();
  List<RememberedAccount> _accounts = const [];
  bool _manage = false;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await _store.save(widget.current);
      final accounts = await _store.read();
      if (!mounted) return;
      setState(() {
        _accounts = accounts
            .where((entry) => entry.uid != widget.current.uid)
            .toList();
        _busy = false;
      });
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(RememberedAccount account) async {
    setState(() => _busy = true);
    try {
      await _store.remove(account.uid);
      if (!mounted) return;
      setState(
        () => _accounts = _accounts
            .where((entry) => entry.uid != account.uid)
            .toList(),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذرت إزالة الحساب من القائمة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openLogin([RememberedAccount? account]) => Navigator.push<void>(
    context,
    ThemedPageRoute(page: 'AuthScreen',builder: (_) => AuthScreen(account: account)),
  );

  @override
  Widget build(BuildContext context) => AccountDesign(
    title: 'تبديل الحساب',
    action: OutlinedButton(
      style: OutlinedButton.styleFrom(foregroundColor: accountRose),
      onPressed: _busy || _accounts.isEmpty
          ? null
          : () => setState(() => _manage = !_manage),
      child: Text(_manage ? 'تم' : 'إدارة'),
    ),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 26),
      children: [
        _card(widget.current, active: true),
        for (final account in _accounts) _card(account),
        if (_busy) const LinearProgressIndicator(color: accountGold),
        const SizedBox(height: 12),
        AccountAction(
          label: 'إضافة حساب',
          icon: Icons.add_circle_outline,
          onPressed: _busy || _manage ? null : _openLogin,
        ),
      ],
    ),
  );

  Widget _card(RememberedAccount account, {bool active = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: accountPanel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: active ? accountGold : const Color(0xFF663044),
          width: active ? 2 : 1,
        ),
      ),
      child: ListTile(
        minTileHeight: 86,
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: accountInk,
          foregroundColor: accountGold,
          foregroundImage: switch (account.photoUrl) {
            final url? when url.isNotEmpty => NetworkImage(url),
            _ => null,
          },
          child: const Icon(Icons.person_outline),
        ),
        selected: active,
        selectedColor: accountGold,
        title: Text(
          account.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          [
            if (account.memberId case final id? when id.isNotEmpty) 'ID $id',
            if (active) 'الحساب الحالي',
          ].join(' · '),
          style: const TextStyle(color: accountRose),
        ),
        trailing: active
            ? const Icon(Icons.check_circle, color: accountGold)
            : _manage
            ? IconButton(
                tooltip: 'إزالة الحساب من القائمة',
                onPressed: _busy ? null : () => _remove(account),
                icon: const Icon(
                  Icons.remove_circle_outline,
                  color: accountRose,
                ),
              )
            : const Icon(Icons.radio_button_unchecked, color: accountRose),
        onTap: active || _manage || _busy || account.email.isEmpty
            ? null
            : () => _openLogin(account),
      ),
    ),
  );
}

// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../screens/tribe_world_screen.dart';
import '../services/royal_convoy_service.dart';

class RoyalConvoyBell extends StatefulWidget {
  const RoyalConvoyBell({super.key, required this.navigator, required this.child});
  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<RoyalConvoyBell> createState() => _RoyalConvoyBellState();
}

class _RoyalConvoyBellState extends State<RoyalConvoyBell> {
  Timer? _timer;
  Map? _raid;
  String? _seen;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isEmpty) return;
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _poll());
    unawaited(_poll());
  }

  Future<void> _poll() async {
    if (FirebaseAuth.instance.currentUser == null) {
      if (mounted && _raid != null) setState(() => _raid = null);
      return;
    }
    try {
      final response = await royalConvoyRequest('announcement');
      final raid = response['raid'] as Map?;
      if (!mounted) return;
      final active = raid?['phase'] == 'protected' || raid?['phase'] == 'open';
      final id = active ? (raid?['id']) : null;
      if (id == _raid?['id']) return;
      setState(() => _raid = active ? raid : null);
    } catch (_) {}
  }

  Future<void> _open() async {
    final id = _raid?['id']?.toString();
    if (id == null || _opening) return;
    setState(() => _opening = true);
    try {
      final info = await royalConvoyRequest('context');
      if (!mounted) return;
      setState(() => _seen = id);
      await widget.navigator.currentState?.push<void>(MaterialPageRoute(builder: (_) => TribeWorldScreen(
        tribeId: info['tribe'] as String,
        tribeName: info['tribeName'] as String,
        castle: 1,
        canCommand: info['leader'] == true,
        trackRoyalConvoy: true,
      )));
    } catch (_) {
      if (!mounted) return;
      final overlay = widget.navigator.currentState?.overlay?.context;
      if (overlay != null && overlay.mounted) {
        ScaffoldMessenger.maybeOf(overlay)?.showSnackBar(
          const SnackBar(content: Text('يلزم تأسيس قلعة قبيلتك لفتح خريطة القافلة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
    widget.child,
    if (_raid case final raid? when _seen != raid['id'])
      Positioned(
        left: 12, right: 12, top: 8,
        child: SafeArea(bottom: false, child: Center(child: Material(
          color: const Color(0xFF402616), elevation: 4, borderRadius: BorderRadius.circular(14),
          child: Directionality(textDirection: TextDirection.rtl, child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                onPressed: _opening ? null : _open,
                icon: const Icon(Icons.notifications_active_outlined, color: Color(0xFFFFCF78)),
                label: Text('ظهرت قافلة ${raid['name']}', style: const TextStyle(color: Color(0xFFFFEBB7))),
              ),
              IconButton(
                tooltip: 'إخفاء الإشعار',
                onPressed: () => setState(() => _seen = raid['id'] as String),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          )),
        ))),
      ),
  ]);
}

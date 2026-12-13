// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/app_safety_service.dart';

class AccountBanGate extends StatefulWidget {
  const AccountBanGate({super.key, required this.child});

  final Widget child;

  @override
  State<AccountBanGate> createState() => _AccountBanGateState();
}

class _AccountBanGateState extends State<AccountBanGate> {
  late final _users = Firebase.apps.isEmpty
      ? null
      : FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) {
    if (_users == null) return widget.child;
    return StreamBuilder<User?>(
      stream: _users,
      builder: (context, snapshot) {
        final uid = snapshot.data?.uid;
        return _AccountSession(uid: uid, child: widget.child);
      },
    );
  }
}

class _AccountSession extends StatefulWidget {
  const _AccountSession({required this.uid, required this.child});

  final String? uid;
  final Widget child;

  @override
  State<_AccountSession> createState() => _AccountSessionState();
}

class _AccountSessionState extends State<_AccountSession> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _ban;

  @override
  void initState() {
    super.initState();
    _watchBan();
  }

  @override
  void didUpdateWidget(covariant _AccountSession oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.uid != oldWidget.uid) _watchBan();
  }

  void _watchBan() {
    final uid = widget.uid;
    _ban = uid == null
        ? null
        : const AppSafetyService().accountBan(uid).snapshots();
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _ban,
        builder: (context, snapshot) {
          final ban = snapshot.data;
          if (ban == null || ban.id != widget.uid || !ban.exists)
            return widget.child;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.block, size: 44),
                          const Text('هذا الحساب موقوف من همس الخليج.'),
                          if (ban.data()?['reason'] case final String reason)
                            Text(reason),
                          TextButton(
                            onPressed: () => FirebaseAuth.instance.signOut(),
                            child: const Text('تسجيل الخروج'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

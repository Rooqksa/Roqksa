import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

class MemberPresenceService with WidgetsBindingObserver {
  MemberPresenceService(String uid)
      : _presence = FirebaseFirestore.instance.collection('memberPresence').doc(uid) {
    _sessionId = _presence.parent.doc().id;
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive) {
      _start();
    }
  }

  static const onlineWindow = Duration(minutes: 4);
  static const _heartbeat = Duration(minutes: 2);
  final DocumentReference<Map<String, dynamic>> _presence;
  late final String _sessionId;
  Timer? _timer;
  bool _writing = false;
  bool _active = false;
  bool _disposed = false;

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watch(String uid) =>
      FirebaseFirestore.instance.collection('memberPresence').doc(uid)
          .snapshots(includeMetadataChanges: true);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stop();
    }
  }

  void _start() {
    if (_active) return;
    _active = true;
    unawaited(_refresh());
    _timer = Timer.periodic(_heartbeat, (_) => unawaited(_refresh()));
  }

  Future<void> _refresh() async {
    if (!_active || _writing) return;
    _writing = true;
    try {
      await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
        await transaction.get(_presence);
        if (!_active) return;
        transaction.set(_presence, {
          'sessionId': _sessionId,
          'online': true,
          'lastSeenAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (_) {
      // A disconnected session expires from the last server heartbeat.
    } finally {
      _writing = false;
      if (!_active) await _markAway();
    }
  }

  void _stop() {
    if (!_active) return;
    _active = false;
    _timer?.cancel();
    if (!_writing) unawaited(_markAway());
  }

  Future<void> _markAway() async {
    try {
      await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(_presence);
        if (_active || snapshot.data()?['sessionId'] != _sessionId) return;
        transaction.update(_presence, {
          'online': false,
          'lastSeenAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (_) {
      // Abrupt tab closes fall back to heartbeat expiry.
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _stop();
  }
}

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RememberedAccount {
  const RememberedAccount({
    required this.uid,
    required this.email,
    required this.name,
    this.memberId,
    this.photoUrl,
  });

  factory RememberedAccount.fromUser(
    User user, {
    String? name,
    String? memberId,
    String? photoUrl,
  }) => RememberedAccount(
    uid: user.uid,
    email: user.email ?? '',
    name: name ?? user.displayName ?? 'عضو همس الخليج',
    memberId: memberId,
    photoUrl: photoUrl ?? user.photoURL,
  );

  final String uid;
  final String email;
  final String name;
  final String? memberId;
  final String? photoUrl;

  Map<String, String> toJson() => {
    'uid': uid,
    'email': email,
    'name': name,
    if (memberId != null) 'memberId': memberId!,
    if (photoUrl != null) 'photoUrl': photoUrl!,
  };

  static RememberedAccount? decode(String value) {
    try {
      final data = jsonDecode(value);
      if (data case {
        'uid': final String uid,
        'email': final String email,
        'name': final String name,
      }) {
        return RememberedAccount(
          uid: uid,
          email: email,
          name: name,
          memberId: data['memberId'] as String?,
          photoUrl: data['photoUrl'] as String?,
        );
      }
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return null;
  }
}

/// This list stores display details and the email for prefill. Firebase owns the
/// active session. Switching accounts always requires authentication.
class RememberedAccounts {
  static const _key = 'roqksa.remembered_accounts.v1';
  late final _preferences = SharedPreferencesAsync();

  Future<List<RememberedAccount>> read() async => [
    for (final value in await _preferences.getStringList(_key) ?? const [])
      if (RememberedAccount.decode(value) case final account?) account,
  ];

  Future<void> save(RememberedAccount account) async {
    final accounts = await read();
    RememberedAccount? previous;
    for (final entry in accounts) {
      if (entry.uid == account.uid) previous = entry;
    }
    final updated = RememberedAccount(
      uid: account.uid,
      email: account.email,
      name: account.name,
      memberId: account.memberId ?? previous?.memberId,
      photoUrl: account.photoUrl ?? previous?.photoUrl,
    );
    await _write([
      updated,
      ...accounts.where((entry) => entry.uid != account.uid),
    ]);
  }

  Future<void> remove(String uid) async {
    final accounts = await read();
    await _write(accounts.where((entry) => entry.uid != uid));
  }

  Future<void> _write(Iterable<RememberedAccount> accounts) =>
      _preferences.setStringList(
        _key,
        accounts.map((account) => jsonEncode(account.toJson())).toList(),
      );
}

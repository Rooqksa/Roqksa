// ignore_for_file: deprecated_member_use
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'home_screen.dart';
import '../services/friends_service.dart';
import '../services/remembered_accounts.dart';
import '../widgets/account_design.dart';
import 'sign_in_choices.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.account});

  final RememberedAccount? account;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.account?.email,
  );
  late bool _showEmail = widget.account != null;
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isCreatingAccount = false;
  bool _hidePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _continueWithFirebase() async {
    if (_isLoading || _formKey.currentState?.validate() != true) return;
    setState(() => _isLoading = true);

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final credential = _isCreatingAccount
          ? await FirebaseAuth.instance.createUserWithEmailAndPassword(
              email: email,
              password: password,
            )
          : await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: email,
              password: password,
            );

      final user = credential.user;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'تعذر إنشاء جلسة المستخدم.',
        );
      }

      if (_isCreatingAccount) {
        final displayName = _nameController.text.trim();
        await user.updateDisplayName(displayName);
        final firestore = FirebaseFirestore.instance;
        final batch = firestore.batch();
        final now = FieldValue.serverTimestamp();
        batch.set(firestore.collection('users').doc(user.uid), {
          'uid': user.uid,
          'displayName': displayName,
          'phoneNumber': _phoneController.text.trim(),
          'photoUrl': null,
          'bio': '',
          'createdAt': now,
          'updatedAt': now,
        });
        batch.set(firestore.collection('publicProfiles').doc(user.uid), {
          'uid': user.uid,
          'displayName': displayName,
          'photoUrl': null,
          'bio': '',
          'giftsCount': 0,
          'postsCount': 0,
          'createdAt': now,
          'updatedAt': now,
        });
        await batch.commit();
        try {
          await user.sendEmailVerification();
        } catch (_) {
          // The member can request another verification email later.
        }
        try {
          await FriendsService().ensureMemberId();
        } catch (_) {
          // Profile screen retries allocation if the callable is not available yet.
        }
      }

      await _openHome(
        user,
        name: _isCreatingAccount ? _nameController.text.trim() : null,
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'invalid-email' => 'البريد الإلكتروني غير صحيح.',
        'user-disabled' => 'هذا الحساب موقوف.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
        'email-already-in-use' =>
          'هذا البريد مسجل مسبقاً. سجّل الدخول بدلاً من ذلك.',
        'weak-password' => 'اختر كلمة مرور أقوى من 6 أحرف.',
        'too-many-requests' => 'محاولات كثيرة. حاول مرة أخرى لاحقاً.',
        'network-request-failed' => 'تحقق من اتصال الإنترنت وحاول مجدداً.',
        _ => 'تعذر تسجيل الدخول حالياً (${error.code}).',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } on FirebaseException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر حفظ بيانات الحساب: ${error.message ?? error.code}',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حدث خطأ غير متوقع. حاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _continueWithGoogle() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      final credential = await FirebaseAuth.instance.signInWithPopup(provider);
      final user = credential.user;
      if (user == null) {
        throw FirebaseAuthException(code: 'user-not-found');
      }

      await _ensureGoogleProfile(user);
      try {
        await FriendsService().ensureMemberId();
      } catch (_) {
        // The profile screen retries allocation if the service is unavailable.
      }
      await _openHome(user);
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'popup-closed-by-user' || 'cancelled-popup-request' => null,
        'popup-blocked' =>
          'اسمح بالنوافذ المنبثقة أو افتح همس الخليج في المتصفح وحاول مجدداً.',
        'account-exists-with-different-credential' =>
          'هذا البريد مرتبط بحساب. استخدم طريقة الدخول التي سجلت بها.',
        'user-disabled' => 'هذا الحساب موقوف.',
        'network-request-failed' => 'تحقق من اتصال الإنترنت وحاول مجدداً.',
        _ => 'تعذر تسجيل الدخول بقوقل حالياً (${error.code}).',
      };
      if (mounted && message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تجهيز حسابك. حاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _ensureGoogleProfile(User user) async {
    final firestore = FirebaseFirestore.instance;
    final privateRef = firestore.collection('users').doc(user.uid);
    final publicRef = firestore.collection('publicProfiles').doc(user.uid);
    final googleName = user.displayName?.trim();
    await firestore.runTransaction((transaction) async {
      final privateProfile = await transaction.get(privateRef);
      final publicProfile = await transaction.get(publicRef);
      final displayName =
          privateProfile.data()?['displayName'] as String? ??
          publicProfile.data()?['displayName'] as String? ??
          (googleName == null || googleName.isEmpty
              ? 'عضو همس الخليج'
              : googleName);
      final now = FieldValue.serverTimestamp();
      final fields = {
        'uid': user.uid,
        'displayName': displayName,
        'photoUrl': null,
        'bio': '',
        'createdAt': now,
        'updatedAt': now,
      };
      if (!privateProfile.exists) transaction.set(privateRef, fields);
      if (!publicProfile.exists) {
        transaction.set(publicRef, {
          ...fields,
          'giftsCount': 0,
          'postsCount': 0,
        });
      }
    });
  }

  Future<void> _openHome(User user, {String? name}) async {
    try {
      await RememberedAccounts().save(
        RememberedAccount.fromUser(user, name: name),
      );
    } catch (_) {
      // Local account prefill is optional and must not block sign-in.
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_showEmail) {
      return SignInChoices(
        onEmail: _isLoading ? null : () => setState(() => _showEmail = true),
        showGoogle: kIsWeb,
        signingInWithGoogle: _isLoading,
        onGoogle: kIsWeb && !_isLoading ? _continueWithGoogle : null,
      );
    }
    return PopScope(
      canPop: !_isLoading,
      child: AccountDesign(
        title: _isCreatingAccount ? 'إنشاء حساب' : 'تسجيل الدخول',
        onBack: _isLoading
            ? null
            : () {
                if (widget.account != null) {
                  Navigator.maybePop(context);
                } else {
                  _formKey.currentState?.reset();
                  setState(() {
                    _isCreatingAccount = false;
                    _showEmail = false;
                  });
                }
              },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_isCreatingAccount) ...[
                  TextFormField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'الاسم الظاهر',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (_isCreatingAccount &&
                          (value == null || value.trim().length < 2)) {
                        return 'اكتب اسماً من حرفين على الأقل';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                ],
                if (_isCreatingAccount) ...[
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'رقم الجوال',
                      hintText: 'مثال: 05xxxxxxxx',
                      prefixIcon: Icon(Icons.phone_android_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final phone = (value ?? '').replaceAll(
                        RegExp(r'[\s-]'),
                        '',
                      );
                      if (_isCreatingAccount &&
                          !RegExp(r'^\+?[0-9]{8,15}$').hasMatch(phone)) {
                        return 'أدخل رقم جوال صحيحاً';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    final validEmail = RegExp(r'^[^@ ]+@[^@ ]+[.][^@ ]+$')
                        .hasMatch(email);
                    if (!validEmail) {
                      return 'أدخل بريداً إلكترونياً صحيحاً';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _hidePassword,
                  autofillHints: [
                    _isCreatingAccount
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: _hidePassword
                          ? 'إظهار كلمة المرور'
                          : 'إخفاء كلمة المرور',
                      onPressed: () => setState(() {
                        _hidePassword = !_hidePassword;
                      }),
                      icon: Icon(
                        _hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if ((value ?? '').length < 6) {
                      return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                    }
                    return null;
                  },
                ),
                if (_isCreatingAccount) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'تأكيد كلمة المرور',
                      prefixIcon: Icon(Icons.lock_reset_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value != _passwordController.text) {
                        return 'كلمتا المرور غير متطابقتين';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _isLoading ? null : _continueWithFirebase,
                    style: FilledButton.styleFrom(
                      backgroundColor: accountGold,
                      foregroundColor: accountInk,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _isCreatingAccount ? 'إنشاء حساب' : 'تسجيل الدخول',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                if (kIsWeb && widget.account != null)
                  AccountAction(
                    label: 'تسجيل الدخول باستخدام قوقل',
                    icon: Icons.g_mobiledata_rounded,
                    onPressed: _isLoading ? null : _continueWithGoogle,
                  ),
                if (widget.account == null)
                  TextButton(
                    onPressed: _isLoading
                        ? null
                        : () => setState(() {
                            _isCreatingAccount = !_isCreatingAccount;
                            _formKey.currentState?.reset();
                          }),
                    child: Text(
                      _isCreatingAccount
                          ? 'لديك حساب؟ تسجيل الدخول'
                          : 'ليس لديك حساب؟ إنشاء حساب جديد',
                      style: const TextStyle(color: accountGold),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

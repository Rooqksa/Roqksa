// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/profile_photo_service.dart';
import '../widgets/profile_photo_view.dart';
import '../widgets/room_member_avatar.dart';

class ProfilePhotoScreen extends StatefulWidget {
  const ProfilePhotoScreen({super.key, required this.uid, this.photoUrl});

  final String uid;
  final String? photoUrl;

  @override
  State<ProfilePhotoScreen> createState() => _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState extends State<ProfilePhotoScreen> {
  static const _service = ProfilePhotoService();
  late final _policy = _service.watchPolicy();
  late final _subscription = _service.watchSubscription(widget.uid);
  late final _photo = _service.watchPhoto(widget.uid);
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(
            error is FormatException ? error.message : 'تعذّر إكمال العملية. حاول مرة ثانية.',
          )),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _subscribe(int price) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('اشتراك الصور المتحركة'),
        content: Text('تفعيل لمدة ٣٠ يوم مقابل $price كونز.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الاشتراك'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && !_busy) {
      await _run(() => _service.subscribe(widget.uid, price));
    }
  }

  Future<void> _choose({required bool animated}) async {
    await _run(() async {
      final saved = await _service.pickAndSave(widget.uid, animated: animated);
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ صورة الحساب.')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('صورة الحساب')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ClipOval(
              child: SizedBox.square(
                dimension: 126,
                child: ProfilePhotoView(
                  uid: widget.uid,
                  fallback: RoomMemberAvatar(url: widget.photoUrl),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('صورة عادية'),
            subtitle: const Text('مجانية'),
            onTap: _busy ? null : () => _choose(animated: false),
          ),
          StreamBuilder<ProfilePhotoPolicy>(
            stream: _policy,
            builder: (context, policy) {
              if (policy.hasError) {
                return const ListTile(title: Text('تعذّر تحميل خيارات الصور المتحركة.'));
              }
              final config = policy.data;
              if (config == null) return const LinearProgressIndicator();
              return StreamBuilder<bool>(
                stream: _subscription,
                builder: (context, sub) {
                  final canUpload = !config.paid || sub.data == true;
                  return ListTile(
                    leading: const Icon(Icons.gif_box_outlined),
                    title: const Text('صورة متحركة'),
                    subtitle: Text(!config.paid
                        ? 'مجانية'
                        : canUpload
                        ? 'الاشتراك مفعّل'
                        : '${config.price} كونز لكل ٣٠ يوم'),
                    onTap: _busy || (config.paid && !sub.hasData)
                        ? null
                        : canUpload
                        ? () => _choose(animated: true)
                        : () => _subscribe(config.price),
                  );
                },
              );
            },
          ),
          StreamBuilder<Map<String, dynamic>?>(
            stream: _photo,
            builder: (context, snapshot) => snapshot.data == null
                ? const SizedBox.shrink()
                : TextButton(
                    onPressed: _busy ? null : () => _run(() => _service.remove(widget.uid)),
                    child: const Text('إزالة الصورة المرفوعة'),
                  ),
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}

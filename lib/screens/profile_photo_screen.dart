// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/profile_photo_service.dart';
import '../widgets/profile_photo_view.dart';
import '../widgets/room_member_avatar.dart';

const _gold = Color(0xFFF8CF87);
const _cream = Color(0xFFFFEBCD);
const _burgundy = Color(0xFF2B0D1D);
const _goldRim = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFFF2CE), Color(0xFFBA7B43), _gold, Color(0xFF8D4A2B)],
  stops: [0, .32, .65, 1],
);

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
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _GoldPhotoFrame(
                        child: ProfilePhotoView(
                          uid: widget.uid,
                          fallback: RoomMemberAvatar.hasPhoto(widget.photoUrl)
                              ? Image.network(
                                  widget.photoUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, error, stack) => _placeholder,
                                )
                              : _placeholder,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Expanded(
                        child: _PhotoOption(
                          icon: Icons.image_outlined,
                          title: 'صورة عادية',
                          subtitle: 'مجانية',
                          onTap: _busy ? null : () => _choose(animated: false),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: _animatedOption()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  StreamBuilder<Map<String, dynamic>?>(
                    stream: _photo,
                    builder: (context, snapshot) => snapshot.data == null
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: _busy
                                ? null
                                : () => _run(() => _service.remove(widget.uid)),
                            child: const Text('إزالة الصورة المرفوعة'),
                          ),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  static const _placeholder = Center(
    child: Icon(Icons.person_outline_rounded, color: _gold, size: 70),
  );

  Widget _animatedOption() => StreamBuilder<ProfilePhotoPolicy>(
    stream: _policy,
    builder: (context, policy) {
      final config = policy.data;
      if (config == null || policy.hasError) {
        return _PhotoOption(
          icon: Icons.gif_box_outlined,
          title: 'صورة متحركة',
          subtitle: policy.hasError ? 'تعذّر تحميل الخيارات' : 'جارٍ التحميل',
        );
      }
      return StreamBuilder<bool>(
        stream: _subscription,
        builder: (context, sub) {
          final canUpload = !config.paid || sub.data == true;
          return _PhotoOption(
            icon: Icons.gif_box_outlined,
            title: 'صورة متحركة',
            subtitle: !config.paid
                ? 'مجانية'
                : canUpload
                ? 'الاشتراك مفعّل'
                : '${config.price} كونز لكل ٣٠ يوم',
            onTap: _busy || (config.paid && !sub.hasData)
                ? null
                : canUpload
                ? () => _choose(animated: true)
                : () => _subscribe(config.price),
          );
        },
      );
    },
  );
}

class _GoldPhotoFrame extends StatelessWidget {
  const _GoldPhotoFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: const _FrameOrnaments(),
    child: Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: _goldRim,
        border: Border.all(color: _gold, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x56F4A54F), blurRadius: 20)],
      ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFF69391F),
          border: Border.all(color: _cream),
          borderRadius: BorderRadius.circular(21),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF603342), _burgundy, Color(0xFF210914)],
              ),
            ),
            child: SizedBox.expand(child: child),
          ),
        ),
      ),
    ),
  );
}

class _FrameOrnaments extends CustomPainter {
  const _FrameOrnaments();

  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint()..color = _gold;
    final highlight = Paint()..color = _cream;
    final leaf = Path()
      ..moveTo(4, 0)
      ..quadraticBezierTo(13, -7, 25, 0)
      ..quadraticBezierTo(13, 4, 4, 0)
      ..close();
    final diamond = Path()
      ..moveTo(0, -7)
      ..lineTo(6, 0)
      ..lineTo(0, 7)
      ..lineTo(-6, 0)
      ..close();
    final centers = [
      Offset(size.width / 2, 5),
      Offset(size.width - 5, size.height / 2),
      Offset(size.width / 2, size.height - 5),
      Offset(5, size.height / 2),
    ];
    for (final (index, center) in centers.indexed) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(index * math.pi / 2);
      canvas.drawPath(leaf, gold);
      canvas.scale(-1, 1);
      canvas.drawPath(leaf, gold);
      canvas.drawPath(diamond, highlight);
      canvas.drawCircle(Offset.zero, 2, gold);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FrameOrnaments oldDelegate) => false;
}

class _PhotoOption extends StatelessWidget {
  const _PhotoOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: _goldRim,
        boxShadow: const [BoxShadow(color: Color(0x68E99248), blurRadius: 12)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: _burgundy,
          borderRadius: BorderRadius.circular(17),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF713B3C), _burgundy, Color(0xFF410F27)],
              ),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 37, color: _gold),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          color: _cream,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(color: _gold, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/private_cp_frame_service.dart';

class PrivateCpFrame extends StatefulWidget {
  const PrivateCpFrame({
    super.key,
    required this.uid,
    required this.fallback,
    required this.portrait,
    required this.size,
  });

  final String uid;
  final Widget fallback;
  final Widget portrait;
  final double size;

  @override
  State<PrivateCpFrame> createState() => _PrivateCpFrameState();
}

class _PrivateCpFrameState extends State<PrivateCpFrame> {
  static const _service = PrivateCpFrameService();
  late final _gift = _service.watchGift(widget.uid);
  late final _artwork = _service.watchArtwork();

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != widget.uid) {
      return widget.fallback;
    }
    return StreamBuilder<bool>(
      stream: _gift,
      builder: (context, gift) {
        if (gift.hasError || gift.data != true) return widget.fallback;
        return StreamBuilder<Uint8List?>(
          stream: _artwork,
          builder: (context, artwork) {
            final bytes = artwork.data;
            if (artwork.hasError || bytes == null) return widget.fallback;
            return Semantics(
              button: true,
              label: 'هدية خاصة · إطار العلاقة CP ٣٣',
              child: GestureDetector(
                onTap: () => _openGift(bytes),
                child: _frame(bytes, size: widget.size),
              ),
            );
          },
        );
      },
    );
  }

  Widget _frame(Uint8List bytes, {required double size}) => SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Positioned(
              top: size * .221,
              left: size * .291,
              width: size * .418,
              height: size * .418,
              child: ClipOval(child: widget.portrait),
            ),
            Positioned.fill(
              child: Image.memory(
                bytes,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => widget.fallback,
              ),
            ),
          ],
        ),
      );

  void _openGift(Uint8List bytes) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('هدية خاصة من المالك'),
          content: StreamBuilder<bool>(
            stream: _service.watchGift(widget.uid),
            builder: (context, gift) {
              if (gift.data != true ||
                  FirebaseAuth.instance.currentUser?.uid != widget.uid) {
                return const Text('هذا الإطار غير متاح حاليًا.');
              }
              return SizedBox(
                width: 280,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) => _frame(
                        bytes,
                        size: constraints.maxWidth.clamp(0.0, 240.0).toDouble(),
                      ),
                    ),
                    const Text('إطار العلاقة CP ٣٣'),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
}
